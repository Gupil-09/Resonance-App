//
//  AuthorDataModelSupabase.swift
//  Resonance
//
//  Supabase-backed author data model.
//  Replaces local JSON persistence in AuthorDataModel for all
//  author + book CRUD.  Keeps the same public-facing API shape
//  so view controllers can migrate incrementally.
//

import Foundation
import UIKit
import Supabase

final class AuthorDataModelSupabase {

    static let shared = AuthorDataModelSupabase()
    private let supabase = SupabaseDataService.shared

    // In-memory cache
    private(set) var cachedAuthor: Author?
    private(set) var cachedBooks: [Book] = []
    private var booksCacheByAuthorId: [UUID: [Book]] = [:]
    private var booksCacheUpdatedAtByAuthorId: [UUID: Date] = [:]
    private var inFlightBooksFetchByAuthorId: [UUID: Task<[Book], Error>] = [:]
    private let booksCacheTTL: TimeInterval = 20

    private init() {}

    private func resolvedListenerAuthorName(for author: Author) async -> String {
        let penName = author.penName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !penName.isEmpty {
            return penName
        }

        if let user = try? await supabase.getUser(byId: author.userId) {
            let fullName = user.fullName.trimmingCharacters(in: .whitespacesAndNewlines)
            if !fullName.isEmpty {
                return fullName
            }
        }

        return "Unknown Author"
    }

    private func freshCachedBooks(for authorId: UUID) -> [Book]? {
        guard let cached = booksCacheByAuthorId[authorId],
              let cachedAt = booksCacheUpdatedAtByAuthorId[authorId],
              Date().timeIntervalSince(cachedAt) < booksCacheTTL else {
            return nil
        }
        return cached
    }

    private func refreshBooksCache(_ books: [Book], for authorId: UUID) {
        booksCacheByAuthorId[authorId] = books
        booksCacheUpdatedAtByAuthorId[authorId] = Date()

        if cachedAuthor?.id == authorId {
            cachedBooks = books
        }
    }

    private func upsertBookInCache(_ book: Book, for authorId: UUID? = nil) {
        let resolvedAuthorId = authorId ?? book.authorId
        var books = booksCacheByAuthorId[resolvedAuthorId] ?? []
        if let index = books.firstIndex(where: { $0.id == book.id }) {
            books[index] = book
        } else {
            books.append(book)
        }
        refreshBooksCache(books, for: resolvedAuthorId)

        if cachedAuthor?.id == resolvedAuthorId {
            if let index = cachedBooks.firstIndex(where: { $0.id == book.id }) {
                cachedBooks[index] = book
            } else {
                cachedBooks.append(book)
            }
        }
    }

    private func removeBookFromCache(_ bookId: UUID, for authorId: UUID? = nil) {
        if let authorId {
            var books = booksCacheByAuthorId[authorId] ?? []
            books.removeAll(where: { $0.id == bookId })
            refreshBooksCache(books, for: authorId)
        } else {
            for key in booksCacheByAuthorId.keys {
                booksCacheByAuthorId[key]?.removeAll(where: { $0.id == bookId })
                booksCacheUpdatedAtByAuthorId[key] = Date()
            }
        }

        cachedBooks.removeAll(where: { $0.id == bookId })
    }

    // MARK: - Author CRUD

    func getCurrentAuthor() async throws -> Author? {
        if let cached = cachedAuthor { return cached }

        guard let currentUser = try await UserDataModelSupabase.shared.getCurrentUser() else {
            return nil
        }

        let author = try await supabase.getAuthor(byUserId: currentUser.id)
        cachedAuthor = author
        return author
    }

    func getAuthor(for userId: UUID) async throws -> Author? {
        return try await supabase.getAuthor(byUserId: userId)
    }
    
    func getAuthors(for userId: UUID) async throws -> [Author] {
        return try await supabase.getAuthors(byUserId: userId)
    }

    func getAuthorById(_ authorId: UUID) async throws -> Author? {
        return try await supabase.getAuthor(byId: authorId)
    }

    func getAllAuthors() async throws -> [Author] {
        return try await supabase.getAllAuthors()
    }

    func resolveBestAuthorMatch(for localUser: User, localAuthor: Author?, allowCreate: Bool = true) async throws -> Author? {
        let authUserId = await SupabaseAuthService.shared.getCurrentAuthUserId()
        let sessionUser: User?
        if let authUserId {
            sessionUser = try await supabase.getUser(byAuthId: authUserId)
        } else {
            sessionUser = nil
        }
        let resolvedUser = sessionUser ?? localUser
        let resolvedUserId = resolvedUser.id

        if let sessionUser, sessionUser.id != localUser.id {
        }

        if let directAuthor = try await getAuthor(for: resolvedUserId) {
            return directAuthor
        }

        if let localAuthor {
            if let authorById = try await getAuthorById(localAuthor.id) {
                if authorById.userId == resolvedUserId {
                    return authorById
                }

            }
        }

        guard allowCreate else {
            return nil
        }

        let storedPenName = UserDefaults.standard.string(forKey: "author_pen_name_\(resolvedUserId.uuidString)")
            ?? localAuthor?.penName
            ?? ""
        let fallbackPenName = storedPenName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? resolvedUser.fullName
            : storedPenName
        let inheritedBio = localAuthor?.userId == resolvedUserId ? localAuthor?.bio : nil
        let inheritedGenres = localAuthor?.userId == resolvedUserId ? (localAuthor?.genres ?? []) : []
        let inheritedId = localAuthor?.userId == resolvedUserId ? localAuthor?.id : nil
        let recoveryAuthor = Author(
            id: inheritedId ?? UUID(),
            userId: resolvedUserId,
            penName: fallbackPenName,
            bio: inheritedBio,
            genres: inheritedGenres
        )

        do {
            let created = try await createAuthor(recoveryAuthor)
            return created
        } catch {
            if let recovered = try await getAuthor(for: resolvedUserId) {
                return recovered
            }
            throw error
        }
    }

    func createAuthor(userId: UUID, penName: String, bio: String? = nil, genres: [AuthorGenre] = []) async throws -> Author {
        let author = try await createAuthor(Author(userId: userId, penName: penName, bio: bio, genres: genres))
        cachedAuthor = author
        return author
    }

    func createAuthor(_ author: Author) async throws -> Author {
        if let existingById = try await supabase.getAuthor(byId: author.id) {
            cachedAuthor = existingById
            return existingById
        }

        if let existingByUser = try await supabase.getAuthor(byUserId: author.userId) {
            cachedAuthor = existingByUser
            return existingByUser
        }

        let createdAuthor = try await supabase.createAuthor(author)
        cachedAuthor = createdAuthor
        return createdAuthor
    }

    func updateAuthor(_ author: Author) async throws {
        try await supabase.updateAuthor(author)
        if author.id == cachedAuthor?.id {
            cachedAuthor = author
        }
    }

    // MARK: - Book CRUD

    func getAllBooks(for authorId: UUID, forceRefresh: Bool = false) async throws -> [Book] {
        if !forceRefresh, let cached = freshCachedBooks(for: authorId) {
            cachedBooks = cached
            return cached
        }

        if let inFlightTask = inFlightBooksFetchByAuthorId[authorId] {
            let books = try await inFlightTask.value
            cachedBooks = books
            return books
        }

        let task = Task<[Book], Error> {
            try await self.fetchAllBooksFromSupabase(for: authorId)
        }
        inFlightBooksFetchByAuthorId[authorId] = task
        defer { inFlightBooksFetchByAuthorId[authorId] = nil }

        let books = try await task.value
        refreshBooksCache(books, for: authorId)
        cachedBooks = books
        return books
    }

    private func fetchAllBooksFromSupabase(for authorId: UUID) async throws -> [Book] {
        var books = try await supabase.getBooks(forAuthorId: authorId)
        guard !books.isEmpty else {
            refreshBooksCache([], for: authorId)
            return []
        }

        let publishedRows = (try? await supabase.getPublishedBooks(byAuthorId: authorId)) ?? []
        let publishedByBookId = Dictionary(uniqueKeysWithValues: publishedRows.map { ($0.bookId, $0) })

        var liveMetricsByBookId: [UUID: (plays: Int, listeners: Int, averageRating: Double, totalRatings: Int)] = [:]
        if !publishedRows.isEmpty {
            liveMetricsByBookId = await withTaskGroup(
                of: (UUID, Int, Int, Double, Int).self,
                returning: [UUID: (plays: Int, listeners: Int, averageRating: Double, totalRatings: Int)].self
            ) { group in
                for published in publishedRows {
                    group.addTask {
                        let plays = (try? await self.supabase.getBookTotalPlays(bookId: published.bookId)) ?? published.totalPlays
                        let listeners = (try? await self.supabase.getBookUniqueListeners(bookId: published.bookId)) ?? published.totalListeners
                        let ratingStats = try? await self.supabase.getRatingStats(forPublishedBookId: published.id)
                        let averageRating = ratingStats?.averageRating ?? published.averageRating
                        let totalRatings = ratingStats?.totalRatings ?? published.totalRatings
                        return (published.bookId, plays, listeners, averageRating, totalRatings)
                    }
                }

                var aggregated: [UUID: (plays: Int, listeners: Int, averageRating: Double, totalRatings: Int)] = [:]
                for await metric in group {
                    aggregated[metric.0] = (metric.1, metric.2, metric.3, metric.4)
                }
                return aggregated
            }
        }

        books = books.map { book in
            var updatedBook = book
            let chapterDuration = updatedBook.chapters.reduce(0.0) { $0 + max(0, $1.duration) }

            if let published = publishedByBookId[book.id] {
                let metrics = liveMetricsByBookId[book.id]
                updatedBook.totalPlays = metrics?.plays ?? max(updatedBook.totalPlays, published.totalPlays)
                updatedBook.totalListeners = metrics?.listeners ?? max(updatedBook.totalListeners, published.totalListeners)
                updatedBook.averageRating = metrics?.averageRating ?? max(updatedBook.averageRating, published.averageRating)
                updatedBook.publishedDate = updatedBook.publishedDate ?? published.publishedDate

                let resolvedDuration = max(chapterDuration, published.resolvedDuration)
                if resolvedDuration > 0 || updatedBook.audiobook != nil {
                    var audiobook = updatedBook.audiobook ?? AuthorAudiobook(bookId: updatedBook.id)
                    audiobook.totalDuration = max(audiobook.totalDuration, resolvedDuration)
                    audiobook.stats.totalPlays = updatedBook.totalPlays
                    audiobook.stats.totalListeners = updatedBook.totalListeners
                    audiobook.stats.averageRating = updatedBook.averageRating
                    if let totalRatings = metrics?.totalRatings {
                        audiobook.stats.reviewsCount = totalRatings
                    }
                    updatedBook.audiobook = audiobook
                }
            } else if chapterDuration > 0 {
                var audiobook = updatedBook.audiobook ?? AuthorAudiobook(bookId: updatedBook.id)
                audiobook.totalDuration = max(audiobook.totalDuration, chapterDuration)
                updatedBook.audiobook = audiobook
            }

            return updatedBook
        }

        return books
    }

    func getBook(bookId: UUID) async throws -> Book? {
        if let cached = cachedBooks.first(where: { $0.id == bookId }) {
            return cached
        }
        for books in booksCacheByAuthorId.values {
            if let cached = books.first(where: { $0.id == bookId }) {
                return cached
            }
        }
        return try await supabase.getBook(byId: bookId)
    }

    func addBook(_ book: Book) async throws {
        try await supabase.createBook(book)
        upsertBookInCache(book)
    }

    func updateBook(_ book: Book) async throws {
        try await supabase.updateBook(book)
        upsertBookInCache(book)
    }

    /// Convenience: update only the book status in Supabase
    func updateBookStatus(bookId: UUID, status: String) async throws {
        let data: [String: AnyEncodable] = [
            "status": AnyEncodable(status),
            "updated_at": AnyEncodable(ISO8601DateFormatter().string(from: Date()))
        ]
        try await SupabaseManager.shared.client
            .from("books")
            .update(data)
            .eq("id", value: bookId.uuidString)
            .execute()
    }

    func deleteBook(_ bookId: UUID, authorId: UUID? = nil, titleHint: String? = nil) async throws {
        try await supabase.deleteBook(bookId: bookId, authorId: authorId, titleHint: titleHint)
        removeBookFromCache(bookId, for: authorId)
    }

    /// Returns books filtered by status for the given author.
    func getBooksByStatus(_ status: AuthorBookStatus, for authorId: UUID) async throws -> [Book] {
        let allBooks = try await getAllBooks(for: authorId)
        return allBooks.filter { $0.status == status }
    }

    // MARK: - File Uploads (Supabase Storage)

    func uploadCoverImage(_ image: UIImage, for bookId: UUID) async throws -> String {
        return try await supabase.uploadCoverImage(image, bookId: bookId)
    }

    func uploadAudiobook(_ fileURL: URL, for bookId: UUID) async throws -> String {
        return try await supabase.uploadAudioFile(fileURL, bookId: bookId)
    }

    func uploadVoiceSample(
        _ fileURL: URL,
        for authorId: UUID,
        recordingName: String? = nil,
        sourceFileName: String? = nil
    ) async throws -> String {
        return try await supabase.uploadVoiceSample(
            fileURL,
            authorId: authorId,
            recordingName: recordingName,
            sourceFileName: sourceFileName
        )
    }

    func uploadManuscript(_ fileURL: URL, for bookId: UUID) async throws -> String {
        return try await supabase.uploadManuscript(fileURL, bookId: bookId)
    }

    // MARK: - Publishing

    /// Creates a `SupabasePublishedBook` row. Audio is already in Supabase (per-chapter URLs
    /// stored in `AuthorChapter.audioFileURL`), so no local audio upload is needed.
    func publishBook(_ book: Book, author: Author) async throws {
        let remoteAuthor = try await createAuthor(author)
        cachedAuthor = remoteAuthor

        if remoteAuthor.id != book.authorId {
        }

        let syncedBook = alignedBook(book, authorId: remoteAuthor.id)
        try await ensureRemoteBookExists(syncedBook)

        // Audio is already uploaded to Supabase per-chapter by the generation backend.
        // We don't need to upload a local file here.

        // Upload cover image if it exists locally
        var coverImageURL: String?
        if let coverPath = syncedBook.coverImagePath {
            let localURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent(coverPath)
            if FileManager.default.fileExists(atPath: localURL.path),
               let imageData = try? Data(contentsOf: localURL),
               let image = UIImage(data: imageData) {
                coverImageURL = try await supabase.uploadCoverImage(image, bookId: syncedBook.id)
            }
        }

        // Build per-chapter ListenerChapter list, accumulating startTime
        var cumulativeStart: TimeInterval = 0
        let listenerChapters: [ListenerChapter] = syncedBook.chapters
            .sorted { $0.order < $1.order }
            .map { ch in
                let dur = ch.duration > 0 ? ch.duration : 0
                let lc = ListenerChapter(
                    title: ch.title,
                    duration: dur,
                    order: ch.order,
                    startTime: cumulativeStart,
                    audioUrl: ch.audioFileURL,
                    bucketName: nil
                )
                cumulativeStart += dur
                return lc
            }

        try await validatePublishedChapterMedia(for: syncedBook.id, chapters: listenerChapters)

        let totalDuration = listenerChapters.reduce(0) { $0 + $1.duration }
        let authorDisplayName = await resolvedListenerAuthorName(for: remoteAuthor)

        let publishedBook = SupabasePublishedBook(
            bookId: syncedBook.id,
            authorId: remoteAuthor.id,
            title: syncedBook.title,
            description: syncedBook.description,
            genre: syncedBook.genre.rawValue,
            coverImageURL: coverImageURL ?? syncedBook.coverImageURL,
            audioFileURL: nil,
            totalDuration: totalDuration,
            chapterCount: syncedBook.chapters.count,
            chapters: listenerChapters,
            authorName: authorDisplayName,
            authorProfileImageURL: remoteAuthor.profileImageURL,
            wordCount: syncedBook.wordCount
        )

        try await supabase.publishBook(publishedBook)

        // Update book status to published
        var updatedBook = syncedBook
        updatedBook.status = .published
        updatedBook.publishedDate = Date()
        updatedBook.coverImageURL = coverImageURL ?? updatedBook.coverImageURL
        try await supabase.updateBook(updatedBook)
        upsertBookInCache(updatedBook, for: remoteAuthor.id)

        // Notification delivery should not block a successful publish.
        do {
            try await supabase.createNotification(
                authorId: remoteAuthor.id,
                activityType: AuthorActivityType.bookPublished.databaseValue,
                title: "Book Published!",
                description: "\(updatedBook.title) is now available to listeners.",
                relatedBookId: updatedBook.id
            )
        } catch {
        }
    }

    private enum PublishValidationError: LocalizedError {
        case missingChapterUrls(bookId: UUID, chapterIndexes: [Int])
        case unreachableChapterUrls(bookId: UUID, chapterIndexes: [Int])

        var errorDescription: String? {
            switch self {
            case let .missingChapterUrls(bookId, chapterIndexes):
                return "Publish blocked for \(bookId): missing chapter audio URL(s) at index \(chapterIndexes)."
            case let .unreachableChapterUrls(bookId, chapterIndexes):
                return "Publish blocked for \(bookId): chapter audio URL(s) unreachable at index \(chapterIndexes)."
            }
        }
    }

    private func validatePublishedChapterMedia(for bookId: UUID, chapters: [ListenerChapter]) async throws {
        guard !chapters.isEmpty else { return }

        let missingIndexes = chapters.enumerated().compactMap { index, chapter -> Int? in
            let normalized = chapter.audioUrl?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return normalized.isEmpty ? index : nil
        }

        if !missingIndexes.isEmpty {
            throw PublishValidationError.missingChapterUrls(bookId: bookId, chapterIndexes: missingIndexes)
        }

        var unreachableIndexes: [Int] = []
        for (index, chapter) in chapters.enumerated() {
            guard let urlString = chapter.audioUrl else {
                unreachableIndexes.append(index)
                continue
            }

            let reachable = await isRemoteMediaReachable(urlString)
            if !reachable {
                unreachableIndexes.append(index)
            }
        }

        if !unreachableIndexes.isEmpty {
            throw PublishValidationError.unreachableChapterUrls(bookId: bookId, chapterIndexes: unreachableIndexes)
        }
    }

    private func isRemoteMediaReachable(_ urlString: String) async -> Bool {
        guard let url = URL(string: urlString),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            return false
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 12
        request.setValue("bytes=0-1", forHTTPHeaderField: "Range")

        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else { return false }
            return (200...299).contains(http.statusCode) || http.statusCode == 206
        } catch {
            return false
        }
    }

    // MARK: - Cache

    func clearCache() {
        inFlightBooksFetchByAuthorId.values.forEach { $0.cancel() }
        inFlightBooksFetchByAuthorId.removeAll()
        booksCacheByAuthorId.removeAll()
        booksCacheUpdatedAtByAuthorId.removeAll()
        cachedAuthor = nil
        cachedBooks = []
    }

    private func ensureRemoteBookExists(_ book: Book) async throws {
        if try await supabase.getBook(byId: book.id) == nil {
            try await supabase.createBook(book)
        } else {
            try await supabase.updateBook(book)
        }

        upsertBookInCache(book, for: book.authorId)
    }

    private func alignedBook(_ book: Book, authorId: UUID) -> Book {
        guard book.authorId != authorId else { return book }

        var alignedBook = Book(
            id: book.id,
            authorId: authorId,
            title: book.title,
            description: book.description,
            genre: book.genre,
            status: book.status
        )

        alignedBook.chapters = book.chapters.map { chapter in
            var alignedChapter = chapter
            alignedChapter.bookId = book.id
            return alignedChapter
        }
        alignedBook.coverImageURL = book.coverImageURL
        alignedBook.wordCount = book.wordCount
        alignedBook.createdAt = book.createdAt
        alignedBook.updatedAt = book.updatedAt
        alignedBook.progress = book.progress
        alignedBook.publishedDate = book.publishedDate
        alignedBook.totalPlays = book.totalPlays
        alignedBook.totalListeners = book.totalListeners
        alignedBook.averageRating = book.averageRating
        alignedBook.audiobook = book.audiobook
        alignedBook.coverImagePath = book.coverImagePath
        alignedBook.manuscriptPath = book.manuscriptPath
        alignedBook.voiceSamplePath = book.voiceSamplePath
        alignedBook.identityDocumentPaths = book.identityDocumentPaths
        alignedBook.ownershipDocumentPaths = book.ownershipDocumentPaths
        alignedBook.audiobookPath = book.audiobookPath
        alignedBook.processingJobId = book.processingJobId
        alignedBook.awaitingVerification = book.awaitingVerification
        alignedBook.verificationId = book.verificationId
        return alignedBook
    }

    private func discoverLocalAuthorIdCandidates(for localUser: User, localAuthor: Author?) -> [UUID] {
        var ids: [UUID] = []

        func append(_ id: UUID?) {
            guard let id, !ids.contains(id) else { return }
            ids.append(id)
        }

        append(localAuthor?.id)
        append(AuthorDataModel.shared.getAuthor(for: localUser.id)?.id)

        let documentsDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let booksDirectory = documentsDirectory.appendingPathComponent("Books")
        let manuscriptURLs = (try? FileManager.default.contentsOfDirectory(
            at: booksDirectory,
            includingPropertiesForKeys: nil
        )) ?? []
        let manuscriptBookIds = Set(manuscriptURLs.compactMap { url -> UUID? in
            guard url.lastPathComponent.hasPrefix("manuscript_") else { return nil }
            return extractUUID(from: url.deletingPathExtension().lastPathComponent)
        })

        let libraryURL = documentsDirectory.appendingPathComponent("library").appendingPathExtension("json")
        if
            let data = try? Data(contentsOf: libraryURL),
            let libraryItems = try? JSONDecoder().decode([LibraryItem].self, from: data)
        {
            for item in libraryItems where manuscriptBookIds.contains(item.audiobook.bookId) {
                append(item.audiobook.authorId)
            }
        }

        let audioDirectory = documentsDirectory.appendingPathComponent("Audio")
        let voiceSamples = (try? FileManager.default.contentsOfDirectory(
            at: audioDirectory,
            includingPropertiesForKeys: nil
        )) ?? []
        for fileURL in voiceSamples where fileURL.lastPathComponent.hasPrefix("voice_sample_") {
            append(extractUUID(from: fileURL.deletingPathExtension().lastPathComponent))
        }

        return ids
    }

    private func extractUUID(from text: String) -> UUID? {
        let pattern = "[A-F0-9]{8}-[A-F0-9]{4}-[A-F0-9]{4}-[A-F0-9]{4}-[A-F0-9]{12}"
        guard
            let regex = try? NSRegularExpression(pattern: pattern),
            let match = regex.firstMatch(in: text, range: NSRange(location: 0, length: text.utf16.count)),
            let range = Range(match.range, in: text)
        else {
            return nil
        }

        return UUID(uuidString: String(text[range]))
    }
    
    // MARK: - Followers System
    
    /// Follow an author. Prevents self-following by checking if user owns the author profile.
    func followAuthor(userId: UUID, authorId: UUID) async throws {
        // Prevent self-following
        let author = try await getAuthorById(authorId)
        guard let author = author else {
            throw FollowError.authorNotFound
        }
        
        if author.userId == userId {
            throw FollowError.cannotFollowSelf
        }
        
        try await supabase.followAuthor(userId: userId, authorId: authorId)
    }
    
    /// Unfollow an author
    func unfollowAuthor(userId: UUID, authorId: UUID) async throws {
        try await supabase.unfollowAuthor(userId: userId, authorId: authorId)
    }
    
    /// Get follower count for an author
    func getFollowerCount(authorId: UUID) async throws -> Int {
        return try await supabase.getFollowerCount(authorId: authorId)
    }
    
    /// Check if a user is following an author
    func isFollowing(userId: UUID, authorId: UUID) async throws -> Bool {
        return try await supabase.isFollowing(userId: userId, authorId: authorId)
    }
    
    /// Get list of authors a user is following
    func getFollowingAuthors(userId: UUID) async throws -> [UUID] {
        return try await supabase.getFollowingAuthors(userId: userId)
    }
    
    /// Get list of author a user is following (with full Author objects)
    func getFollowingAuthors(for userId: UUID) async throws -> [Author] {
        let authorIds = try await supabase.getFollowingAuthors(userId: userId)
        var authors: [Author] = []
        
        for authorId in authorIds {
            if let author = try? await getAuthorById(authorId) {
                authors.append(author)
            }
        }
        
        return authors
    }
    
    // MARK: - Analytics & Play Tracking
    
    /// Record a play event for analytics
    func recordPlayEvent(userId: UUID, bookId: UUID, chapterId: UUID?, authorId: UUID, durationSeconds: Int, completionPercentage: Double, country: String?, age: Int?) async throws {
        try await supabase.recordPlayEvent(
            userId: userId,
            bookId: bookId,
            chapterId: chapterId,
            authorId: authorId,
            durationSeconds: durationSeconds,
            completionPercentage: completionPercentage,
            country: country,
            age: age
        )
    }
    
    /// Get total plays for a book
    func getBookTotalPlays(bookId: UUID) async throws -> Int {
        return try await supabase.getBookTotalPlays(bookId: bookId)
    }
    
    /// Get unique listeners for a book
    func getBookUniqueListeners(bookId: UUID) async throws -> Int {
        return try await supabase.getBookUniqueListeners(bookId: bookId)
    }
    
    /// Get total plays for an author (across all books)
    func getAuthorTotalPlays(authorId: UUID) async throws -> Int {
        return try await supabase.getAuthorTotalPlays(authorId: authorId)
    }
    
    /// Get unique listeners for an author (across all books)
    func getAuthorUniqueListeners(authorId: UUID) async throws -> Int {
        return try await supabase.getAuthorUniqueListeners(authorId: authorId)
    }

    /// Canonical dashboard/profile listener total.
    /// Uses live per-book listener metrics for published books and sums them.
    func getAuthorPublishedBookListenersTotal(authorId: UUID) async throws -> Int {
        let books = try await getAllBooks(for: authorId)
        let publishedBooks = books.filter { $0.status == .published }
        return publishedBooks.reduce(0) { $0 + max(0, $1.totalListeners) }
    }
    
    /// Get top countries for an author
    func getAuthorTopCountries(authorId: UUID, limit: Int = 5) async throws -> [CountryDistribution] {
        return try await supabase.getAuthorTopCountries(authorId: authorId, limit: limit)
    }
}

// MARK: - Follow Errors

enum FollowError: LocalizedError {
    case authorNotFound
    case cannotFollowSelf
    case alreadyFollowing
    case notFollowing
    
    var errorDescription: String? {
        switch self {
        case .authorNotFound:
            return "Author not found"
        case .cannotFollowSelf:
            return "You cannot follow yourself"
        case .alreadyFollowing:
            return "You are already following this author"
        case .notFollowing:
            return "You are not following this author"
        }
    }
}
