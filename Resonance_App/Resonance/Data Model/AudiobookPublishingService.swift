//
//  AudiobookPublishingService.swift
//  Resonance
//
//  Created by Ramanjot Singh on 18/12/25.
//

import Foundation
import AVFoundation

class AudiobookPublishingService {
    
    static let shared = AudiobookPublishingService()
    
    private init() {}
    
    // MARK: - Supabase Publishing (async)
    
    /// Publish a book via Supabase: uploads audio + cover to Storage,
    /// creates a published_books row, updates book status.
    func publishAudiobookAsync(book: Book, author: Author) async throws -> Bool {
        // Block rejected books from publishing
        guard book.status != .rejected else {
            throw NSError(
                domain: "AudiobookPublishingService",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "Cannot publish a rejected book. Please re-submit for verification."]
            )
        }
        
        guard book.status == .ready else {
            return false
        }

        let hasSupabaseChapters = book.chapters.contains { !($0.audioFileURL ?? "").isEmpty }
        let hasLocalAudio = book.audiobookPath != nil

        guard hasSupabaseChapters || hasLocalAudio else {
            return false
        }

        if hasSupabaseChapters {
            try await AuthorDataModelSupabase.shared.publishBook(book, author: author)
            await MainActor.run {
                self.markBookPublishedLocally(book, author: author)
            }
            return true
        }

        guard let audiobookPath = book.audiobookPath,
              let sharedAudioPath = copyAudiobookToSharedLocation(audiobookPath: audiobookPath, bookId: book.id) else {
            return false
        }

        let listenerAudiobook = convertToListenerAudiobook(book: book, author: author, audioFilePath: sharedAudioPath)
        SharedBookModel.shared.addAudiobook(listenerAudiobook)

        await MainActor.run {
            self.markBookPublishedLocally(book, author: author)
        }

        Task {
            try? await AuthorDataModelSupabase.shared.publishBook(book, author: author)
        }

        return true
    }
    
    // MARK: - Legacy Synchronous Publishing (kept for backward compat)
    
    func publishAudiobook(book: Book, author: Author) -> Bool {
        guard book.status == .ready else {
            return false
        }
        
        // Check if book has Supabase chapter URLs (backend-generated)
        let hasSupabaseChapters = book.chapters.contains { !($0.audioFileURL ?? "").isEmpty }
        
        if hasSupabaseChapters {
            // Use async publishing for Supabase-based books
            Task {
                do {
                    try await AuthorDataModelSupabase.shared.publishBook(book, author: author)
                    
                    // Update book status locally
                    var updatedBook = book
                    updatedBook.status = .published
                    updatedBook.publishedDate = Date()
                    updatedBook.updatedAt = Date()
                    _ = AuthorDataModel.shared.updateBook(updatedBook, for: author.id)
                    
                    NotificationCenter.default.post(name: NSNotification.Name("BookStatusChanged"), object: nil)
                } catch {
                }
            }
            return true
        }
        
        // Legacy path: local audiobook file
        guard let audiobookPath = book.audiobookPath else {
            return false
        }
        
        guard let sharedAudioPath = copyAudiobookToSharedLocation(
            audiobookPath: audiobookPath,
            bookId: book.id
        ) else {
            return false
        }
        
        let listenerAudiobook = convertToListenerAudiobook(
            book: book,
            author: author,
            audioFilePath: sharedAudioPath
        )
        
        SharedBookModel.shared.addAudiobook(listenerAudiobook)
        
        var updatedBook = book
        updatedBook.status = .published
        updatedBook.publishedDate = Date()
        updatedBook.updatedAt = Date()
        _ = AuthorDataModel.shared.updateBook(updatedBook, for: author.id)
        
        // Sync to Supabase in background
        Task {
            try? await AuthorDataModelSupabase.shared.publishBook(book, author: author)
        }
        
        return true
    }
    
    // MARK: - Unpublish / Delete
    
    func unpublishAudiobook(bookId: UUID, authorId: UUID) -> Bool {
        AudioPlayerManager.shared.handleRemovedAudiobook(bookId: bookId)
        SharedBookModel.shared.removeAudiobook(audiobookId: bookId)
        ListenerDataModel.shared.removeAvailableAudiobook(bookId: bookId)
        removeFromAllListenerLibraries(audiobookId: bookId)
        
        guard let book = AuthorDataModel.shared.getBookById(bookId, authorId: authorId) else {
            return false
        }
        
        var updatedBook = book
        updatedBook.status = .ready
        updatedBook.updatedAt = Date()
        _ = AuthorDataModel.shared.updateBook(updatedBook, for: authorId)
        
        deleteSharedAudioFile(bookId: bookId)
        
        // Update status in Supabase
        Task {
            try? await AuthorDataModelSupabase.shared.updateBookStatus(bookId: bookId, status: "ready")
            // Remove from all listeners' libraries in Supabase
            try? await SupabaseDataService.shared.removeBookFromAllLibraries(publishedBookId: bookId)
            // Remove published_books row
            try? await SupabaseDataService.shared.deletePublishedBook(bookId: bookId)
        }
        
        return true
    }
    
    func deleteAudiobook(bookId: UUID) {
        AudioPlayerManager.shared.handleRemovedAudiobook(bookId: bookId)
        SharedBookModel.shared.removeAudiobook(audiobookId: bookId)
        ListenerDataModel.shared.removeAvailableAudiobook(bookId: bookId)
        removeFromAllListenerLibraries(audiobookId: bookId)
        deleteSharedAudioFile(bookId: bookId)
        
        // Clean up in Supabase
        Task {
            // Remove from all listeners' libraries in Supabase
            try? await SupabaseDataService.shared.removeBookFromAllLibraries(publishedBookId: bookId)
            // Hard delete the published book entry
            try? await SupabaseDataService.shared.deletePublishedBook(bookId: bookId)
        }
    }
    
    // MARK: - Private Helpers

    private func markBookPublishedLocally(_ book: Book, author: Author) {
        var updatedBook = book
        updatedBook.status = .published
        updatedBook.publishedDate = Date()
        updatedBook.updatedAt = Date()
        _ = AuthorDataModel.shared.updateBook(updatedBook, for: author.id)
        NotificationCenter.default.post(name: .bookStatusChanged, object: nil)
        NotificationCenter.default.post(name: NSNotification.Name("BookStatusChanged"), object: nil)
    }

    private func copyAudiobookToSharedLocation(audiobookPath: String, bookId: UUID) -> String? {
        let fileManager = FileManager.default
        let documentsURL = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        
        // Source: Author's audiobook file
        let sourceURL = documentsURL.appendingPathComponent(audiobookPath)
        
        // Destination: Shared audiobooks directory
        let sharedAudioDir = documentsURL.appendingPathComponent("SharedAudiobooks", isDirectory: true)
        
        // Create directory if needed
        if !fileManager.fileExists(atPath: sharedAudioDir.path) {
            try? fileManager.createDirectory(at: sharedAudioDir, withIntermediateDirectories: true)
        }
        
        let destinationURL = sharedAudioDir.appendingPathComponent("\(bookId.uuidString).wav")
        
        do {
            if fileManager.fileExists(atPath: destinationURL.path) {
                try fileManager.removeItem(at: destinationURL)
            }
            
            try fileManager.copyItem(at: sourceURL, to: destinationURL)
            return "SharedAudiobooks/\(bookId.uuidString).wav"
        } catch {
            return nil
        }
    }
    
    private func convertToListenerAudiobook(book: Book, author: Author, audioFilePath: String) -> ListenerAudiobook {
        // Calculate total duration from audio file or use book's audiobook duration
        var duration: TimeInterval
        if let audiobookDuration = book.audiobook?.totalDuration, audiobookDuration > 0 {
            duration = audiobookDuration
        } else {
            duration = getAudioDuration(audioFilePath: audioFilePath)
        }
        
        // If still no duration, calculate from chapters
        if duration == 0, !book.chapters.isEmpty {
            duration = book.chapters.reduce(0) { $0 + $1.duration }
        }
        
        
        // Convert chapters and preserve remote chapter URLs for streaming.
        var runningStartTime: TimeInterval = 0
        let listenerChapters = book.chapters.enumerated().map { index, chapter -> ListenerChapter in
            let chapterDuration = chapter.duration > 0 ? chapter.duration : 600
            let listenerChapter = ListenerChapter(
                title: chapter.title,
                duration: chapterDuration,
                order: index,
                startTime: runningStartTime,
                audioUrl: chapter.audioFileURL
            )
            runningStartTime += chapterDuration
            return listenerChapter
        }
        
        // ListenerAudiobook init only takes bookId, title, authorName, authorId, genre, duration, description
        var listenerAudiobook = ListenerAudiobook(
            bookId: book.id,  //  Use book's ID directly
            title: book.title,
            authorName: author.listenerDisplayName,
            authorId: author.id,
            genre: convertGenre(book.genre),
            duration: duration,
            description: book.description
        )
        
        // Set other properties after init
        listenerAudiobook.chapters = listenerChapters
        listenerAudiobook.coverImageURL = book.coverImageURL ?? book.coverImagePath
        listenerAudiobook.audioFileURL = audioFilePath
        listenerAudiobook.rating = book.averageRating
        listenerAudiobook.reviewCount = 0  // Will be updated as listeners add reviews
        
        
        return listenerAudiobook
    }
    
    private func getAudioDuration(audioFilePath: String) -> TimeInterval {
        let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let audioURL = documentsURL.appendingPathComponent(audioFilePath)
        
        guard let player = try? AVAudioPlayer(contentsOf: audioURL) else {
            return 0
        }
        
        return player.duration
    }
    
    private func convertGenre(_ authorGenre: AuthorGenre) -> ListenerGenre {
        switch authorGenre {
        case .fiction: return .fiction
        case .nonFiction: return .nonFiction
        case .mystery: return .mystery
        case .romance: return .romance
        case .sciFi: return .sciFi
        case .fantasy: return .fantasy
        case .thriller: return .thriller
        case .biography: return .biography
        case .selfHelp: return .selfHelp
        case .philosophy: return .philosophy
        case .crime: return .crime
        case .memoir: return .memoir
        case .adventure: return .adventure
        }
    }
    
    private func removeFromAllListenerLibraries(audiobookId: UUID) {
        ListenerDataModel.shared.removeFromLibrary(audiobookId)
        
        if let nowPlaying = ListenerDataModel.shared.getNowPlaying() {
            if nowPlaying.audiobookId == audiobookId {
                ListenerDataModel.shared.clearNowPlaying()
            } else if let nowPlayingBook = ListenerDataModel.shared.getAudiobook(by: nowPlaying.audiobookId),
                      nowPlayingBook.bookId == audiobookId {
                ListenerDataModel.shared.clearNowPlaying()
            }
        }
    }
    
    private func deleteSharedAudioFile(bookId: UUID) {
        let fileManager = FileManager.default
        let documentsURL = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let sharedAudioURL = documentsURL.appendingPathComponent("SharedAudiobooks/\(bookId.uuidString).wav")
        
        if fileManager.fileExists(atPath: sharedAudioURL.path) {
            try? fileManager.removeItem(at: sharedAudioURL)
        }
    }
}
