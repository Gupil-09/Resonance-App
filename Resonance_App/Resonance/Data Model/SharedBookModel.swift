//
//  SharedBookModel.swift
//  Resonance
//
//  Created by Ramanjot Singh on 10/12/25.
//

import Foundation

//  Author-Listener Communication ->Shared Book Model
struct PublishedBook: Codable, Equatable, Identifiable {
    let id: UUID
    let authorId: UUID
    
    // Book Information
    var title: String
    var description: String
    var genre: String // Genre as string for cross-compatibility
    var coverImageURL: String?
    
    // Audio Information
    var audioFileURL: String? // URL to the generated audiobook
    var totalDuration: TimeInterval
    var chapterCount: Int
    
    // Author Information
    var authorName: String
    var authorProfileImageURL: String?
    
    // Stats & Metadata
    var publishedDate: Date
    var averageRating: Double
    var totalRatings: Int
    var totalListeners: Int
    var totalPlays: Int
    var wordCount: Int
    
    // Listener-specific data
    var isBookmarked: Bool?
    var currentProgress: Double? // 0.0 to 1.0
    var lastPlayedDate: Date?
    
    init(id: UUID, authorId: UUID, title: String, description: String, genre: String) {
        self.id = id
        self.authorId = authorId
        self.title = title
        self.description = description
        self.genre = genre
        self.coverImageURL = nil
        self.audioFileURL = nil
        self.totalDuration = 0
        self.chapterCount = 0
        self.authorName = ""
        self.authorProfileImageURL = nil
        self.publishedDate = Date()
        self.averageRating = 0.0
        self.totalRatings = 0
        self.totalListeners = 0
        self.totalPlays = 0
        self.wordCount = 0
        self.isBookmarked = false
        self.currentProgress = 0.0
    }
    
    static func == (lhs: PublishedBook, rhs: PublishedBook) -> Bool {
        return lhs.id == rhs.id
    }
}

// MARK: - Conversion Extensions

extension AuthorDataModel {
    
    /// Convert an Author's Book to PublishedBook format for listeners
    func convertToPublishedBook(_ book: Book, author: Author) -> PublishedBook? {
        // Only published books can be converted
        guard book.status == .published else {
            return nil
        }
        
        var publishedBook = PublishedBook(
            id: book.id,
            authorId: author.id,
            title: book.title,
            description: book.description,
            genre: book.genre.rawValue
        )
        
        // Set cover image URL (convert local path to URL if needed)
        if let coverPath = book.coverImagePath {
            publishedBook.coverImageURL = coverPath
        }
        
        // Set audiobook URL
        if let audiobook = book.audiobook {
            publishedBook.audioFileURL = audiobook.audioFileURL
            publishedBook.totalDuration = audiobook.totalDuration
        }
        
        // Set chapter count
        publishedBook.chapterCount = book.chapters.count
        
        // Set author information
        publishedBook.authorName = author.penName
        publishedBook.authorProfileImageURL = author.profileImageURL
        
        // Set stats
        publishedBook.publishedDate = book.publishedDate ?? Date()
        publishedBook.averageRating = book.averageRating
        publishedBook.totalListeners = book.totalListeners
        publishedBook.totalPlays = book.totalPlays
        publishedBook.wordCount = book.wordCount
        
        // Count total ratings from audiobook stats
        if let audiobook = book.audiobook {
            publishedBook.totalRatings = audiobook.stats.reviewsCount
        }
        
        return publishedBook
    }
    
    //  Get all published books from all authors in PublishedBook format
    func getAllPublishedBooks() -> [PublishedBook] {
        var publishedBooks: [PublishedBook] = []
        
        for author in getAllAuthors() {
            for book in author.books where book.status == .published {
                if let publishedBook = convertToPublishedBook(book, author: author) {
                    publishedBooks.append(publishedBook)
                }
            }
        }
        
        return publishedBooks
    }
    
    // Get published books by genre
    func getPublishedBooks(byGenre genreString: String) -> [PublishedBook] {
        return getAllPublishedBooks().filter { $0.genre == genreString }
    }
    
    // Search published books by title or author name
    func searchPublishedBooks(query: String) -> [PublishedBook] {
        let lowercaseQuery = query.lowercased()
        return getAllPublishedBooks().filter {
            $0.title.lowercased().contains(lowercaseQuery) ||
            $0.authorName.lowercased().contains(lowercaseQuery) ||
            $0.description.lowercased().contains(lowercaseQuery)
        }
    }
}

// MARK: - Published Book Data Container

// Container for storing published books separately (could be used for caching or API responses)
struct PublishedBooksContainer: Codable {
    var books: [PublishedBook]
    
    init() {
        self.books = []
    }
}

// MARK: - Shared Book Model Manager

class SharedBookModel {
    static let shared = SharedBookModel()
    
    private var audiobooks: [ListenerAudiobook] = []
    
    private init() {
        loadAudiobooks()
    }
    
    // MARK: - Public Methods
    
    func addAudiobook(_ audiobook: ListenerAudiobook) {
        let normalized = resolvedAuthorName(for: audiobook.normalizedForBookId())
        audiobooks.removeAll { $0.id == normalized.id || $0.bookId == normalized.bookId }
        audiobooks.append(normalized)
        saveAudiobooks()
    }
    
    func removeAudiobook(audiobookId: UUID) {
        audiobooks.removeAll { $0.id == audiobookId || $0.bookId == audiobookId }
        saveAudiobooks()
    }
    
    func updateAudiobook(_ audiobook: ListenerAudiobook) {
        let normalized = resolvedAuthorName(for: audiobook.normalizedForBookId())
        if let index = audiobooks.firstIndex(where: { $0.id == normalized.id || $0.bookId == normalized.bookId }) {
            audiobooks[index] = normalized
            saveAudiobooks()
        }
    }
    
    func getAllAudiobooks() -> [ListenerAudiobook] {
        return audiobooks
    }
    
    func getAudiobook(by id: UUID) -> ListenerAudiobook? {
        return audiobooks.first { $0.id == id || $0.bookId == id }
    }
    
    func getAudiobooksByGenre(_ genre: ListenerGenre) -> [ListenerAudiobook] {
        return audiobooks.filter { $0.genre == genre }
    }
    
    func searchAudiobooks(query: String) -> [ListenerAudiobook] {
        let lowercaseQuery = query.lowercased()
        return audiobooks.filter {
            $0.title.lowercased().contains(lowercaseQuery) ||
            $0.authorName.lowercased().contains(lowercaseQuery) ||
            $0.description.lowercased().contains(lowercaseQuery)
        }
    }
    
    // MARK: - Persistence
    
    private func getSharedAudiobooksFilePath() -> URL {
        let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return documentsURL.appendingPathComponent("SharedAudiobooks.json")
    }
    
    private func saveAudiobooks() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .prettyPrinted
        encoder.dateEncodingStrategy = .iso8601
        
        do {
            let data = try encoder.encode(audiobooks)
            try data.write(to: getSharedAudiobooksFilePath())
        } catch {
        }
    }
    
    private func loadAudiobooks() {
        let filePath = getSharedAudiobooksFilePath()
        
        guard FileManager.default.fileExists(atPath: filePath.path) else {
            return
        }
        
        do {
            let data = try Data(contentsOf: filePath)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            audiobooks = try decoder.decode([ListenerAudiobook].self, from: data)
            let didRefreshAuthorNames = refreshAuthorDisplayNames()
            let didNormalize = normalizeAndDedupeAudiobooks()
            if didRefreshAuthorNames || didNormalize {
                saveAudiobooks()
            }
        } catch {
            audiobooks = []
        }
    }

    private func resolvedAuthorName(for audiobook: ListenerAudiobook) -> ListenerAudiobook {
        guard let author = AuthorDataModel.shared.getAuthorById(audiobook.authorId) else {
            return audiobook
        }

        var resolved = audiobook
        resolved.authorName = author.listenerDisplayName
        return resolved
    }

    private func refreshAuthorDisplayNames() -> Bool {
        var changed = false

        for index in audiobooks.indices {
            let resolved = resolvedAuthorName(for: audiobooks[index])
            if resolved.authorName != audiobooks[index].authorName {
                audiobooks[index] = resolved
                changed = true
            }
        }

        return changed
    }

    private func normalizeAndDedupeAudiobooks() -> Bool {
        var changed = false
        var deduped: [ListenerAudiobook] = []

        for audiobook in audiobooks {
            let normalized = resolvedAuthorName(for: audiobook.normalizedForBookId())
            if let index = deduped.firstIndex(where: { $0.bookId == normalized.bookId }) {
                changed = true
                if normalized.releaseDate > deduped[index].releaseDate {
                    deduped[index] = normalized
                }
            } else {
                deduped.append(normalized)
                if normalized.id != audiobook.id {
                    changed = true
                }
            }
        }

        let authorBookIds = Set(AuthorDataModel.shared.getAllAuthors().flatMap { $0.books.map { $0.id } })
        if !authorBookIds.isEmpty {
            let beforeCount = deduped.count
            deduped = deduped.filter { authorBookIds.contains($0.bookId) }
            if deduped.count != beforeCount {
                changed = true
            }
        }

        if changed {
            audiobooks = deduped
        }

        return changed
    }
}
