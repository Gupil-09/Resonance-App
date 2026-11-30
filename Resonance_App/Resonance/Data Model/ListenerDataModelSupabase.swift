//
//  ListenerDataModelSupabase.swift
//  Resonance
//
//  Supabase-backed listener data model.
//  Replaces local JSON persistence in ListenerDataModel for
//  library, catalog, and listener profile operations.
//

import Foundation

final class ListenerDataModelSupabase {

    static let shared = ListenerDataModelSupabase()
    private let supabase = SupabaseDataService.shared

    // In-memory caches
    private(set) var cachedListener: Listener?
    private(set) var cachedLibrary: [SupabaseDataService.SupabaseLibraryItem] = []
    private(set) var cachedPublishedBooks: [SupabasePublishedBook] = []
    private var cachedLibraryListenerId: UUID?
    private var lastPublishedBooksSyncAt: Date?
    private var lastLibrarySyncAt: Date?
    private var inFlightPublishedBooksSync: Task<[SupabasePublishedBook], Error>?
    private var inFlightLibrarySync: Task<[SupabaseDataService.SupabaseLibraryItem], Error>?
    private let publishedBooksCacheTTL: TimeInterval = 20
    private let libraryCacheTTL: TimeInterval = 10
    private let publishedBooksDiskCacheFilename = "listener_published_books_cache_v1.json"

    private var visiblePublishedBooks: [SupabasePublishedBook] {
        let blockedAuthorIds = ModerationService.shared.blockedAuthorIds
        guard !blockedAuthorIds.isEmpty else { return cachedPublishedBooks }
        return cachedPublishedBooks.filter { !blockedAuthorIds.contains($0.authorId) }
    }

    private init() {
        restorePublishedBooksCacheFromDisk()
    }

    // MARK: - Listener CRUD

    func getCurrentListener() async throws -> Listener? {
        if let cached = cachedListener { return cached }

        guard let currentUser = try await UserDataModelSupabase.shared.getCurrentUser() else {
            return nil
        }

        let listener = try await supabase.getListener(byUserId: currentUser.id)
        cachedListener = listener
        return listener
    }

    func getListener(for userId: UUID) async throws -> Listener? {
        return try await supabase.getListener(byUserId: userId)
    }

    func getListenerById(_ listenerId: UUID) async throws -> Listener? {
        return try await supabase.getListener(byId: listenerId)
    }

    func createListener(userId: UUID) async throws -> Listener {
        let listener = try await supabase.createListener(userId: userId)
        cachedListener = listener
        return listener
    }

    func updateListener(_ listener: Listener) async throws {
        try await supabase.updateListener(listener)
        if listener.id == cachedListener?.id {
            cachedListener = listener
        }
    }

    // MARK: - Published Books Catalog

    /// Fetches all published books from Supabase.
    /// Uses a short-lived cache + in-flight dedupe so repeated screen opens don't refetch immediately.
    func syncPublishedBooks(forceRefresh: Bool = false) async throws -> [SupabasePublishedBook] {
        if !forceRefresh,
           !cachedPublishedBooks.isEmpty,
           let lastSync = lastPublishedBooksSyncAt,
           Date().timeIntervalSince(lastSync) < publishedBooksCacheTTL {
            _ = try? await ModerationService.shared.refreshCurrentUserBlocks()
            NotificationCenter.default.post(name: .listenerCatalogChanged, object: nil)
            return visiblePublishedBooks
        }

        if let inFlightPublishedBooksSync {
            return try await inFlightPublishedBooksSync.value
        }

        let task = Task<[SupabasePublishedBook], Error> {
            let previousBooks = self.cachedPublishedBooks
            let books = try await self.supabase.getPublishedBooks()

            // Guard against transient empty responses (auth/RLS races, brief backend issues)
            // so dashboard content doesn't suddenly disappear after launch.
            if books.isEmpty && !previousBooks.isEmpty {
                _ = try? await ModerationService.shared.refreshCurrentUserBlocks()
                NotificationCenter.default.post(name: .listenerCatalogChanged, object: nil)
                return self.visiblePublishedBooks
            }

            self.cachedPublishedBooks = books
            self.persistPublishedBooksCacheToDisk(books)
            self.lastPublishedBooksSyncAt = Date()
            _ = try? await ModerationService.shared.refreshCurrentUserBlocks()
            NotificationCenter.default.post(name: .listenerCatalogChanged, object: nil)
            return self.visiblePublishedBooks
        }

        inFlightPublishedBooksSync = task
        defer { inFlightPublishedBooksSync = nil }
        return try await task.value
    }

    /// Returns the currently cached listener-visible catalog (after moderation filtering).
    func getVisiblePublishedBooksFromCache() -> [SupabasePublishedBook] {
        return visiblePublishedBooks
    }

    func getTrendingAudiobooks(limit: Int = 10) -> [SupabasePublishedBook] {
        return Array(visiblePublishedBooks
            .sorted { $0.totalPlays > $1.totalPlays }
            .prefix(limit))
    }

    func getNewReleases(limit: Int = 10) -> [SupabasePublishedBook] {
        return Array(visiblePublishedBooks
            .sorted { $0.publishedDate > $1.publishedDate }
            .prefix(limit))
    }

    func getFeaturedAudiobooks(limit: Int = 10) -> [SupabasePublishedBook] {
        return Array(visiblePublishedBooks
            .sorted { $0.averageRating > $1.averageRating }
            .prefix(limit))
    }

    func getRecommendedAudiobooks(limit: Int = 10) -> [SupabasePublishedBook] {
        // Simple recommendation: highest rated that user hasn't added to library
        let libraryBookIds = Set(cachedLibrary.map(\.publishedBookId))
        let notInLibrary = visiblePublishedBooks.filter { !libraryBookIds.contains($0.id) }
        return Array(notInLibrary.sorted { $0.averageRating > $1.averageRating }.prefix(limit))
    }

    /// Search published books by title, author, or genre.
    func searchBooks(query: String) -> [SupabasePublishedBook] {
        let lowered = query.lowercased()
        return visiblePublishedBooks.filter {
            $0.title.lowercased().contains(lowered) ||
            $0.authorName.lowercased().contains(lowered) ||
            $0.genre.lowercased().contains(lowered)
        }
    }

    func publishedBookId(forBookId bookId: UUID) -> UUID? {
        return cachedPublishedBooks.first(where: { $0.bookId == bookId || $0.id == bookId })?.id
    }

    // MARK: - Library

    func getLibrary(forceRefresh: Bool = false) async throws -> [SupabaseDataService.SupabaseLibraryItem] {
        guard let listener = try await getCurrentListener() else { return [] }

        if cachedLibraryListenerId != listener.id {
            cachedLibraryListenerId = listener.id
            cachedLibrary = []
            lastLibrarySyncAt = nil
            inFlightLibrarySync?.cancel()
            inFlightLibrarySync = nil
        }

        if !forceRefresh,
           !cachedLibrary.isEmpty,
           let lastSync = lastLibrarySyncAt,
           Date().timeIntervalSince(lastSync) < libraryCacheTTL {
            await MainActor.run {
                ListenerDataModel.shared.reconcileLibraryFromSupabase(
                    self.cachedLibrary,
                    publishedBooks: self.visiblePublishedBooks
                )
            }
            return cachedLibrary
        }

        if let inFlightLibrarySync {
            return try await inFlightLibrarySync.value
        }

        let task = Task<[SupabaseDataService.SupabaseLibraryItem], Error> {
            let items = try await self.supabase.getLibrary(forListenerId: listener.id)

            if self.cachedPublishedBooks.isEmpty {
                self.cachedLibrary = items
                self.cachedLibraryListenerId = listener.id
                self.lastLibrarySyncAt = Date()
                // Cannot rebuild local LibraryItem objects without published book metadata.
                return items
            }

            let publishedBookIds = Set(self.cachedPublishedBooks.map(\.id))
            let visiblePublishedBookIds = Set(self.visiblePublishedBooks.map(\.id))
            
            // Filter out items where the published book no longer exists
            let validItems = items.filter { item in
                publishedBookIds.contains(item.publishedBookId) && visiblePublishedBookIds.contains(item.publishedBookId)
            }
            
            // Remove orphaned items from Supabase if any were filtered out
            let orphanedItems = items.filter { item in
                !publishedBookIds.contains(item.publishedBookId)
            }
            
            if !orphanedItems.isEmpty {
                Task {
                    for orphan in orphanedItems {
                        try? await self.supabase.removeFromLibrary(listenerId: listener.id, publishedBookId: orphan.publishedBookId)
                    }
                }
            }
            
            self.cachedLibrary = validItems
            self.cachedLibraryListenerId = listener.id
            self.lastLibrarySyncAt = Date()
            await MainActor.run {
                ListenerDataModel.shared.reconcileLibraryFromSupabase(
                    validItems,
                    publishedBooks: self.visiblePublishedBooks
                )
            }
            return validItems
        }

        inFlightLibrarySync = task
        defer { inFlightLibrarySync = nil }
        return try await task.value
    }

    func addToLibrary(publishedBookId: UUID) async throws {
        var listener = try await getCurrentListener()
        
        //  AUTO-CREATE LISTENER IF IT DOESN'T EXIST IN SUPABASE
        if listener == nil {
            guard let currentUser = try await UserDataModelSupabase.shared.getCurrentUser() else {
                throw NSError(domain: "ListenerDataModelSupabase", code: -1, userInfo: [NSLocalizedDescriptionKey: "No current user"])
            }
            listener = try await createListener(userId: currentUser.id)
        }
        
        guard let listener = listener else {
            throw NSError(domain: "ListenerDataModelSupabase", code: -1, userInfo: [NSLocalizedDescriptionKey: "No listener"])
        }
        
        do {
            try await supabase.addToLibrary(listenerId: listener.id, publishedBookId: publishedBookId)
        } catch {
            let message = String(describing: error).lowercased()
            let isDuplicate = message.contains("23505") || message.contains("duplicate key")
            if isDuplicate {
            } else {
                throw error
            }
        }
        // Refresh cache
        _ = try await getLibrary(forceRefresh: true)
    }

    func removeFromLibrary(publishedBookId: UUID) async throws {
        guard let listener = try await getCurrentListener() else { return }
        try await supabase.removeFromLibrary(listenerId: listener.id, publishedBookId: publishedBookId)
        cachedLibrary.removeAll { $0.publishedBookId == publishedBookId }
    }

    func updatePlaybackPosition(libraryItemId: UUID, position: Double, chapter: Int, isCompleted: Bool) async throws {
        try await supabase.updateLibraryItem(id: libraryItemId, playbackPosition: position, currentChapter: chapter, isCompleted: isCompleted)
        if let idx = cachedLibrary.firstIndex(where: { $0.id == libraryItemId }) {
            cachedLibrary[idx].playbackPosition = position
            cachedLibrary[idx].currentChapter = chapter
            cachedLibrary[idx].isCompleted = isCompleted
        }
    }

    /// Convenience: update playback position by publishedBookId (looks up library item in cache).
    func updatePlaybackPosition(publishedBookId: UUID, position: Double, chapter: Int, isCompleted: Bool) async throws {
        if let item = cachedLibrary.first(where: { $0.publishedBookId == publishedBookId }) {
            try await updatePlaybackPosition(libraryItemId: item.id, position: position, chapter: chapter, isCompleted: isCompleted)
        } else {
            // Item not in cache — try to refresh and retry
            _ = try await getLibrary(forceRefresh: true)
            if let item = cachedLibrary.first(where: { $0.publishedBookId == publishedBookId }) {
                try await updatePlaybackPosition(libraryItemId: item.id, position: position, chapter: chapter, isCompleted: isCompleted)
            } else {
                // Ensure playback progress still persists for newly started books.
                try await addToLibrary(publishedBookId: publishedBookId)
                _ = try await getLibrary(forceRefresh: true)
                if let item = cachedLibrary.first(where: { $0.publishedBookId == publishedBookId }) {
                    try await updatePlaybackPosition(
                        libraryItemId: item.id,
                        position: position,
                        chapter: chapter,
                        isCompleted: isCompleted
                    )
                }
            }
        }
    }

    /// Returns library items that are in-progress (started but not completed).
    func getContinueListening(limit: Int = 5) -> [SupabaseDataService.SupabaseLibraryItem] {
        return Array(cachedLibrary
            .filter { $0.playbackPosition > 0 && !$0.isCompleted }
            .sorted { ($0.lastPlayedAt ?? .distantPast) > ($1.lastPlayedAt ?? .distantPast) }
            .prefix(limit))
    }

    // MARK: - Bookmarks

    func addBookmark(publishedBookId: UUID, chapterIndex: Int, positionSeconds: Double, note: String? = nil) async throws {
        guard let listener = try await getCurrentListener() else { return }
        try await supabase.addBookmark(listenerId: listener.id, publishedBookId: publishedBookId, chapterIndex: chapterIndex, positionSeconds: positionSeconds, note: note)
    }

    func getBookmarks(publishedBookId: UUID? = nil) async throws -> [SupabaseDataService.SupabaseBookmark] {
        guard let listener = try await getCurrentListener() else { return [] }
        return try await supabase.getBookmarks(forListenerId: listener.id, publishedBookId: publishedBookId)
    }

    func deleteBookmark(id: UUID) async throws {
        try await supabase.deleteBookmark(id: id)
    }

    // MARK: - Reviews

    func addReview(publishedBookId: UUID, rating: Double, reviewText: String? = nil) async throws {
        guard let listener = try await getCurrentListener() else { return }
        try await supabase.addReview(listenerId: listener.id, publishedBookId: publishedBookId, rating: rating, reviewText: reviewText)
    }

    func getReviews(forPublishedBookId publishedBookId: UUID) async throws -> [SupabaseDataService.SupabaseReview] {
        return try await supabase.getReviews(forPublishedBookId: publishedBookId)
    }

    @discardableResult
    func submitRating(forBookId bookId: UUID, rating: Double, reviewText: String? = nil) async throws -> SupabasePublishedBook? {
        let boundedRating = max(1.0, min(5.0, rating))

        guard let publishedBook = try await resolvePublishedBook(forBookId: bookId) else {
            throw NSError(
                domain: "ListenerDataModelSupabase",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "Published book not found for rating submission."]
            )
        }

        try await addReview(publishedBookId: publishedBook.id, rating: boundedRating, reviewText: reviewText)

        var refreshedBook = (try? await supabase.getPublishedBook(byId: publishedBook.id)) ?? publishedBook

        if let ratingStats = try? await supabase.getRatingStats(forPublishedBookId: publishedBook.id) {
            refreshedBook.averageRating = ratingStats.averageRating
            refreshedBook.totalRatings = ratingStats.totalRatings
        }

        let livePlays = (try? await supabase.getBookTotalPlays(bookId: refreshedBook.bookId)) ?? refreshedBook.totalPlays
        let liveListeners = (try? await supabase.getBookUniqueListeners(bookId: refreshedBook.bookId)) ?? refreshedBook.totalListeners
        refreshedBook.totalPlays = max(refreshedBook.totalPlays, livePlays)
        refreshedBook.totalListeners = max(refreshedBook.totalListeners, liveListeners)

        updateCachedPublishedBook(refreshedBook)
        NotificationCenter.default.post(name: .listenerCatalogChanged, object: nil)
        return refreshedBook
    }

    // MARK: - Follower System

    func followAuthor(authorId: UUID) async throws -> Bool {
        guard var listener = try await getCurrentListener() else { return false }
        guard !listener.followingAuthors.contains(authorId) else { return false }
        listener.followingAuthors.append(authorId)
        try await supabase.updateListener(listener)
        cachedListener = listener
        return true
    }

    func unfollowAuthor(authorId: UUID) async throws -> Bool {
        guard var listener = try await getCurrentListener() else { return false }
        listener.followingAuthors.removeAll { $0 == authorId }
        try await supabase.updateListener(listener)
        cachedListener = listener
        return true
    }

    func isFollowing(authorId: UUID) -> Bool {
        return cachedListener?.followingAuthors.contains(authorId) ?? false
    }

    // MARK: - Cache

    func clearCache() {
        inFlightPublishedBooksSync?.cancel()
        inFlightLibrarySync?.cancel()
        inFlightPublishedBooksSync = nil
        inFlightLibrarySync = nil
        cachedListener = nil
        cachedLibrary = []
        cachedPublishedBooks = []
        cachedLibraryListenerId = nil
        lastPublishedBooksSyncAt = nil
        lastLibrarySyncAt = nil
        persistPublishedBooksCacheToDisk([])
    }

    private var publishedBooksDiskCacheURL: URL {
        let baseDirectory = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return baseDirectory.appendingPathComponent(publishedBooksDiskCacheFilename)
    }

    private func restorePublishedBooksCacheFromDisk() {
        let url = publishedBooksDiskCacheURL
        guard let data = try? Data(contentsOf: url) else { return }
        guard let books = try? JSONDecoder().decode([SupabasePublishedBook].self, from: data) else { return }
        guard !books.isEmpty else { return }
        cachedPublishedBooks = books
    }

    private func persistPublishedBooksCacheToDisk(_ books: [SupabasePublishedBook]) {
        let url = publishedBooksDiskCacheURL
        if books.isEmpty {
            try? FileManager.default.removeItem(at: url)
            return
        }

        do {
            let data = try JSONEncoder().encode(books)
            try data.write(to: url, options: [.atomic])
        } catch {
            // Best effort cache write; ignore failures to avoid blocking UI/data flow.
        }
    }

    private func resolvePublishedBook(forBookId bookId: UUID) async throws -> SupabasePublishedBook? {
        if let cached = cachedPublishedBooks.first(where: { $0.id == bookId || $0.bookId == bookId }) {
            return cached
        }

        if let remoteByBookId = try await supabase.getPublishedBook(byBookId: bookId) {
            updateCachedPublishedBook(remoteByBookId)
            return remoteByBookId
        }

        if let remoteById = try await supabase.getPublishedBook(byId: bookId) {
            updateCachedPublishedBook(remoteById)
            return remoteById
        }

        return nil
    }

    private func updateCachedPublishedBook(_ book: SupabasePublishedBook) {
        if let index = cachedPublishedBooks.firstIndex(where: { $0.id == book.id || $0.bookId == book.bookId }) {
            cachedPublishedBooks[index] = book
        } else {
            cachedPublishedBooks.append(book)
        }
        persistPublishedBooksCacheToDisk(cachedPublishedBooks)
    }
}
