//
//  Listner.swift
//  Resonance-App
//
//  Created by srishti  on 11/11/25.
//

import Foundation


// MARK: - Listener Data Models

struct Listener: Equatable, Codable {
    let id: UUID
    var userId: UUID
    var preferences: ListenerPreferences
    var stats: ListenerStats
    var achievements: [ListenerAchievement]
    var memberSince: Date
    var profileImageURL: String?
    var followingAuthors: [UUID]
    
    enum CodingKeys: String, CodingKey {
        case id
        case userId = "user_id"
        case preferences
        case stats
        case achievements
        case memberSince = "member_since"
        case profileImageURL = "profile_image_url"
        case followingAuthors = "following_authors"
    }
    
    init(userId: UUID, preferences: ListenerPreferences = ListenerPreferences()) {
        self.id = UUID()
        self.userId = userId
        self.preferences = preferences
        self.stats = ListenerStats()
        self.achievements = []
        self.memberSince = Date()
        self.followingAuthors = []
    }
    
    static func ==(lhs: Listener, rhs: Listener) -> Bool {
        return lhs.id == rhs.id
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        id = try container.decode(UUID.self, forKey: .id)
        userId = try container.decode(UUID.self, forKey: .userId)
        preferences = Self.decodeFlexibleValue(
            ListenerPreferences.self,
            from: container,
            key: .preferences,
            defaultValue: ListenerPreferences()
        )
        stats = Self.decodeFlexibleValue(
            ListenerStats.self,
            from: container,
            key: .stats,
            defaultValue: ListenerStats()
        )
        achievements = Self.decodeFlexibleArray(
            ListenerAchievement.self,
            from: container,
            key: .achievements
        )
        memberSince = Self.decodeFlexibleDate(from: container, key: .memberSince) ?? Date()
        profileImageURL = try container.decodeIfPresent(String.self, forKey: .profileImageURL)
        followingAuthors = Self.decodeFlexibleArray(UUID.self, from: container, key: .followingAuthors)
    }

    private static func decodeFlexibleValue<T: Decodable>(
        _ type: T.Type,
        from container: KeyedDecodingContainer<CodingKeys>,
        key: CodingKeys,
        defaultValue: T
    ) -> T {
        if let directValue = try? container.decode(T.self, forKey: key) {
            return directValue
        }

        guard let jsonString = try? container.decode(String.self, forKey: key),
              let jsonData = jsonString.data(using: .utf8),
              let decodedValue = try? JSONDecoder().decode(T.self, from: jsonData) else {
            return defaultValue
        }

        return decodedValue
    }

    private static func decodeFlexibleArray<T: Decodable>(
        _ type: T.Type,
        from container: KeyedDecodingContainer<CodingKeys>,
        key: CodingKeys
    ) -> [T] {
        if let directArray = try? container.decode([T].self, forKey: key) {
            return directArray
        }

        guard let jsonString = try? container.decode(String.self, forKey: key),
              let jsonData = jsonString.data(using: .utf8),
              let decodedArray = try? JSONDecoder().decode([T].self, from: jsonData) else {
            return []
        }

        return decodedArray
    }

    private static func decodeFlexibleDate(
        from container: KeyedDecodingContainer<CodingKeys>,
        key: CodingKeys
    ) -> Date? {
        if let date = try? container.decode(Date.self, forKey: key) {
            return date
        }

        guard let dateString = try? container.decode(String.self, forKey: key) else {
            return nil
        }

        if let date = ISO8601DateFormatter().date(from: dateString) {
            return date
        }

        let formatterWithFractional = ISO8601DateFormatter()
        formatterWithFractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatterWithFractional.date(from: dateString)
    }
}

struct ListenerStats: Equatable, Codable {
    var totalListeningTime: TimeInterval
    var booksCompleted: Int
    var currentStreak: Int
    var totalBooksPlayed: Int
    var booksDownloaded: Int
    var totalBookmarks: Int
    var favoriteGenres: [ListenerGenre]
    var weeklyListeningGoal: TimeInterval
    var weeklyProgress: TimeInterval
    
    init(totalListeningTime: TimeInterval = 0, booksCompleted: Int = 0, currentStreak: Int = 0,
         totalBooksPlayed: Int = 0, booksDownloaded: Int = 0, totalBookmarks: Int = 0,
         weeklyListeningGoal: TimeInterval = 7 * 3600, weeklyProgress: TimeInterval = 0) {
        self.totalListeningTime = totalListeningTime
        self.booksCompleted = booksCompleted
        self.currentStreak = currentStreak
        self.totalBooksPlayed = totalBooksPlayed
        self.booksDownloaded = booksDownloaded
        self.totalBookmarks = totalBookmarks
        self.favoriteGenres = []
        self.weeklyListeningGoal = weeklyListeningGoal
        self.weeklyProgress = weeklyProgress
    }
}

struct ListenerPreferences: Equatable, Codable {
    var playbackSpeed: Double
    var autoPlay: Bool
    var skipSilence: Bool
    var sleepTimerEnabled: Bool
    var sleepTimerDuration: TimeInterval
    var downloadQuality: ListenerDownloadQuality
    var wifiOnlyDownloads: Bool
    var experienceMode: ListenerExperienceMode
    var notificationsEnabled: Bool
    var shareProgress: Bool
    var darkModeEnabled: Bool
    
    init(playbackSpeed: Double = 1.0, autoPlay: Bool = true, skipSilence: Bool = false,
         sleepTimerEnabled: Bool = false, sleepTimerDuration: TimeInterval = 1800,
         downloadQuality: ListenerDownloadQuality = .high, wifiOnlyDownloads: Bool = true,
         experienceMode: ListenerExperienceMode = .pureNarration, notificationsEnabled: Bool = true,
         shareProgress: Bool = true, darkModeEnabled: Bool = false) {
        self.playbackSpeed = playbackSpeed
        self.autoPlay = autoPlay
        self.skipSilence = skipSilence
        self.sleepTimerEnabled = sleepTimerEnabled
        self.sleepTimerDuration = sleepTimerDuration
        self.downloadQuality = downloadQuality
        self.wifiOnlyDownloads = wifiOnlyDownloads
        self.experienceMode = experienceMode
        self.notificationsEnabled = notificationsEnabled
        self.shareProgress = shareProgress
        self.darkModeEnabled = darkModeEnabled
    }
}

struct ListenerAudiobook: Equatable, Codable {
    let id: UUID
    var bookId: UUID
    var title: String
    var authorName: String
    var authorId: UUID
    var genre: ListenerGenre
    var duration: TimeInterval
    var rating: Double
    var reviewCount: Int
    var coverImageURL: String?
    var audioFileURL: String?
    var description: String
    var chapters: [ListenerChapter]
    var experienceModes: [ListenerExperienceMode]
    var releaseDate: Date
    var isFeatured: Bool
    var isNewRelease: Bool
    var tags: [String]
    
    init(id: UUID? = nil, bookId: UUID, title: String, authorName: String, authorId: UUID, genre: ListenerGenre,
         duration: TimeInterval, description: String) {
        self.id = id ?? bookId
        self.bookId = bookId
        self.title = title
        self.authorName = authorName
        self.authorId = authorId
        self.genre = genre
        self.duration = duration
        self.rating = 0.0
        self.reviewCount = 0
        self.description = description
        self.audioFileURL = nil
        self.chapters = []
        self.experienceModes = [.pureNarration, .lightMusic]
        self.releaseDate = Date()
        self.isFeatured = false
        self.isNewRelease = true
        self.tags = []
    }
    
    static func ==(lhs: ListenerAudiobook, rhs: ListenerAudiobook) -> Bool {
        return lhs.id == rhs.id
    }
}

extension ListenerAudiobook {
    func normalizedForBookId() -> ListenerAudiobook {
        guard id != bookId else { return self }

        var normalized = ListenerAudiobook(
            id: bookId,
            bookId: bookId,
            title: title,
            authorName: authorName,
            authorId: authorId,
            genre: genre,
            duration: duration,
            description: description
        )

        normalized.rating = rating
        normalized.reviewCount = reviewCount
        normalized.coverImageURL = coverImageURL
        normalized.audioFileURL = audioFileURL
        normalized.chapters = chapters
        normalized.experienceModes = experienceModes
        normalized.releaseDate = releaseDate
        normalized.isFeatured = isFeatured
        normalized.isNewRelease = isNewRelease
        normalized.tags = tags

        return normalized
    }

    var coverImageCandidates: [String?] {
        var candidates: [String?] = []
        var seen: Set<String> = []

        func appendCandidate(_ value: String?) {
            guard let value else { return }
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            if seen.insert(trimmed).inserted {
                candidates.append(trimmed)
            }
        }

        appendCandidate(coverImageURL)
        if let published = ListenerDataModelSupabase.shared.cachedPublishedBooks.first(where: {
            $0.bookId == bookId || $0.bookId == id || $0.id == bookId || $0.id == id
        }) {
            appendCandidate(published.coverImageURL)
            appendCandidate(published.coverImagePath)
        }

        var identifiers: [UUID] = []
        for identifier in [bookId, id] where !identifiers.contains(identifier) {
            identifiers.append(identifier)
        }

        for identifier in identifiers {
            let uuid = identifier.uuidString
            appendCandidate("covers/\(uuid).jpg")
            appendCandidate("\(uuid).jpg")
            appendCandidate("covers/Book_Cover_\(uuid).jpg")
            appendCandidate("Book_Cover_\(uuid).jpg")
            appendCandidate("Images/Book_Cover_\(uuid).jpg")
        }

        return candidates
    }
}

struct ListenerChapter: Equatable, Codable {
    let id: UUID
    var title: String
    var duration: TimeInterval
    var order: Int
    var startTime: TimeInterval
    var audioUrl: String?      // Supabase public URL for this chapter's m4a
    var bucketName: String?    // Supabase bucket containing this chapter

    init(title: String,
         duration: TimeInterval,
         order: Int,
         startTime: TimeInterval = 0,
         audioUrl: String? = nil,
         bucketName: String? = nil) {
        self.id = UUID()
        self.title = title
        self.duration = duration
        self.order = order
        self.startTime = startTime
        self.audioUrl = audioUrl
        self.bucketName = bucketName
    }

    static func ==(lhs: ListenerChapter, rhs: ListenerChapter) -> Bool {
        return lhs.id == rhs.id
    }
}

struct ListeningSession: Equatable, Codable {
    let id: UUID
    let audiobookId: UUID
    var startTime: Date
    var endTime: Date?
    var duration: TimeInterval
    var currentPosition: TimeInterval
    var chapterIndex: Int
    var completionPercentage: Double
    var experienceMode: ListenerExperienceMode
    var playbackSpeed: Double
    
    init(audiobookId: UUID, chapterIndex: Int = 0) {
        self.id = UUID()
        self.audiobookId = audiobookId
        self.startTime = Date()
        self.duration = 0
        self.currentPosition = 0
        self.chapterIndex = chapterIndex
        self.completionPercentage = 0.0
        self.experienceMode = .pureNarration
        self.playbackSpeed = 1.0
    }
    
    static func ==(lhs: ListeningSession, rhs: ListeningSession) -> Bool {
        return lhs.id == rhs.id
    }
}

struct Bookmark: Equatable, Codable {
    let id: UUID
    let audiobookId: UUID
    var chapterIndex: Int
    var timestamp: TimeInterval
    var note: String?
    var createdAt: Date
    var audiobookTitle: String
    
    init(audiobookId: UUID, chapterIndex: Int, timestamp: TimeInterval, note: String? = nil,
         audiobookTitle: String = "") {
        self.id = UUID()
        self.audiobookId = audiobookId
        self.chapterIndex = chapterIndex
        self.timestamp = timestamp
        self.note = note
        self.createdAt = Date()
        self.audiobookTitle = audiobookTitle
    }
    
    static func ==(lhs: Bookmark, rhs: Bookmark) -> Bool {
        return lhs.id == rhs.id
    }
}

struct Download: Equatable, Codable {
    let id: UUID
    let audiobookId: UUID
    var status: ListenerDownloadStatus
    var progress: Double
    var fileSize: Int64
    var downloadedSize: Int64
    var downloadedAt: Date
    var quality: ListenerDownloadQuality
    
    init(audiobookId: UUID, quality: ListenerDownloadQuality = .high) {
        self.id = UUID()
        self.audiobookId = audiobookId
        self.status = .queued
        self.progress = 0.0
        self.fileSize = 0
        self.downloadedSize = 0
        self.downloadedAt = Date()
        self.quality = quality
    }
    
    static func ==(lhs: Download, rhs: Download) -> Bool {
        return lhs.id == rhs.id
    }
}

struct LibraryItem: Equatable, Codable {
    var audiobook: ListenerAudiobook
    var progress: Double
    var lastListened: Date
    var isDownloaded: Bool
    var isFinished: Bool
    var completedAt: Date?
    var addedAt: Date
    var currentChapter: Int
    var currentPosition: TimeInterval
    var isFavorite: Bool
    
    init(audiobook: ListenerAudiobook) {
        self.audiobook = audiobook
        self.progress = 0.0
        self.lastListened = Date()
        self.isDownloaded = false
        self.isFinished = false
        self.completedAt = nil
        self.addedAt = Date()
        self.currentChapter = 0
        self.currentPosition = 0
        self.isFavorite = false
    }
    
    var isCompleted: Bool { isFinished || progress >= 1.0 }
    
    static func ==(lhs: LibraryItem, rhs: LibraryItem) -> Bool {
        return lhs.audiobook.id == rhs.audiobook.id
    }
}

struct NowPlaying: Equatable, Codable {
    let audiobookId: UUID
    var currentPosition: TimeInterval
    var currentChapter: Int
    var experienceMode: ListenerExperienceMode
    var playbackSpeed: Double
    var isPlaying: Bool
    var lastUpdated: Date
    
    init(audiobookId: UUID) {
        self.audiobookId = audiobookId
        self.currentPosition = 0
        self.currentChapter = 0
        self.experienceMode = .pureNarration
        self.playbackSpeed = 1.0
        self.isPlaying = false
        self.lastUpdated = Date()
    }
    
    static func ==(lhs: NowPlaying, rhs: NowPlaying) -> Bool {
        return lhs.audiobookId == rhs.audiobookId
    }
}

struct SearchResult: Equatable, Codable {
    let audiobook: ListenerAudiobook
    var relevance: Double
    var matchedFields: [String]
    
    init(audiobook: ListenerAudiobook, relevance: Double = 0.0, matchedFields: [String] = []) {
        self.audiobook = audiobook
        self.relevance = relevance
        self.matchedFields = matchedFields
    }
    
    static func ==(lhs: SearchResult, rhs: SearchResult) -> Bool {
        return lhs.audiobook.id == rhs.audiobook.id
    }
}

struct Review: Equatable, Codable {
    let id: UUID
    let audiobookId: UUID
    let listenerId: UUID
    var rating: Double
    var reviewText: String?
    var createdAt: Date
    var isHelpful: Int
    
    init(audiobookId: UUID, listenerId: UUID, rating: Double, reviewText: String? = nil) {
        self.id = UUID()
        self.audiobookId = audiobookId
        self.listenerId = listenerId
        self.rating = rating
        self.reviewText = reviewText
        self.createdAt = Date()
        self.isHelpful = 0
    }
    
    static func ==(lhs: Review, rhs: Review) -> Bool {
        return lhs.id == rhs.id
    }
}

struct Playlist: Equatable, Codable {
    let id: UUID
    let listenerId: UUID
    var name: String
    var description: String?
    var audiobookIds: [UUID]
    var coverImageURL: String?
    var isPublic: Bool
    var createdAt: Date
    var updatedAt: Date
    
    init(listenerId: UUID, name: String, description: String? = nil) {
        self.id = UUID()
        self.listenerId = listenerId
        self.name = name
        self.description = description
        self.audiobookIds = []
        self.isPublic = false
        self.createdAt = Date()
        self.updatedAt = Date()
    }
    
    static func ==(lhs: Playlist, rhs: Playlist) -> Bool {
        return lhs.id == rhs.id
    }
}

// MARK: - Listener Supporting Enums

enum DashboardSection: Int, CaseIterable, Codable {
    case trending = 0
    case popular = 1
    case recommended = 2
    case featured = 3
    case continueListening = 4
    case recentlyAdded = 5
    
    var title: String {
        switch self {
        case .trending:
            return "Trending"
        case .popular:
            return "Popular This Week"
        case .recommended:
            return "Recommended for You"
        case .featured:
            return "Featured"
        case .continueListening:
            return "Continue Listening"
        case .recentlyAdded:
            return "Recently Added"
        }
    }
    
    var iconName: String {
        switch self {
        case .trending:
            return "chart.line.uptrend.xyaxis"
        case .popular:
            return "flame.fill"
        case .recommended:
            return "star.fill"
        case .featured:
            return "crown.fill"
        case .continueListening:
            return "clock.arrow.circlepath"
        case .recentlyAdded:
            return "clock.fill"
        }
    }
    
    var showSeeAll: Bool {
        return self != .continueListening
    }
}

enum ListenerExperienceMode: String, Codable, CaseIterable {
    case pureNarration = "Pure Narration"
    case lightMusic = "Light Music"
}

enum ListenerDownloadStatus: String, Codable {
    case queued
    case downloading
    case completed
    case failed
    case paused
}

enum ListenerDownloadQuality: String, Codable, CaseIterable {
    case low = "64 kbps"
    case medium = "128 kbps"
    case high = "256 kbps"
}

enum ListenerGenre: String, Codable, CaseIterable {
    case fiction = "Fiction"
    case nonFiction = "Non-Fiction"
    case mystery = "Mystery"
    case romance = "Romance"
    case sciFi = "Sci-Fi"
    case biography = "Biography"
    case selfHelp = "Self-Help"
    case thriller = "Thriller"
    case fantasy = "Fantasy"
    case philosophy = "Philosophy"
    case crime = "Crime"
    case memoir = "Memoir"
    case adventure = "Adventure"
}

struct ListenerAchievement: Equatable, Codable {
    let id: UUID
    let name: String
    let description: String
    let iconName: String
    var progress: Double
    var isUnlocked: Bool
    var unlockedAt: Date?
    
    init(name: String, description: String, iconName: String) {
        self.id = UUID()
        self.name = name
        self.description = description
        self.iconName = iconName
        self.progress = 0.0
        self.isUnlocked = false
        self.unlockedAt = nil
    }
    
    static func ==(lhs: ListenerAchievement, rhs: ListenerAchievement) -> Bool {
        return lhs.id == rhs.id
    }
}

// MARK: - Listener Data Model Manager

class ListenerDataModel {
    
    static let shared = ListenerDataModel()

    // Legacy seeded demo catalog signatures that should never surface in production UI.
    private static let legacyDemoBookIds: Set<UUID> = [
        UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
        UUID(uuidString: "22222222-2222-2222-2222-222222222222")!,
        UUID(uuidString: "33333333-3333-3333-3333-333333333333")!,
        UUID(uuidString: "44444444-4444-4444-4444-444444444444")!,
        UUID(uuidString: "55555555-5555-5555-5555-555555555555")!,
        UUID(uuidString: "66666666-6666-6666-6666-666666666666")!,
        UUID(uuidString: "77777777-7777-7777-7777-777777777777")!
    ]

    private static let legacyDemoTitleAuthorKeys: Set<String> = [
        "the midnight library|matt haig",
        "atomic habits|james clear",
        "dune|frank herbert",
        "project hail mary|andy weir",
        "becoming|michelle obama",
        "the seven husbands of evelyn hugo|taylor jenkins reid",
        "ikigai|hector garcia & francesc miralles"
    ]

    private static let legacyDemoSearchTerms: Set<String> = [
        "the midnight library",
        "atomic habits",
        "ikigai",
        "dune",
        "project hail mary",
        "becoming"
    ]
    
    private let documentsDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
    
    // Separate .json file URLs for each data type
    private let listenersArchiveURL: URL
    private let libraryArchiveURL: URL
    private let bookmarksArchiveURL: URL
    private let downloadsArchiveURL: URL
    private let listeningHistoryArchiveURL: URL
    private let reviewsArchiveURL: URL
    private let playlistsArchiveURL: URL
    private let nowPlayingArchiveURL: URL
    private let searchHistoryArchiveURL: URL
    private let availableAudiobooksArchiveURL: URL
    
    // All data stored in separate arrays (in memory)
    private(set) var listeners: [Listener] = []
    private var library: [LibraryItem] = []
    private var bookmarks: [Bookmark] = []
    private var downloads: [Download] = []
    private var listeningHistory: [ListeningSession] = []
    private var reviews: [Review] = []
    private var playlists: [Playlist] = []
    private var nowPlaying: NowPlaying?
    private var searchHistory: [String] = []
    private(set) var availableAudiobooks: [ListenerAudiobook] = []
    
    // Periodic sync timer
    private var syncTimer: Timer?
    
    // Current listener session
    private var _currentListenerId: UUID?
    private let currentListenerIdKey = "CurrentListenerId"
    
    var currentListenerId: UUID? {
        get { return _currentListenerId }
        set {
            _currentListenerId = newValue
            if let id = newValue {
                UserDefaults.standard.set(id.uuidString, forKey: currentListenerIdKey)
            } else {
                UserDefaults.standard.removeObject(forKey: currentListenerIdKey)
            }
        }
    }
    
    var currentListener: Listener? {
        guard let id = currentListenerId else { return nil }
        return getListenerById(id)
    }

    @discardableResult
    func ensureCurrentListener() -> Listener? {
        if let listener = currentListener {
            return listener
        }

        if let currentUser = UserDataModel.shared.getCurrentUser() {
            if let existing = getListener(for: currentUser.id) {
                currentListenerId = existing.id
                return existing
            }

            let created = Listener(userId: currentUser.id)
            createListener(created)
            currentListenerId = created.id
            return created
        }

        guard let firstListener = listeners.first else { return nil }
        currentListenerId = firstListener.id
        return firstListener
    }
    
    // MARK: - Debug/Reset Methods
    
    func clearAllData() {
        let urls = [listenersArchiveURL, libraryArchiveURL, bookmarksArchiveURL, 
                    downloadsArchiveURL, listeningHistoryArchiveURL, reviewsArchiveURL,
                    playlistsArchiveURL, nowPlayingArchiveURL, searchHistoryArchiveURL,
                    availableAudiobooksArchiveURL]
        
        for url in urls {
            try? FileManager.default.removeItem(at: url)
        }
        
        // Clear UserDefaults FIRST before reloading
        UserDefaults.standard.removeObject(forKey: currentListenerIdKey)
        _currentListenerId = nil
        
        // Reload fresh data
        loadAllData()
        
        // Set the current listener ID to the newly created listener
        if let firstListener = listeners.first {
            currentListenerId = firstListener.id
        }
        
    }
    
    private init() {
        // Initialize separate .json file URLs
        listenersArchiveURL = documentsDirectory.appendingPathComponent("listeners").appendingPathExtension("json")
        libraryArchiveURL = documentsDirectory.appendingPathComponent("library").appendingPathExtension("json")
        bookmarksArchiveURL = documentsDirectory.appendingPathComponent("bookmarks").appendingPathExtension("json")
        downloadsArchiveURL = documentsDirectory.appendingPathComponent("downloads").appendingPathExtension("json")
        listeningHistoryArchiveURL = documentsDirectory.appendingPathComponent("listeningHistory").appendingPathExtension("json")
        reviewsArchiveURL = documentsDirectory.appendingPathComponent("reviews").appendingPathExtension("json")
        playlistsArchiveURL = documentsDirectory.appendingPathComponent("playlists").appendingPathExtension("json")
        nowPlayingArchiveURL = documentsDirectory.appendingPathComponent("nowPlaying").appendingPathExtension("json")
        searchHistoryArchiveURL = documentsDirectory.appendingPathComponent("searchHistory").appendingPathExtension("json")
        availableAudiobooksArchiveURL = documentsDirectory.appendingPathComponent("availableAudiobooks").appendingPathExtension("json")
        
        // Load saved current listener ID
        if let savedIdString = UserDefaults.standard.string(forKey: currentListenerIdKey),
           let savedId = UUID(uuidString: savedIdString) {
            _currentListenerId = savedId
        }
        
        loadAllData()
        startPeriodicSync()
    }
    
    deinit {
        syncTimer?.invalidate()
    }
    
    // MARK: - Public Sync Method
    
    /// Call this to manually sync published books from authors to listener catalog
    func syncPublishedBooks() {
        syncFromSharedBookModel()
        var didChange = false

        if dedupeAvailableAudiobooksByBookId() {
            didChange = true
        }

        if purgeLegacyDemoDataIfNeeded() {
            didChange = true
        }

        if didChange {
            saveAvailableAudiobooks()
            NotificationCenter.default.post(name: .listenerCatalogChanged, object: nil)
        }
    }
    
    // MARK: - Periodic Sync
    
    private func startPeriodicSync() {
        // Sync every 5 minutes to catch newly published books
        syncTimer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak self] _ in
            self?.syncPublishedBooks()
        }
        
        // Keep timer running even when scrolling or UI interactions
        if let timer = syncTimer {
            RunLoop.main.add(timer, forMode: .common)
        }
        
    }
    
    // MARK: - Dashboard Methods
    
    func recalculateListenerStats(for listenerId: UUID) {
        guard let index = listeners.firstIndex(where: { $0.id == listenerId }) else { return }
        
        let userLibrary = getLibrary(for: listenerId)
        // Count finished books or books with progress >= 1.0 (100%)
        let completedCount = userLibrary.filter { $0.isFinished || $0.progress >= 1.0 }.count
        
        // Update stats
        listeners[index].stats.booksCompleted = completedCount
        listeners[index].stats.totalBooksPlayed = userLibrary.count
        
        saveListeners()
    }

    func getListenerDashboardStats(for listenerId: UUID) -> (totalBooks: Int, hoursListened: Int, currentStreak: Int, booksCompleted: Int) {
        guard let listener = getListenerById(listenerId) else {
            return (0, 0, 0, 0)
        }
        
        let totalBooks = library.filter { !isLegacyDemoBook($0.audiobook) }.count
        let safeListeningTime = listener.stats.totalListeningTime.isFinite ? listener.stats.totalListeningTime : 0
        let hoursListened = Int(safeListeningTime / 3600)
        let currentStreak = listener.stats.currentStreak
        let booksCompleted = listener.stats.booksCompleted
        
        return (totalBooks, hoursListened, currentStreak, booksCompleted)
    }
    
    func getContinueListening(for listenerId: UUID, limit: Int = 5) -> [(title: String, author: String, progress: Double, duration: TimeInterval, coverImageURL: String?)] {
        let inProgressBooks = library
            .filter { !isLegacyDemoBook($0.audiobook) }
            .filter { $0.progress > 0 && $0.progress < 1.0 }
            .sorted { $0.lastListened > $1.lastListened }
        
        let limitedBooks = Array(inProgressBooks.prefix(limit))
        
        return limitedBooks.map { item in
            return (
                item.audiobook.title,
                item.audiobook.authorName,
                item.progress,
                item.audiobook.duration,
                item.audiobook.coverImageURL
            )
        }
    }
    
    func getRecommendedAudiobooks(for listenerId: UUID, limit: Int = 10) -> [ListenerAudiobook] {
        let catalog = filteredAvailableAudiobooks()
        guard let listener = getListenerById(listenerId) else {
            return Array(catalog.prefix(limit))
        }
        
        let favoriteGenres = listener.stats.favoriteGenres
        
        var recommended = catalog.filter { audiobook in
            favoriteGenres.contains(audiobook.genre)
        }
        
        if recommended.count < limit {
            let remaining = catalog.filter { !recommended.contains($0) }
                .sorted { $0.rating > $1.rating }
            recommended.append(contentsOf: remaining)
        }
        
        return Array(recommended.prefix(limit))
    }
    
    func getNewReleases(limit: Int = 10) -> [ListenerAudiobook] {
        return filteredAvailableAudiobooks()
            .filter { $0.isNewRelease }
            .sorted { $0.releaseDate > $1.releaseDate }
            .prefix(limit)
            .map { $0 }
    }
    
    func getTrendingAudiobooks(limit: Int = 10) -> [ListenerAudiobook] {
        return filteredAvailableAudiobooks()
            .sorted { $0.reviewCount > $1.reviewCount }
            .prefix(limit)
            .map { $0 }
    }
    
    // MARK: - Listener CRUD Operations
    
    func getListener(for userId: UUID) -> Listener? {
        return listeners.first { $0.userId == userId }
    }
    
    func getListenerById(_ listenerId: UUID) -> Listener? {
        return listeners.first { $0.id == listenerId }
    }
    
    func createListener(_ listener: Listener) {
        listeners.append(listener)
        saveListeners()
        
        //  ALSO CREATE IN SUPABASE
        Task {
            do {
                if try await ListenerDataModelSupabase.shared.getListener(for: listener.userId) != nil {
                    return
                }

                _ = try await ListenerDataModelSupabase.shared.createListener(userId: listener.userId)
            } catch {
            }
        }
    }
    
    func updateListener(_ listener: Listener) {
        if let index = listeners.firstIndex(where: { $0.id == listener.id }) {
            listeners[index] = listener
            saveListeners()
        }
    }
    
    func deleteListener(_ listenerId: UUID) {
        listeners.removeAll { $0.id == listenerId }
        saveListeners()
    }
    
    // MARK: - Follower System
    
    func followAuthor(authorId: UUID, listenerId: UUID) -> Bool {
        guard let index = listeners.firstIndex(where: { $0.id == listenerId }) else { return false }
        
        // Check if already following
        if listeners[index].followingAuthors.contains(authorId) {
            return false
        }
        
        // Add to following list
        listeners[index].followingAuthors.append(authorId)
        saveListeners()
        
        // Update author's follower count in AuthorDataModel
        if let authorIndex = AuthorDataModel.shared.getAuthorById(authorId) != nil ? AuthorDataModel.shared.getAllAuthors().firstIndex(where: { $0.id == authorId }) : nil {
            var author = AuthorDataModel.shared.getAllAuthors()[authorIndex]
            author.followerCount += 1
            AuthorDataModel.shared.updateAuthor(author)
        }
        
        return true
    }
    
    func unfollowAuthor(authorId: UUID, listenerId: UUID) -> Bool {
        guard let index = listeners.firstIndex(where: { $0.id == listenerId }) else { return false }
        
        // Remove from following list
        listeners[index].followingAuthors.removeAll { $0 == authorId }
        saveListeners()
        
        // Update author's follower count in AuthorDataModel
        if let authorIndex = AuthorDataModel.shared.getAuthorById(authorId) != nil ? AuthorDataModel.shared.getAllAuthors().firstIndex(where: { $0.id == authorId }) : nil {
            var author = AuthorDataModel.shared.getAllAuthors()[authorIndex]
            author.followerCount = max(0, author.followerCount - 1)
            AuthorDataModel.shared.updateAuthor(author)
        }
        
        return true
    }
    
    func isFollowingAuthor(_ authorId: UUID, listenerId: UUID) -> Bool {
        guard let listener = listeners.first(where: { $0.id == listenerId }) else { return false }
        return listener.followingAuthors.contains(authorId)
    }
    
    func getFollowingAuthors(for listenerId: UUID) -> [UUID] {
        guard let listener = listeners.first(where: { $0.id == listenerId }) else { return [] }
        return listener.followingAuthors
    }
    
    // MARK: - Rating & Review System
    
    func submitRating(bookId: UUID, authorId: UUID, listenerId: UUID, rating: Double) -> Bool {
        guard rating >= 1.0 && rating <= 5.0 else { return false }
        
        // Check if already reviewed
        if reviews.contains(where: { $0.listenerId == listenerId && $0.audiobookId == bookId }) {
            // Update existing review
            if let index = reviews.firstIndex(where: { $0.listenerId == listenerId && $0.audiobookId == bookId }) {
                reviews[index].rating = rating
                saveReviews()
            }
        } else {
            // Create new review
            let review = Review(
                audiobookId: bookId,
                listenerId: listenerId,
                rating: rating,
                reviewText: nil
            )
            reviews.append(review)
            saveReviews()
        }
        
        // Update author's book rating
        AuthorDataModel.shared.updateBookRating(bookId: bookId, authorId: authorId, newRating: rating)
        
        return true
    }
    
    func submitReview(bookId: UUID, authorId: UUID, listenerId: UUID, rating: Double, reviewText: String?) -> Bool {
        guard rating >= 1.0 && rating <= 5.0 else { return false }
        
        // Check if already reviewed
        if let index = reviews.firstIndex(where: { $0.listenerId == listenerId && $0.audiobookId == bookId }) {
            reviews[index].rating = rating
            reviews[index].reviewText = reviewText
        } else {
            let review = Review(
                audiobookId: bookId,
                listenerId: listenerId,
                rating: rating,
                reviewText: reviewText
            )
            reviews.append(review)
        }
        
        saveReviews()
        
        // Update author's book rating
        AuthorDataModel.shared.updateBookRating(bookId: bookId, authorId: authorId, newRating: rating)
        
        return true
    }
    
    func getReview(bookId: UUID, listenerId: UUID) -> Review? {
        return reviews.first(where: { $0.listenerId == listenerId && $0.audiobookId == bookId })
    }
    
    func getAllReviews(for bookId: UUID) -> [Review] {
        return reviews.filter { $0.audiobookId == bookId }
    }
    
    // MARK: - Library Operations
    
    func getLibrary(for listenerId: UUID) -> [LibraryItem] {
        return library
            .filter { !isLegacyDemoBook($0.audiobook) }
            .sorted { $0.lastListened > $1.lastListened }
    }
    
    func getLibraryByCategory(category: String, for listenerId: UUID) -> [LibraryItem] {
        let filteredLibrary = library.filter { !isLegacyDemoBook($0.audiobook) }
        switch category {
        case "All":
            return filteredLibrary
        case "In Progress":
            return filteredLibrary.filter { $0.progress > 0 && $0.progress < 1.0 }
        case "Completed":
            return filteredLibrary.filter { $0.isCompleted }
        case "Downloaded":
            return filteredLibrary.filter { $0.isDownloaded }
        case "Favorites":
            return filteredLibrary.filter { $0.isFavorite }
        default:
            return filteredLibrary
        }
    }
    
    func getLibraryItem(audiobookId: UUID) -> LibraryItem? {
        return library.first { $0.audiobook.id == audiobookId }
    }
    
    func getLibraryItemByBookId(bookId: UUID) -> LibraryItem? {
        return library.first { $0.audiobook.bookId == bookId }
    }

    /// Align local persisted library with Supabase library rows so UI tabs share one source of truth.
    @MainActor
    func reconcileLibraryFromSupabase(
        _ supabaseItems: [SupabaseDataService.SupabaseLibraryItem],
        publishedBooks: [SupabasePublishedBook]
    ) {
        guard !supabaseItems.isEmpty else {
            // Keep local library when remote is empty to avoid data loss on transient auth/RLS failures.
            return
        }

        let publishedById = Dictionary(uniqueKeysWithValues: publishedBooks.map { ($0.id, $0) })
        var rebuilt: [LibraryItem] = []
        rebuilt.reserveCapacity(supabaseItems.count)

        
        for remoteItem in supabaseItems {
            guard let publishedBook = publishedById[remoteItem.publishedBookId] else { continue }

            let listenerBook = listenerAudiobook(from: publishedBook)
            var item = LibraryItem(audiobook: listenerBook)
            item.progress = normalizedSupabaseProgress(
                rawPlaybackPosition: remoteItem.playbackPosition,
                duration: listenerBook.duration
            )
            item.currentPosition = max(0, remoteItem.playbackPosition)
            item.currentChapter = remoteItem.currentChapter
            item.lastListened = remoteItem.lastPlayedAt ?? remoteItem.addedAt
            item.addedAt = remoteItem.addedAt
            item.isFinished = remoteItem.isCompleted
            
            // Preserve local download status (downloads are device-specific, not synced from Supabase)
            if let existingItem = library.first(where: { $0.audiobook.bookId == listenerBook.bookId }) {
                item.isDownloaded = existingItem.isDownloaded
            } else {
                item.isDownloaded = remoteItem.isDownloaded
            }
            
            rebuilt.append(item)
        }

        rebuilt.sort { $0.lastListened > $1.lastListened }
        library = rebuilt
        saveLibrary()
        
        _ = library.filter { $0.isDownloaded }.count
    }
    
    func addToLibrary(_ audiobook: ListenerAudiobook) {
        // Check if book already exists by bookId (not audiobook.id)
        if let existingIndex = library.firstIndex(where: { $0.audiobook.bookId == audiobook.bookId }) {
            // Update the existing audiobook instead of creating duplicate
            library[existingIndex].audiobook = audiobook
            library[existingIndex].lastListened = Date()
            saveLibrary()
            return
        }
        
        // New book - add to library
        let libraryItem = LibraryItem(audiobook: audiobook)
        library.append(libraryItem)
        saveLibrary()
        
        // Sync to Supabase with proper error logging - FIXED: Use publishedBookId not bookId!
        Task {
            do {
                
                // Find the published book by bookId to get the correct publishedBookId
                guard let publishedBook = ListenerDataModelSupabase.shared.cachedPublishedBooks.first(where: { $0.bookId == audiobook.bookId }) else {
                    return
                }
                
                
                // Use the published_books.id (NOT the book_id)
                try await ListenerDataModelSupabase.shared.addToLibrary(publishedBookId: publishedBook.id)
            } catch {
            }
        }
    }

    private func listenerAudiobook(from supabaseBook: SupabasePublishedBook) -> ListenerAudiobook {
        let chapters = supabaseBook.chapters.enumerated().map { index, ch in
            ListenerChapter(
                title: ch.title,
                duration: ch.duration,
                order: index,
                startTime: ch.startTime,
                audioUrl: ch.audioUrl,
                bucketName: ch.bucketName
            )
        }

        let genre = ListenerGenre(rawValue: supabaseBook.genre) ?? .fiction
        var audiobook = ListenerAudiobook(
            id: supabaseBook.bookId,
            bookId: supabaseBook.bookId,
            title: supabaseBook.title,
            authorName: supabaseBook.authorName,
            authorId: supabaseBook.authorId,
            genre: genre,
            duration: supabaseBook.resolvedDuration,
            description: supabaseBook.bookDescription
        )

        audiobook.coverImageURL = resolvedCoverURL(for: supabaseBook)
        audiobook.audioFileURL = supabaseBook.audioFileURL
        audiobook.rating = supabaseBook.averageRating
        audiobook.reviewCount = supabaseBook.totalRatings
        audiobook.chapters = chapters
        audiobook.releaseDate = supabaseBook.publishedDate
        audiobook.isFeatured = supabaseBook.totalPlays > 1000
        audiobook.isNewRelease = Date().timeIntervalSince(supabaseBook.publishedDate) < 30 * 24 * 3600
        return audiobook
    }

    private func resolvedCoverURL(for supabaseBook: SupabasePublishedBook) -> String? {
        let directCover = supabaseBook.coverImageURL?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !directCover.isEmpty {
            return directCover
        }

        let bookId = supabaseBook.bookId.uuidString
        let storagePathCandidates = [
            "covers/\(bookId).jpg",
            "\(bookId).jpg",
            "covers/Book_Cover_\(bookId).jpg",
            "Book_Cover_\(bookId).jpg"
        ]

        for storagePath in storagePathCandidates {
            if let publicURL = try? SupabaseManager.shared.getPublicURL(bucket: "covers", path: storagePath) {
                return publicURL
            }
        }

        return nil
    }

    private func normalizedSupabaseProgress(rawPlaybackPosition: Double, duration: TimeInterval) -> Double {
        guard rawPlaybackPosition.isFinite else { return 0 }
        if rawPlaybackPosition <= 1.0 {
            return min(max(rawPlaybackPosition, 0), 1)
        }
        guard duration > 0 && duration.isFinite else { return 0 }
        return min(max(rawPlaybackPosition / duration, 0), 1)
    }
    
    func updateLibraryItem(_ item: LibraryItem) {
        if let index = library.firstIndex(where: { $0.audiobook.id == item.audiobook.id }) {
            library[index] = item
            saveLibrary()
        } else {
        }
    }
    
    func updateLibraryItemProgress(audiobookId: UUID, progress: Double, currentChapter: Int, currentPosition: TimeInterval) {
        if let index = library.firstIndex(where: { $0.audiobook.id == audiobookId }) {
            let previousPosition = library[index].currentPosition
            let clampedProgress = min(max(progress, 0.0), 1.0)
            let duration = library[index].audiobook.duration
            let clampedPosition = max(0, currentPosition)
            let nearEndByProgress = clampedProgress >= 0.995
            let nearEndByPosition = duration > 0 && duration.isFinite && clampedPosition >= (duration - 1.0)
            let shouldMarkCompleted = nearEndByProgress || nearEndByPosition

            library[index].progress = shouldMarkCompleted ? 1.0 : clampedProgress
            library[index].lastListened = Date()
            library[index].currentChapter = currentChapter
            library[index].currentPosition = shouldMarkCompleted && duration.isFinite ? duration : clampedPosition
            
            // Increment listening time based on forward progress only.
            let delta = max(0, library[index].currentPosition - previousPosition)
            if delta > 0 {
                if let listenerIndex = listeners.firstIndex(where: { _ in true }) {
                    listeners[listenerIndex].stats.totalListeningTime += delta
                    listeners[listenerIndex].stats.weeklyProgress += delta
                    saveListeners()
                }

                let session = ListeningSession(audiobookId: audiobookId, chapterIndex: currentChapter)
                var updatedSession = session
                updatedSession.duration = delta
                updatedSession.currentPosition = library[index].currentPosition
                updatedSession.completionPercentage = library[index].progress * 100
                listeningHistory.append(updatedSession)
                saveListeningHistory()
#if DEBUG
                print("[StatsDebug] +\(delta)s for \(library[index].audiobook.title) totalListeningTime=\(listeners.first?.stats.totalListeningTime ?? 0)")
#endif
            }
            
            if shouldMarkCompleted && !library[index].isFinished {
                library[index].isFinished = true
                library[index].completedAt = Date()
                
                if let listenerIndex = listeners.firstIndex(where: { _ in true }) {
                    listeners[listenerIndex].stats.booksCompleted += 1
                    saveListeners()
                }
            }
            
            saveLibrary()
            
            // Sync playback position to Supabase with error logging - FIXED: Use publishedBookId not audiobookId!
            Task {
                do {
                    // Find the published book by bookId to get the correct publishedBookId
                    guard let publishedBook = ListenerDataModelSupabase.shared.cachedPublishedBooks.first(where: { $0.bookId == library[index].audiobook.bookId }) else {
                        return
                    }
                    
                    // Use the published_books.id (NOT the book_id)
                    try await ListenerDataModelSupabase.shared.updatePlaybackPosition(
                        publishedBookId: publishedBook.id,
                        position: shouldMarkCompleted && duration.isFinite ? duration : clampedPosition,
                        chapter: currentChapter,
                        isCompleted: shouldMarkCompleted
                    )
                } catch {
                }
            }
        }
    }
    
    func toggleFavorite(audiobookId: UUID) {
        if let index = library.firstIndex(where: { $0.audiobook.id == audiobookId }) {
            library[index].isFavorite.toggle()
            saveLibrary()
        }
    }
    
    func removeFromLibrary(_ audiobookId: UUID) {
        library.removeAll { $0.audiobook.id == audiobookId || $0.audiobook.bookId == audiobookId }
        saveLibrary()
        
        // Sync to Supabase (map local bookId -> published_books.id when needed)
        Task {
            let publishedBookId: UUID? = {
                // If caller already passed publishedBookId
                if ListenerDataModelSupabase.shared.cachedPublishedBooks.contains(where: { $0.id == audiobookId }) {
                    return audiobookId
                }
                // Common path: caller passed local audiobook.id/bookId
                return ListenerDataModelSupabase.shared.cachedPublishedBooks
                    .first(where: { $0.bookId == audiobookId })?.id
            }()
            
            guard let publishedBookId else {
                return
            }
            
            do {
                try await ListenerDataModelSupabase.shared.removeFromLibrary(publishedBookId: publishedBookId)
            } catch {
            }
        }
    }
    
    /// Remove library items where the book no longer exists in the available catalog
    func cleanupOrphanedLibraryItems() {
        let localCatalogBookIds = Set(getAllAudiobooks().map { $0.bookId })
        let supabaseCatalogBookIds = Set(ListenerDataModelSupabase.shared.cachedPublishedBooks.map { $0.bookId })
        let availableBookIds = localCatalogBookIds.union(supabaseCatalogBookIds)

        // If both catalogs are empty, skip cleanup to prevent accidental data loss.
        guard !availableBookIds.isEmpty else {
            return
        }
        
        // Only remove items that are truly orphaned AND not recently added (give 5 minutes grace period)
        let fiveMinutesAgo = Date().addingTimeInterval(-300)
        let orphanedItems = library.filter { item in
            !availableBookIds.contains(item.audiobook.bookId) && item.addedAt < fiveMinutesAgo
        }
        
        if !orphanedItems.isEmpty {
            for item in orphanedItems {
                library.removeAll { $0.audiobook.id == item.audiobook.id }
            }
            saveLibrary()
        } else {
        }
    }
    
    // MARK: - Bookmark Operations
    
    func getBookmarks(for listenerId: UUID) -> [Bookmark] {
        return bookmarks.sorted { $0.createdAt > $1.createdAt }
    }
    
    func getBookmarksForAudiobook(_ audiobookId: UUID) -> [Bookmark] {
        return bookmarks.filter { $0.audiobookId == audiobookId }
            .sorted { $0.timestamp < $1.timestamp }
    }
    
    func addBookmark(_ bookmark: Bookmark) {
        bookmarks.append(bookmark)
        
        if let listenerIndex = listeners.firstIndex(where: { _ in true }) {
            listeners[listenerIndex].stats.totalBookmarks += 1
            saveListeners()
        }
        
        saveBookmarks()
        
        // Sync to Supabase
        Task {
            try? await ListenerDataModelSupabase.shared.addBookmark(
                publishedBookId: bookmark.audiobookId,
                chapterIndex: 0,
                positionSeconds: bookmark.timestamp,
                note: bookmark.note
            )
        }
    }
    
    func updateBookmark(_ bookmark: Bookmark) {
        if let index = bookmarks.firstIndex(where: { $0.id == bookmark.id }) {
            bookmarks[index] = bookmark
            saveBookmarks()
        }
    }
    
    func deleteBookmark(_ bookmarkId: UUID) {
        bookmarks.removeAll { $0.id == bookmarkId }
        
        if let listenerIndex = listeners.firstIndex(where: { _ in true }) {
            listeners[listenerIndex].stats.totalBookmarks -= 1
            saveListeners()
        }
        
        saveBookmarks()
    }
    
    // MARK: - Download Operations
    
    func getDownloads() -> [Download] {
        let blockedIds = Set(
            library
                .filter { isLegacyDemoBook($0.audiobook) }
                .flatMap { [$0.audiobook.id, $0.audiobook.bookId] }
        ).union(Self.legacyDemoBookIds)

        return downloads
            .filter { !blockedIds.contains($0.audiobookId) }
            .sorted { $0.downloadedAt > $1.downloadedAt }
    }
    
    func getDownload(for audiobookId: UUID) -> Download? {
        return downloads.first { $0.audiobookId == audiobookId }
    }
    
    /// Ensures that for every library item marked as 'isDownloaded', there is a corresponding Download object.
    func syncDownloadsWithLibrary() {
        // 1. Get all downloaded items from library (using global library since downloads are global on device)
        // Note: In a multi-user app, downloads might be device-specific, but let's assume they are tied to library items which are user-specific?
        // 'library' in ListenerDataModel seems to be a single array. 'isDownloaded' is a property of LibraryItem.
        
        let downloadedItems = library.filter { $0.isDownloaded }
        var changesMade = false
        
        for item in downloadedItems {
            // Check if a Download object exists for this audiobook
            if !downloads.contains(where: { $0.audiobookId == item.audiobook.id }) {
                // Create missing download record
                var newDownload = Download(audiobookId: item.audiobook.id)
                newDownload.status = .completed
                newDownload.progress = 1.0
                newDownload.downloadedAt = item.addedAt // Use addedAt as a fallback or current date
                
                downloads.append(newDownload)
                changesMade = true
            }
        }
        
        if changesMade {
            saveDownloads()
        }
    }
    
    func addDownload(_ download: Download) {
        downloads.append(download)
        saveDownloads()
    }
    
    func updateDownload(_ download: Download) {
        if let index = downloads.firstIndex(where: { $0.id == download.id }) {
            downloads[index] = download
            
            if download.status == .completed {
                // Search by bookId since download.audiobookId stores the bookId (not audiobook.id)
                if let libraryIndex = library.firstIndex(where: { $0.audiobook.bookId == download.audiobookId }) {
                    library[libraryIndex].isDownloaded = true
                    saveLibrary()
                } else {
                }
                
                if let listenerIndex = listeners.firstIndex(where: { _ in true }) {
                    listeners[listenerIndex].stats.booksDownloaded += 1
                    saveListeners()
                }
            }
            
            saveDownloads()
        }
    }
    
    func deleteDownload(_ downloadId: UUID) {
        if let download = downloads.first(where: { $0.id == downloadId }) {
            // Search by bookId since download.audiobookId stores the bookId (not audiobook.id)
            if let libraryIndex = library.firstIndex(where: { $0.audiobook.bookId == download.audiobookId }) {
                library[libraryIndex].isDownloaded = false
                saveLibrary()
            }
        }
        
        downloads.removeAll { $0.id == downloadId }
        saveDownloads()
    }
    
    func pauseDownload(_ downloadId: UUID) {
        if let index = downloads.firstIndex(where: { $0.id == downloadId }) {
            downloads[index].status = .paused
            saveDownloads()
        }
    }
    
    func resumeDownload(_ downloadId: UUID) {
        if let index = downloads.firstIndex(where: { $0.id == downloadId }) {
            downloads[index].status = .downloading
            saveDownloads()
        }
    }
    
    // MARK: - Listening Session Operations
    
    func getListeningHistory(for listenerId: UUID, limit: Int? = nil) -> [ListeningSession] {
        let sorted = listeningHistory.sorted { $0.startTime > $1.startTime }
        
        if let limit = limit {
            return Array(sorted.prefix(limit))
        }
        return sorted
    }
    
    func addListeningSession(_ session: ListeningSession) {
        listeningHistory.append(session)
        
        if let listenerIndex = listeners.firstIndex(where: { _ in true }) {
            listeners[listenerIndex].stats.totalListeningTime += session.duration
            listeners[listenerIndex].stats.weeklyProgress += session.duration
            saveListeners()
        }
        
        saveListeningHistory()
    }
    
    func updateListeningSession(_ session: ListeningSession) {
        if let index = listeningHistory.firstIndex(where: { $0.id == session.id }) {
            let oldDuration = listeningHistory[index].duration
            listeningHistory[index] = session
            
            let durationDiff = session.duration - oldDuration
            if let listenerIndex = listeners.firstIndex(where: { _ in true }) {
                listeners[listenerIndex].stats.totalListeningTime += durationDiff
                listeners[listenerIndex].stats.weeklyProgress += durationDiff
                saveListeners()
            }
            
            saveListeningHistory()
        }
    }
    
    // MARK: - Now Playing Operations
    
    func getNowPlaying() -> NowPlaying? {
        return nowPlaying
    }
    
    func setNowPlaying(_ nowPlaying: NowPlaying) {
        self.nowPlaying = nowPlaying
        saveNowPlaying()
    }
    
    func updateNowPlaying(currentPosition: TimeInterval, currentChapter: Int, isPlaying: Bool) {
        if var current = nowPlaying {
            current.currentPosition = currentPosition
            current.currentChapter = currentChapter
            current.isPlaying = isPlaying
            current.lastUpdated = Date()
            self.nowPlaying = current
            saveNowPlaying()
        }
    }
    
    func clearNowPlaying() {
        nowPlaying = nil
        saveNowPlaying()
    }
    
    // MARK: - Review Operations
    
    func getReviews(for audiobookId: UUID) -> [Review] {
        return reviews.filter { $0.audiobookId == audiobookId }
            .sorted { $0.createdAt > $1.createdAt }
    }
    
    func addReview(_ review: Review) {
        reviews.append(review)
        updateAudiobookRating(for: review.audiobookId)
        saveReviews()
    }
    
    func updateReview(_ review: Review) {
        if let index = reviews.firstIndex(where: { $0.id == review.id }) {
            reviews[index] = review
            updateAudiobookRating(for: review.audiobookId)
            saveReviews()
        }
    }
    
    func deleteReview(_ reviewId: UUID) {
        if let review = reviews.first(where: { $0.id == reviewId }) {
            let audiobookId = review.audiobookId
            reviews.removeAll { $0.id == reviewId }
            updateAudiobookRating(for: audiobookId)
            saveReviews()
        }
    }
    
    private func updateAudiobookRating(for audiobookId: UUID) {
        let bookReviews = reviews.filter { $0.audiobookId == audiobookId }
        
        if !bookReviews.isEmpty {
            let avgRating = bookReviews.reduce(0.0) { $0 + $1.rating } / Double(bookReviews.count)
            
            if let index = availableAudiobooks.firstIndex(where: { $0.id == audiobookId }) {
                availableAudiobooks[index].rating = avgRating
                availableAudiobooks[index].reviewCount = bookReviews.count
                saveAvailableAudiobooks()
            }
            
            if let libraryIndex = library.firstIndex(where: { $0.audiobook.id == audiobookId }) {
                library[libraryIndex].audiobook.rating = avgRating
                library[libraryIndex].audiobook.reviewCount = bookReviews.count
                saveLibrary()
            }
        }
    }
    
    // MARK: - Playlist Operations
    
    func getPlaylists(for listenerId: UUID) -> [Playlist] {
        return playlists.filter { $0.listenerId == listenerId }
            .sorted { $0.updatedAt > $1.updatedAt }
    }
    
    func getPlaylist(by id: UUID) -> Playlist? {
        return playlists.first { $0.id == id }
    }
    
    func createPlaylist(_ playlist: Playlist) {
        playlists.append(playlist)
        savePlaylists()
    }
    
    func updatePlaylist(_ playlist: Playlist) {
        if let index = playlists.firstIndex(where: { $0.id == playlist.id }) {
            var updatedPlaylist = playlist
            updatedPlaylist.updatedAt = Date()
            playlists[index] = updatedPlaylist
            savePlaylists()
        }
    }
    
    func deletePlaylist(_ playlistId: UUID) {
        playlists.removeAll { $0.id == playlistId }
        savePlaylists()
    }
    
    func addToPlaylist(playlistId: UUID, audiobookId: UUID) {
        if let index = playlists.firstIndex(where: { $0.id == playlistId }) {
            if !playlists[index].audiobookIds.contains(audiobookId) {
                playlists[index].audiobookIds.append(audiobookId)
                playlists[index].updatedAt = Date()
                savePlaylists()
            }
        }
    }
    
    func removeFromPlaylist(playlistId: UUID, audiobookId: UUID) {
        if let index = playlists.firstIndex(where: { $0.id == playlistId }) {
            playlists[index].audiobookIds.removeAll { $0 == audiobookId }
            playlists[index].updatedAt = Date()
            savePlaylists()
        }
    }
    
    // MARK: - Search Operations
    
    func searchAudiobooks(query: String) -> [SearchResult] {
        guard !query.isEmpty else { return [] }
        
        let lowercasedQuery = query.lowercased()
        var results: [SearchResult] = []
        
        for audiobook in filteredAvailableAudiobooks() {
            var relevance = 0.0
            var matchedFields: [String] = []
            
            if audiobook.title.lowercased().contains(lowercasedQuery) {
                relevance += 3.0
                matchedFields.append("title")
            }
            
            if audiobook.authorName.lowercased().contains(lowercasedQuery) {
                relevance += 2.0
                matchedFields.append("author")
            }
            
            if audiobook.genre.rawValue.lowercased().contains(lowercasedQuery) {
                relevance += 1.5
                matchedFields.append("genre")
            }
            
            if audiobook.description.lowercased().contains(lowercasedQuery) {
                relevance += 1.0
                matchedFields.append("description")
            }
            
            for tag in audiobook.tags {
                if tag.lowercased().contains(lowercasedQuery) {
                    relevance += 0.5
                    matchedFields.append("tags")
                    break
                }
            }
            
            if relevance > 0 {
                results.append(SearchResult(audiobook: audiobook, relevance: relevance, matchedFields: matchedFields))
            }
        }
        
        results.sort { $0.relevance > $1.relevance }
        addSearchTerm(query)
        
        return results
    }
    
    func getSearchHistory() -> [String] {
        return searchHistory
    }
    
    func addSearchTerm(_ term: String) {
        searchHistory.removeAll { $0 == term }
        searchHistory.insert(term, at: 0)
        if searchHistory.count > 10 {
            searchHistory.removeLast()
        }
        saveSearchHistory()
    }
    
    func clearSearchHistory() {
        searchHistory.removeAll()
        saveSearchHistory()
    }
    
    // MARK: - Audiobook Catalog Operations
    
    func getAllAudiobooks() -> [ListenerAudiobook] {
        return filteredAvailableAudiobooks()
    }

    func removeAvailableAudiobook(bookId: UUID) {
        let originalCount = availableAudiobooks.count
        availableAudiobooks.removeAll { $0.id == bookId || $0.bookId == bookId }
        if availableAudiobooks.count != originalCount {
            saveAvailableAudiobooks()
            NotificationCenter.default.post(name: .listenerCatalogChanged, object: nil)
        }
    }
    
    func getAudiobook(by id: UUID) -> ListenerAudiobook? {
        return filteredAvailableAudiobooks().first { $0.id == id || $0.bookId == id }
    }
    
    func getAudiobooksByGenre(_ genre: ListenerGenre) -> [ListenerAudiobook] {
        return filteredAvailableAudiobooks().filter { $0.genre == genre }
    }
    
    func getAudiobooksByAuthor(authorId: UUID) -> [ListenerAudiobook] {
        return filteredAvailableAudiobooks().filter { $0.authorId == authorId }
    }
    
    func getFeaturedAudiobooks() -> [ListenerAudiobook] {
        return filteredAvailableAudiobooks().filter { $0.isFeatured }
    }
    
    // MARK: - Statistics Helpers
    
    var totalBooks: Int { library.filter { !isLegacyDemoBook($0.audiobook) }.count }
    var downloadedCount: Int { library.filter { !isLegacyDemoBook($0.audiobook) && $0.isDownloaded }.count }
    var completedCount: Int { library.filter { !isLegacyDemoBook($0.audiobook) && $0.isCompleted }.count }
    var inProgressCount: Int { library.filter { !isLegacyDemoBook($0.audiobook) && $0.progress > 0 && $0.progress < 1.0 }.count }
    
    func totalListeningTimeAllTime() -> TimeInterval {
        let historySum = listeningHistory.reduce(0) { $0 + $1.duration }
        let librarySum = library.reduce(0) { partial, item in
            let inferred = max(item.currentPosition, item.audiobook.duration * item.progress)
            return partial + (inferred.isFinite ? inferred : 0)
        }
        let total = max(historySum, librarySum)
#if DEBUG
        print("[StatsDebug] totalListeningTime history=\(historySum) library=\(librarySum) total=\(total)")
#endif
        return total
    }

    /// Current streak in days, based on unique days with any listening history ending today.
    func currentListeningStreakDays() -> Int {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let listenedDays = Set(listeningHistory.map { calendar.startOfDay(for: $0.startTime) })

        var streak = 0
        var cursor = today
        while listenedDays.contains(cursor) {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = previous
        }
        return streak
    }

    func getListeningTimeByPeriod(days: Int) -> TimeInterval {
        let calendar = Calendar.current
        let startDate = calendar.date(byAdding: .day, value: -days, to: Date())!
        
        return listeningHistory
            .filter { $0.startTime >= startDate }
            .reduce(0) { $0 + $1.duration }
    }
    
    func getWeeklyProgress(for listenerId: UUID) -> (progress: TimeInterval, goal: TimeInterval) {
        guard let listener = getListenerById(listenerId) else {
            return (0, 7 * 3600)
        }
        
        return (listener.stats.weeklyProgress, listener.stats.weeklyListeningGoal)
    }
    
    // MARK: - Data Persistence (SEPARATE FILES)
    
    private func loadAllData() {
        listeners = loadFromDisk(url: listenersArchiveURL, type: [Listener].self) ?? []
        library = loadFromDisk(url: libraryArchiveURL, type: [LibraryItem].self) ?? []
        bookmarks = loadFromDisk(url: bookmarksArchiveURL, type: [Bookmark].self) ?? []
        downloads = loadFromDisk(url: downloadsArchiveURL, type: [Download].self) ?? []
        listeningHistory = loadFromDisk(url: listeningHistoryArchiveURL, type: [ListeningSession].self) ?? []
        reviews = loadFromDisk(url: reviewsArchiveURL, type: [Review].self) ?? []
        playlists = loadFromDisk(url: playlistsArchiveURL, type: [Playlist].self) ?? []
        nowPlaying = loadFromDisk(url: nowPlayingArchiveURL, type: NowPlaying.self)
        searchHistory = loadFromDisk(url: searchHistoryArchiveURL, type: [String].self) ?? []
        availableAudiobooks = loadFromDisk(url: availableAudiobooksArchiveURL, type: [ListenerAudiobook].self) ?? []
        
        
        //  SYNC FROM SHARED BOOK MODEL - This gets books published by authors
        syncFromSharedBookModel()

        var didChange = false

        if dedupeAvailableAudiobooksByBookId() {
            didChange = true
        }

        if purgeLegacyDemoDataIfNeeded() {
            didChange = true
        }

        if didChange {
            saveAvailableAudiobooks()
            NotificationCenter.default.post(name: .listenerCatalogChanged, object: nil)
        }
    }
    
    private func loadFromDisk<T: Codable>(url: URL, type: T.Type) -> T? {
        guard let codedData = try? Data(contentsOf: url) else { return nil }
        let jsonDecoder = JSONDecoder()
        return try? jsonDecoder.decode(T.self, from: codedData)
    }
    
    /// Sync published books from SharedBookModel to ListenerDataModel
    private func syncFromSharedBookModel() {
        let sharedBooks = SharedBookModel.shared.getAllAudiobooks()
        let normalizedSharedBooks = sharedBooks.map { $0.normalizedForBookId() }
        let sharedBookIds = Set(normalizedSharedBooks.map { $0.bookId })


        var didChange = false

        for sharedBook in normalizedSharedBooks {
            if let index = availableAudiobooks.firstIndex(where: { $0.id == sharedBook.id || $0.bookId == sharedBook.bookId }) {
                availableAudiobooks[index] = sharedBook
                didChange = true
            } else {
                availableAudiobooks.append(sharedBook)
                didChange = true
            }
        }

        if dedupeAvailableAudiobooksByBookId() {
            didChange = true
        }

        if removeStaleSharedAudiobooks(sharedBookIds: sharedBookIds) {
            didChange = true
        }

        if syncLibraryWithAvailableAudiobooks() {
            didChange = true
        }

        if didChange {
            saveAvailableAudiobooks()
            NotificationCenter.default.post(name: .listenerCatalogChanged, object: nil)
        }
    }

    private func isSharedPublishedAudiobook(_ audiobook: ListenerAudiobook) -> Bool {
        guard let audioPath = audiobook.audioFileURL else { return false }
        return audioPath.contains("SharedAudiobooks/")
    }

    private func removeStaleSharedAudiobooks(sharedBookIds: Set<UUID>) -> Bool {
        let removedBookIds = availableAudiobooks
            .filter { isSharedPublishedAudiobook($0) && !sharedBookIds.contains($0.bookId) }
            .map { $0.bookId }

        guard !removedBookIds.isEmpty else { return false }

        availableAudiobooks.removeAll { removedBookIds.contains($0.bookId) }

        for bookId in removedBookIds {
            removeFromLibrary(bookId)
        }

        if let nowPlaying = nowPlaying {
            if removedBookIds.contains(nowPlaying.audiobookId) || getAudiobook(by: nowPlaying.audiobookId) == nil {
                clearNowPlaying()
            }
        }

        return true
    }

    private func normalizedTitleAuthorKey(title: String, author: String) -> String {
        let normalizedTitle = title
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .lowercased()
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedAuthor = author
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .lowercased()
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return "\(normalizedTitle)|\(normalizedAuthor)"
    }

    private func isLegacyDemoBook(_ audiobook: ListenerAudiobook) -> Bool {
        if Self.legacyDemoBookIds.contains(audiobook.bookId) || Self.legacyDemoBookIds.contains(audiobook.id) {
            return true
        }
        let key = normalizedTitleAuthorKey(title: audiobook.title, author: audiobook.authorName)
        return Self.legacyDemoTitleAuthorKeys.contains(key)
    }

    private func filteredAvailableAudiobooks() -> [ListenerAudiobook] {
        return availableAudiobooks.filter { !isLegacyDemoBook($0) }
    }

    private func shouldPrefer(_ candidate: ListenerAudiobook, over existing: ListenerAudiobook) -> Bool {
        let existingPreferred = existing.id == existing.bookId
        let candidatePreferred = candidate.id == candidate.bookId

        if candidatePreferred != existingPreferred {
            return candidatePreferred
        } else if candidate.releaseDate != existing.releaseDate {
            return candidate.releaseDate > existing.releaseDate
        } else {
            return false
        }
    }

    private func dedupeAvailableAudiobooksByBookId() -> Bool {
        var deduped: [ListenerAudiobook] = []
        var changed = false
        var bookIdIndex: [UUID: Int] = [:]
        var metadataIndex: [String: Int] = [:]

        for audiobook in availableAudiobooks {
            let bookKey = audiobook.bookId
            let metadataKey = normalizedTitleAuthorKey(title: audiobook.title, author: audiobook.authorName)

            if let index = bookIdIndex[bookKey] {
                if shouldPrefer(audiobook, over: deduped[index]) {
                    let oldKey = normalizedTitleAuthorKey(title: deduped[index].title, author: deduped[index].authorName)
                    deduped[index] = audiobook
                    metadataIndex[oldKey] = nil
                    metadataIndex[metadataKey] = index
                }
                changed = true
                continue
            }

            if let index = metadataIndex[metadataKey] {
                if shouldPrefer(audiobook, over: deduped[index]) {
                    let oldKey = normalizedTitleAuthorKey(title: deduped[index].title, author: deduped[index].authorName)
                    deduped[index] = audiobook
                    metadataIndex[oldKey] = nil
                    metadataIndex[metadataKey] = index
                    bookIdIndex[audiobook.bookId] = index
                }
                changed = true
                continue
            }

            bookIdIndex[bookKey] = deduped.count
            metadataIndex[metadataKey] = deduped.count
            deduped.append(audiobook)
        }

        if changed {
            availableAudiobooks = deduped
        }

        return changed
    }

    private func purgeLegacyDemoDataIfNeeded() -> Bool {
        let legacyBookIds = Self.legacyDemoBookIds
        let legacyMetaKeys = Self.legacyDemoTitleAuthorKeys
        var changed = false

        var removedAnyBookIds = Set<UUID>()

        let oldAvailableCount = availableAudiobooks.count
        availableAudiobooks.removeAll { book in
            let shouldRemove = legacyBookIds.contains(book.bookId) ||
                legacyBookIds.contains(book.id) ||
                legacyMetaKeys.contains(normalizedTitleAuthorKey(title: book.title, author: book.authorName))
            if shouldRemove {
                removedAnyBookIds.insert(book.bookId)
                removedAnyBookIds.insert(book.id)
            }
            return shouldRemove
        }
        if availableAudiobooks.count != oldAvailableCount {
            saveAvailableAudiobooks()
            changed = true
        }

        let oldLibraryCount = library.count
        library.removeAll { item in
            let shouldRemove = legacyBookIds.contains(item.audiobook.bookId) ||
                legacyBookIds.contains(item.audiobook.id) ||
                legacyMetaKeys.contains(normalizedTitleAuthorKey(title: item.audiobook.title, author: item.audiobook.authorName))
            if shouldRemove {
                removedAnyBookIds.insert(item.audiobook.bookId)
                removedAnyBookIds.insert(item.audiobook.id)
            }
            return shouldRemove
        }
        if library.count != oldLibraryCount {
            saveLibrary()
            changed = true
        }

        let allBlockedIds = legacyBookIds.union(removedAnyBookIds)

        let oldBookmarksCount = bookmarks.count
        bookmarks.removeAll { allBlockedIds.contains($0.audiobookId) }
        if bookmarks.count != oldBookmarksCount {
            saveBookmarks()
            changed = true
        }

        let oldDownloadsCount = downloads.count
        downloads.removeAll { allBlockedIds.contains($0.audiobookId) }
        if downloads.count != oldDownloadsCount {
            saveDownloads()
            changed = true
        }

        let oldHistoryCount = listeningHistory.count
        listeningHistory.removeAll { allBlockedIds.contains($0.audiobookId) }
        if listeningHistory.count != oldHistoryCount {
            saveListeningHistory()
            changed = true
        }

        let oldReviewsCount = reviews.count
        reviews.removeAll { allBlockedIds.contains($0.audiobookId) }
        if reviews.count != oldReviewsCount {
            saveReviews()
            changed = true
        }

        var playlistsChanged = false
        for index in playlists.indices {
            let originalCount = playlists[index].audiobookIds.count
            playlists[index].audiobookIds.removeAll { allBlockedIds.contains($0) }
            if playlists[index].audiobookIds.count != originalCount {
                playlists[index].updatedAt = Date()
                playlistsChanged = true
            }
        }
        if playlistsChanged {
            savePlaylists()
            changed = true
        }

        let oldSearchCount = searchHistory.count
        searchHistory.removeAll {
            let normalized = $0.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
            return Self.legacyDemoSearchTerms.contains(normalized)
        }
        if searchHistory.count != oldSearchCount {
            saveSearchHistory()
            changed = true
        }

        if let currentNowPlaying = nowPlaying, allBlockedIds.contains(currentNowPlaying.audiobookId) {
            clearNowPlaying()
            changed = true
        }

        return changed
    }

    private func syncLibraryWithAvailableAudiobooks() -> Bool {
        var changed = false

        for index in library.indices {
            let bookId = library[index].audiobook.bookId
            if let updated = availableAudiobooks.first(where: { $0.bookId == bookId || $0.id == bookId }) {
                let mergedAudiobook = mergeLibraryAudiobook(existing: library[index].audiobook, updated: updated)
                if library[index].audiobook != mergedAudiobook {
                    library[index].audiobook = mergedAudiobook
                    changed = true
                }
            }
        }

        if changed {
            saveLibrary()
        }

        return changed
    }

    private func mergeLibraryAudiobook(existing: ListenerAudiobook, updated: ListenerAudiobook) -> ListenerAudiobook {
        var merged = updated.normalizedForBookId()

        if merged.authorName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            merged.authorName = existing.authorName
        }
        if merged.coverImageURL?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty != false {
            merged.coverImageURL = existing.coverImageURL
        }
        if merged.coverImageURL?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty != false {
            let bookId = merged.bookId.uuidString
            let storagePathCandidates = [
                "covers/\(bookId).jpg",
                "\(bookId).jpg",
                "covers/Book_Cover_\(bookId).jpg",
                "Book_Cover_\(bookId).jpg"
            ]
            for storagePath in storagePathCandidates {
                if let fallbackCover = try? SupabaseManager.shared.getPublicURL(bucket: "covers", path: storagePath) {
                    merged.coverImageURL = fallbackCover
                    break
                }
            }
        }
        if merged.audioFileURL == nil {
            merged.audioFileURL = existing.audioFileURL
        }
        if merged.description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            merged.description = existing.description
        }
        if merged.chapters.isEmpty {
            merged.chapters = existing.chapters
        }
        if merged.duration == 0 {
            merged.duration = existing.duration
        }
        if merged.tags.isEmpty {
            merged.tags = existing.tags
        }

        return merged
    }
    
    // Individual save methods for each data type
    private func saveListeners() {
        saveToDisk(data: listeners, url: listenersArchiveURL)
    }
    
    private func saveLibrary() {
        saveToDisk(data: library, url: libraryArchiveURL)
    }
    
    private func saveBookmarks() {
        saveToDisk(data: bookmarks, url: bookmarksArchiveURL)
    }
    
    private func saveDownloads() {
        saveToDisk(data: downloads, url: downloadsArchiveURL)
    }
    
    private func saveListeningHistory() {
        saveToDisk(data: listeningHistory, url: listeningHistoryArchiveURL)
    }
    
    private func saveReviews() {
        saveToDisk(data: reviews, url: reviewsArchiveURL)
    }
    
    private func savePlaylists() {
        saveToDisk(data: playlists, url: playlistsArchiveURL)
    }
    
    private func saveNowPlaying() {
        if let nowPlaying = nowPlaying {
            saveToDisk(data: nowPlaying, url: nowPlayingArchiveURL)
        } else {
            try? FileManager.default.removeItem(at: nowPlayingArchiveURL)
        }
    }
    
    private func saveSearchHistory() {
        saveToDisk(data: searchHistory, url: searchHistoryArchiveURL)
    }
    
    private func saveAvailableAudiobooks() {
        saveToDisk(data: availableAudiobooks, url: availableAudiobooksArchiveURL)
    }
    
    private func saveToDisk<T: Codable>(data: T, url: URL) {
        let jsonEncoder = JSONEncoder()
        jsonEncoder.outputFormatting = .prettyPrinted
        if let codedData = try? jsonEncoder.encode(data) {
            try? codedData.write(to: url, options: [.atomic])
        }
    }
    
    // MARK: - Legacy Demo Seeding (Disabled)

    private func seedSampleCatalogIfNeeded() -> Bool {
        return false
    }

    private func loadSampleData() {
        // Intentionally disabled: production app should not inject demo listener data.
    }
}
