//
//  AuthorDataModel.swift
//  New_final_draft
//
//  Created by Ramanjot Singh on 11/11/25.
//

import Foundation

// MARK: - Author Data Models

struct Author: Equatable, Codable {
    let id: UUID
    var userId: UUID
    var penName: String
    var bio: String?
    var genres: [AuthorGenre]
    var rating: Double
    var verificationStatus: AuthorVerificationStatus
    var voiceCloneStatus: AuthorVoiceCloneStatus
    var memberSince: Date
    var profileImageURL: String?
    var followerCount: Int
    var followingCount: Int
    var books: [Book] = []
    var drafts: [Draft] = []
    var recentActivities: [AuthorRecentActivity] = []
    var analytics: AuthorAnalytics?
    var analyticsTimeSeries: AnalyticsTimeSeries = AnalyticsTimeSeries()
    var voiceSamplePath: String? // Path to 15-second voice sample for voice cloning
    
    init(id: UUID = UUID(), userId: UUID, penName: String, bio: String? = nil, genres: [AuthorGenre] = []) {
        self.id = id
        self.userId = userId
        self.penName = penName
        self.bio = bio
        self.genres = genres
        self.rating = 0.0
        self.verificationStatus = .notStarted
        self.voiceCloneStatus = .notRecorded
        self.memberSince = Date()
        self.followerCount = 0
        self.followingCount = 0
        self.voiceSamplePath = nil
        self.analyticsTimeSeries = AnalyticsTimeSeries()
    }
    
    static func ==(lhs: Author, rhs: Author) -> Bool {
        return lhs.id == rhs.id
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case userId = "user_id"
        case penName = "pen_name"
        case bio
        case genres
        case rating
        case verificationStatus = "verification_status"
        case voiceCloneStatus = "voice_clone_status"
        case memberSince = "member_since"
        case profileImageURL = "profile_image_url"
        case followerCount = "follower_count"
        case followingCount = "following_count"
        case books
        case drafts
        case recentActivities = "recent_activities"
        case analytics
        case analyticsTimeSeries = "analytics_time_series"
        case voiceSamplePath = "voice_sample_path"
    }

    private enum LegacyCodingKeys: String, CodingKey {
        case id
        case userId
        case penName
        case bio
        case genres
        case rating
        case verificationStatus
        case voiceCloneStatus
        case memberSince
        case profileImageURL
        case followerCount
        case followingCount
        case books
        case drafts
        case recentActivities
        case analytics
        case analyticsTimeSeries
        case voiceSamplePath
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let legacyContainer = try decoder.container(keyedBy: LegacyCodingKeys.self)

        id = try container.decodeIfPresent(UUID.self, forKey: .id)
            ?? legacyContainer.decode(UUID.self, forKey: .id)

        userId = try container.decodeIfPresent(UUID.self, forKey: .userId)
            ?? legacyContainer.decode(UUID.self, forKey: .userId)

        penName = try container.decodeIfPresent(String.self, forKey: .penName)
            ?? legacyContainer.decode(String.self, forKey: .penName)

        bio = try container.decodeIfPresent(String.self, forKey: .bio)
            ?? legacyContainer.decodeIfPresent(String.self, forKey: .bio)

        if let decodedGenres = try? container.decodeIfPresent([AuthorGenre].self, forKey: .genres) {
            genres = decodedGenres
        } else if let legacyGenres = try? legacyContainer.decodeIfPresent([AuthorGenre].self, forKey: .genres) {
            genres = legacyGenres
        } else if let genresJSONString = try container.decodeIfPresent(String.self, forKey: .genres)
            ?? legacyContainer.decodeIfPresent(String.self, forKey: .genres) {
            genres = Author.decodeGenres(from: genresJSONString)
        } else {
            genres = []
        }

        rating = try container.decodeIfPresent(Double.self, forKey: .rating)
            ?? legacyContainer.decodeIfPresent(Double.self, forKey: .rating)
            ?? 0.0

        verificationStatus = try container.decodeIfPresent(AuthorVerificationStatus.self, forKey: .verificationStatus)
            ?? legacyContainer.decodeIfPresent(AuthorVerificationStatus.self, forKey: .verificationStatus)
            ?? .notStarted

        voiceCloneStatus = try container.decodeIfPresent(AuthorVoiceCloneStatus.self, forKey: .voiceCloneStatus)
            ?? legacyContainer.decodeIfPresent(AuthorVoiceCloneStatus.self, forKey: .voiceCloneStatus)
            ?? .notRecorded

        memberSince = try container.decodeIfPresent(Date.self, forKey: .memberSince)
            ?? legacyContainer.decodeIfPresent(Date.self, forKey: .memberSince)
            ?? Date()

        profileImageURL = try container.decodeIfPresent(String.self, forKey: .profileImageURL)
            ?? legacyContainer.decodeIfPresent(String.self, forKey: .profileImageURL)

        followerCount = try container.decodeIfPresent(Int.self, forKey: .followerCount)
            ?? legacyContainer.decodeIfPresent(Int.self, forKey: .followerCount)
            ?? 0

        followingCount = try container.decodeIfPresent(Int.self, forKey: .followingCount)
            ?? legacyContainer.decodeIfPresent(Int.self, forKey: .followingCount)
            ?? 0

        books = try container.decodeIfPresent([Book].self, forKey: .books)
            ?? legacyContainer.decodeIfPresent([Book].self, forKey: .books)
            ?? []

        drafts = try container.decodeIfPresent([Draft].self, forKey: .drafts)
            ?? legacyContainer.decodeIfPresent([Draft].self, forKey: .drafts)
            ?? []

        recentActivities = try container.decodeIfPresent([AuthorRecentActivity].self, forKey: .recentActivities)
            ?? legacyContainer.decodeIfPresent([AuthorRecentActivity].self, forKey: .recentActivities)
            ?? []

        analytics = try container.decodeIfPresent(AuthorAnalytics.self, forKey: .analytics)
            ?? legacyContainer.decodeIfPresent(AuthorAnalytics.self, forKey: .analytics)

        analyticsTimeSeries = try container.decodeIfPresent(AnalyticsTimeSeries.self, forKey: .analyticsTimeSeries)
            ?? legacyContainer.decodeIfPresent(AnalyticsTimeSeries.self, forKey: .analyticsTimeSeries)
            ?? AnalyticsTimeSeries()

        voiceSamplePath = try container.decodeIfPresent(String.self, forKey: .voiceSamplePath)
            ?? legacyContainer.decodeIfPresent(String.self, forKey: .voiceSamplePath)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: LegacyCodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(userId, forKey: .userId)
        try container.encode(penName, forKey: .penName)
        try container.encodeIfPresent(bio, forKey: .bio)
        try container.encode(genres, forKey: .genres)
        try container.encode(rating, forKey: .rating)
        try container.encode(verificationStatus, forKey: .verificationStatus)
        try container.encode(voiceCloneStatus, forKey: .voiceCloneStatus)
        try container.encode(memberSince, forKey: .memberSince)
        try container.encodeIfPresent(profileImageURL, forKey: .profileImageURL)
        try container.encode(followerCount, forKey: .followerCount)
        try container.encode(followingCount, forKey: .followingCount)
        try container.encode(books, forKey: .books)
        try container.encode(drafts, forKey: .drafts)
        try container.encode(recentActivities, forKey: .recentActivities)
        try container.encodeIfPresent(analytics, forKey: .analytics)
        try container.encode(analyticsTimeSeries, forKey: .analyticsTimeSeries)
        try container.encodeIfPresent(voiceSamplePath, forKey: .voiceSamplePath)
    }

    private static func decodeGenres(from jsonString: String) -> [AuthorGenre] {
        guard let jsonData = jsonString.data(using: .utf8) else { return [] }

        if let decodedGenres = try? JSONDecoder().decode([AuthorGenre].self, from: jsonData) {
            return decodedGenres
        }

        if let decodedRawGenres = try? JSONDecoder().decode([String].self, from: jsonData) {
            return decodedRawGenres.compactMap(AuthorGenre.init(rawValue:))
        }

        return []
    }
}

extension Author {
    var listenerDisplayName: String {
        let trimmedPenName = penName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedPenName.isEmpty {
            return trimmedPenName
        }

        if let fullName = UserDataModel.shared.getUser(by: userId)?.fullName.trimmingCharacters(in: .whitespacesAndNewlines),
           !fullName.isEmpty {
            return fullName
        }

        return "Unknown Author"
    }
}

struct Book: Equatable, Codable {
    let id: UUID
    let authorId: UUID
    var title: String
    var description: String
    var genre: AuthorGenre
    var chapters: [AuthorChapter]
    var status: AuthorBookStatus
    var coverImageURL: String?
    var wordCount: Int
    var createdAt: Date
    var updatedAt: Date
    var progress: Double
    var publishedDate: Date?
    var totalPlays: Int
    var totalListeners: Int
    var averageRating: Double
    var audiobook: AuthorAudiobook?
    
    // File storage paths (relative to Documents directory)
    var coverImagePath: String?
    var manuscriptPath: String?
    var voiceSamplePath: String?
    var identityDocumentPaths: [String]
    var ownershipDocumentPaths: [String]
    
    // Backend integration fields
    var audiobookPath: String?  // Path to generated audiobook file
    var processingJobId: String?  // Backend job ID for tracking generation status
    var awaitingVerification: Bool
    var verificationId: UUID?
    var rejectionReason: String?  // Admin's rejection notes/reason
    
    var isRejected: Bool {
        return status == .rejected
    }
    
    init(id: UUID = UUID(), authorId: UUID, title: String, description: String, genre: AuthorGenre, status: AuthorBookStatus = .draft) {
        self.id = id
        self.authorId = authorId
        self.title = title
        self.description = description
        self.genre = genre
        self.chapters = []
        self.status = status
        self.wordCount = 0
        self.createdAt = Date()
        self.updatedAt = Date()
        self.progress = 0.0
        self.totalPlays = 0
        self.totalListeners = 0
        self.averageRating = 0.0
        self.coverImagePath = nil
        self.manuscriptPath = nil
        self.voiceSamplePath = nil
        self.identityDocumentPaths = []
        self.ownershipDocumentPaths = []
        self.awaitingVerification = false
        self.verificationId = nil
        self.rejectionReason = nil
    }
    
    static func ==(lhs: Book, rhs: Book) -> Bool {
        return lhs.id == rhs.id
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case authorId = "author_id"
        case title
        case description
        case genre
        case chapters
        case status
        case coverImageURL = "cover_image_url"
        case wordCount = "word_count"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case progress
        case publishedDate = "published_date"
        case totalPlays = "total_plays"
        case totalListeners = "total_listeners"
        case averageRating = "average_rating"
        case audiobook
        case coverImagePath = "cover_image_path"
        case manuscriptPath = "manuscript_path"
        case voiceSamplePath = "voice_sample_path"
        case identityDocumentPaths = "identity_document_paths"
        case ownershipDocumentPaths = "ownership_document_paths"
        case audiobookPath = "audiobook_path"
        case processingJobId = "processing_job_id"
        case awaitingVerification = "awaiting_verification"
        case verificationId = "verification_id"
        case rejectionReason = "rejection_reason"
    }

    private enum LegacyCodingKeys: String, CodingKey {
        case id
        case authorId
        case title
        case description
        case genre
        case chapters
        case status
        case coverImageURL
        case wordCount
        case createdAt
        case updatedAt
        case progress
        case publishedDate
        case totalPlays
        case totalListeners
        case averageRating
        case audiobook
        case coverImagePath
        case manuscriptPath
        case voiceSamplePath
        case identityDocumentPaths
        case ownershipDocumentPaths
        case audiobookPath
        case processingJobId
        case awaitingVerification
        case verificationId
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let legacyContainer = try decoder.container(keyedBy: LegacyCodingKeys.self)

        id = try container.decodeIfPresent(UUID.self, forKey: .id)
            ?? legacyContainer.decode(UUID.self, forKey: .id)

        authorId = try container.decodeIfPresent(UUID.self, forKey: .authorId)
            ?? legacyContainer.decode(UUID.self, forKey: .authorId)

        title = try container.decodeIfPresent(String.self, forKey: .title)
            ?? legacyContainer.decode(String.self, forKey: .title)

        description = try container.decodeIfPresent(String.self, forKey: .description)
            ?? legacyContainer.decode(String.self, forKey: .description)

        genre = try container.decodeIfPresent(AuthorGenre.self, forKey: .genre)
            ?? legacyContainer.decode(AuthorGenre.self, forKey: .genre)

        if let decodedChapters = try? container.decodeIfPresent([AuthorChapter].self, forKey: .chapters) {
            chapters = decodedChapters
        } else if let legacyChapters = try? legacyContainer.decodeIfPresent([AuthorChapter].self, forKey: .chapters) {
            chapters = legacyChapters
        } else if let chaptersJSONString = try container.decodeIfPresent(String.self, forKey: .chapters)
            ?? legacyContainer.decodeIfPresent(String.self, forKey: .chapters) {
            chapters = Book.decodeChapters(from: chaptersJSONString)
        } else {
            chapters = []
        }

        status = try container.decodeIfPresent(AuthorBookStatus.self, forKey: .status)
            ?? legacyContainer.decodeIfPresent(AuthorBookStatus.self, forKey: .status)
            ?? .draft

        coverImageURL = try container.decodeIfPresent(String.self, forKey: .coverImageURL)
            ?? legacyContainer.decodeIfPresent(String.self, forKey: .coverImageURL)

        wordCount = try container.decodeIfPresent(Int.self, forKey: .wordCount)
            ?? legacyContainer.decodeIfPresent(Int.self, forKey: .wordCount)
            ?? 0

        createdAt = Book.decodeDate(from: container, legacyContainer: legacyContainer, remoteKey: .createdAt, legacyKey: .createdAt) ?? Date()
        updatedAt = Book.decodeDate(from: container, legacyContainer: legacyContainer, remoteKey: .updatedAt, legacyKey: .updatedAt) ?? Date()

        progress = try container.decodeIfPresent(Double.self, forKey: .progress)
            ?? legacyContainer.decodeIfPresent(Double.self, forKey: .progress)
            ?? 0.0

        publishedDate = Book.decodeDate(from: container, legacyContainer: legacyContainer, remoteKey: .publishedDate, legacyKey: .publishedDate)

        totalPlays = try container.decodeIfPresent(Int.self, forKey: .totalPlays)
            ?? legacyContainer.decodeIfPresent(Int.self, forKey: .totalPlays)
            ?? 0

        totalListeners = try container.decodeIfPresent(Int.self, forKey: .totalListeners)
            ?? legacyContainer.decodeIfPresent(Int.self, forKey: .totalListeners)
            ?? 0

        averageRating = try container.decodeIfPresent(Double.self, forKey: .averageRating)
            ?? legacyContainer.decodeIfPresent(Double.self, forKey: .averageRating)
            ?? 0.0

        audiobook = try container.decodeIfPresent(AuthorAudiobook.self, forKey: .audiobook)
            ?? legacyContainer.decodeIfPresent(AuthorAudiobook.self, forKey: .audiobook)

        coverImagePath = try container.decodeIfPresent(String.self, forKey: .coverImagePath)
            ?? legacyContainer.decodeIfPresent(String.self, forKey: .coverImagePath)

        manuscriptPath = try container.decodeIfPresent(String.self, forKey: .manuscriptPath)
            ?? legacyContainer.decodeIfPresent(String.self, forKey: .manuscriptPath)

        voiceSamplePath = try container.decodeIfPresent(String.self, forKey: .voiceSamplePath)
            ?? legacyContainer.decodeIfPresent(String.self, forKey: .voiceSamplePath)

        identityDocumentPaths = try container.decodeIfPresent([String].self, forKey: .identityDocumentPaths)
            ?? legacyContainer.decodeIfPresent([String].self, forKey: .identityDocumentPaths)
            ?? []

        ownershipDocumentPaths = try container.decodeIfPresent([String].self, forKey: .ownershipDocumentPaths)
            ?? legacyContainer.decodeIfPresent([String].self, forKey: .ownershipDocumentPaths)
            ?? []

        audiobookPath = try container.decodeIfPresent(String.self, forKey: .audiobookPath)
            ?? legacyContainer.decodeIfPresent(String.self, forKey: .audiobookPath)

        processingJobId = try container.decodeIfPresent(String.self, forKey: .processingJobId)
            ?? legacyContainer.decodeIfPresent(String.self, forKey: .processingJobId)

        awaitingVerification = try container.decodeIfPresent(Bool.self, forKey: .awaitingVerification)
            ?? legacyContainer.decodeIfPresent(Bool.self, forKey: .awaitingVerification)
            ?? false

        verificationId = try container.decodeIfPresent(UUID.self, forKey: .verificationId)
            ?? legacyContainer.decodeIfPresent(UUID.self, forKey: .verificationId)
            ?? Book.decodeUUID(from: container, legacyContainer: legacyContainer, remoteKey: .verificationId, legacyKey: .verificationId)

        if awaitingVerification && status == .draft {
            status = .pendingApproval
        } else if status == .pendingApproval {
            awaitingVerification = true
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: LegacyCodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(authorId, forKey: .authorId)
        try container.encode(title, forKey: .title)
        try container.encode(description, forKey: .description)
        try container.encode(genre, forKey: .genre)
        try container.encode(chapters, forKey: .chapters)
        try container.encode(status, forKey: .status)
        try container.encodeIfPresent(coverImageURL, forKey: .coverImageURL)
        try container.encode(wordCount, forKey: .wordCount)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(updatedAt, forKey: .updatedAt)
        try container.encode(progress, forKey: .progress)
        try container.encodeIfPresent(publishedDate, forKey: .publishedDate)
        try container.encode(totalPlays, forKey: .totalPlays)
        try container.encode(totalListeners, forKey: .totalListeners)
        try container.encode(averageRating, forKey: .averageRating)
        try container.encodeIfPresent(audiobook, forKey: .audiobook)
        try container.encodeIfPresent(coverImagePath, forKey: .coverImagePath)
        try container.encodeIfPresent(manuscriptPath, forKey: .manuscriptPath)
        try container.encodeIfPresent(voiceSamplePath, forKey: .voiceSamplePath)
        try container.encode(identityDocumentPaths, forKey: .identityDocumentPaths)
        try container.encode(ownershipDocumentPaths, forKey: .ownershipDocumentPaths)
        try container.encodeIfPresent(audiobookPath, forKey: .audiobookPath)
        try container.encodeIfPresent(processingJobId, forKey: .processingJobId)
        try container.encode(awaitingVerification, forKey: .awaitingVerification)
        try container.encodeIfPresent(verificationId, forKey: .verificationId)
    }

    private static func decodeDate(
        from container: KeyedDecodingContainer<CodingKeys>,
        legacyContainer: KeyedDecodingContainer<LegacyCodingKeys>,
        remoteKey: CodingKeys,
        legacyKey: LegacyCodingKeys
    ) -> Date? {
        if let date = try? container.decodeIfPresent(Date.self, forKey: remoteKey) {
            return date
        }
        if let date = try? legacyContainer.decodeIfPresent(Date.self, forKey: legacyKey) {
            return date
        }
        if let isoString = try? container.decodeIfPresent(String.self, forKey: remoteKey),
           let date = ISO8601DateFormatter().date(from: isoString) {
            return date
        }
        if let isoString = try? legacyContainer.decodeIfPresent(String.self, forKey: legacyKey),
           let date = ISO8601DateFormatter().date(from: isoString) {
            return date
        }
        return nil
    }

    private static func decodeChapters(from jsonString: String) -> [AuthorChapter] {
        guard let jsonData = jsonString.data(using: .utf8) else { return [] }
        return (try? JSONDecoder().decode([AuthorChapter].self, from: jsonData)) ?? []
    }

    private static func decodeUUID(
        from container: KeyedDecodingContainer<CodingKeys>,
        legacyContainer: KeyedDecodingContainer<LegacyCodingKeys>,
        remoteKey: CodingKeys,
        legacyKey: LegacyCodingKeys
    ) -> UUID? {
        if let value = try? container.decodeIfPresent(String.self, forKey: remoteKey),
           let uuid = UUID(uuidString: value) {
            return uuid
        }
        if let value = try? legacyContainer.decodeIfPresent(String.self, forKey: legacyKey),
           let uuid = UUID(uuidString: value) {
            return uuid
        }
        return nil
    }
}

struct AuthorChapter: Equatable, Codable {
    let id: UUID
    var bookId: UUID
    var title: String
    var duration: TimeInterval
    var order: Int
    var status: AuthorChapterStatus
    var wordCount: Int
    var audioFileURL: String?
    var createdAt: Date
    var updatedAt: Date
    
    init(bookId: UUID, title: String, order: Int, status: AuthorChapterStatus = .planning) {
        self.id = UUID()
        self.bookId = bookId
        self.title = title
        self.duration = 0
        self.order = order
        self.status = status
        self.wordCount = 0
        self.createdAt = Date()
        self.updatedAt = Date()
    }
    
    static func ==(lhs: AuthorChapter, rhs: AuthorChapter) -> Bool {
        return lhs.id == rhs.id
    }
}

struct AuthorAudiobook: Equatable, Codable {
    let id: UUID
    let bookId: UUID
    var generationStatus: AuthorGenerationStatus
    var generationProgress: Double // 0.0 to 1.0
    var totalDuration: TimeInterval
    var fileSize: Int64
    var publishedAt: Date?
    var stats: AuthorAudiobookStats
    var audioFileURL: String?
    var createdAt: Date
    var updatedAt: Date
    
    init(bookId: UUID) {
        self.id = UUID()
        self.bookId = bookId
        self.generationStatus = .queued
        self.generationProgress = 0.0
        self.totalDuration = 0
        self.fileSize = 0
        self.stats = AuthorAudiobookStats()
        self.createdAt = Date()
        self.updatedAt = Date()
    }
    
    static func ==(lhs: AuthorAudiobook, rhs: AuthorAudiobook) -> Bool {
        return lhs.id == rhs.id
    }
}

struct AuthorAudiobookStats: Equatable, Codable {
    var totalPlays: Int
    var totalListeners: Int
    var completionRate: Double
    var averageRating: Double
    var reviewsCount: Int
    var sharesCount: Int
    
    init(totalPlays: Int = 0, totalListeners: Int = 0, completionRate: Double = 0.0,
         averageRating: Double = 0.0, reviewsCount: Int = 0, sharesCount: Int = 0) {
        self.totalPlays = totalPlays
        self.totalListeners = totalListeners
        self.completionRate = completionRate
        self.averageRating = averageRating
        self.reviewsCount = reviewsCount
        self.sharesCount = sharesCount
    }
}

struct Draft: Equatable, Codable {
    let id: UUID
    var book: Book
    var lastModified: Date
    var progress: Double
    var autoSaveEnabled: Bool
    
    init(book: Book) {
        self.id = UUID()
        self.book = book
        self.lastModified = Date()
        self.progress = 0.0
        self.autoSaveEnabled = true
    }
    
    static func ==(lhs: Draft, rhs: Draft) -> Bool {
        return lhs.id == rhs.id
    }
}

struct AuthorRecentActivity: Equatable, Codable {
    let id: UUID
    var type: AuthorActivityType
    var title: String
    var description: String
    var timestamp: Date
    var bookId: UUID?
    var relatedItemId: UUID?
    
    init(type: AuthorActivityType, title: String, description: String, bookId: UUID? = nil, relatedItemId: UUID? = nil) {
        self.id = UUID()
        self.type = type
        self.title = title
        self.description = description
        self.timestamp = Date()
        self.bookId = bookId
        self.relatedItemId = relatedItemId
    }
    
    static func ==(lhs: AuthorRecentActivity, rhs: AuthorRecentActivity) -> Bool {
        return lhs.id == rhs.id
    }
}

struct AuthorAnalytics: Equatable, Codable {
    var totalFollowers: Int
    var totalListeners: Int
    var averageRating: Double
    var totalPlays: Int
    var totalStreams: Int
    var engagementRate: Double
    var topCountries: [CountryDistribution]
    var audienceDemographics: AudienceDemographics
    var monthlyGrowth: MonthlyGrowth
    var peakListeningHours: [Int]
    
    init() {
        self.totalFollowers = 0
        self.totalListeners = 0
        self.averageRating = 0.0
        self.totalPlays = 0
        self.totalStreams = 0
        self.engagementRate = 0.0
        self.topCountries = []
        self.audienceDemographics = AudienceDemographics()
        self.monthlyGrowth = MonthlyGrowth()
        self.peakListeningHours = []
    }
}

struct MonthlyGrowth: Equatable, Codable {
    var followersGrowth: Double
    var listenersGrowth: Double
    var playsGrowth: Double
    
    init(followersGrowth: Double = 0.0, listenersGrowth: Double = 0.0, playsGrowth: Double = 0.0) {
        self.followersGrowth = followersGrowth
        self.listenersGrowth = listenersGrowth
        self.playsGrowth = playsGrowth
    }
}

// MARK: - Time-Series Analytics

struct AnalyticsSnapshot: Equatable, Codable {
    let date: Date
    var plays: Int
    var uniqueListeners: Int
    var listeningMinutes: Int
    var newFollowers: Int
    var countries: [String: Int]
    var bookCompletions: Int
    var averageRating: Double
    
    init(date: Date = Date()) {
        self.date = date
        self.plays = 0
        self.uniqueListeners = 0
        self.listeningMinutes = 0
        self.newFollowers = 0
        self.countries = [:]
        self.bookCompletions = 0
        self.averageRating = 0.0
    }
}

struct AnalyticsTimeSeries: Equatable, Codable {
    var dailySnapshots: [String: AnalyticsSnapshot]
    
    
    init() {
        self.dailySnapshots = [:]
    }
    
    func getSnapshots(forDays days: Int) -> [AnalyticsSnapshot] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        
        var snapshots: [AnalyticsSnapshot] = []
        
        for dayOffset in 0..<days {
            if let date = calendar.date(byAdding: .day, value: -dayOffset, to: today) {
                let dateKey = dateFormatter.string(from: date)
                if let snapshot = dailySnapshots[dateKey] {
                    snapshots.append(snapshot)
                } else {
                    snapshots.append(AnalyticsSnapshot(date: date))
                }
            }
        }
        
        return snapshots.reversed()  // Oldest to newest
    }
}

// MARK: - Author Supporting Enums

enum AuthorBookStatus: String, Codable, CaseIterable {
    case draft = "Draft"
    case pendingApproval = "Pending Approval"
    case inReview = "In Review"
    case ready = "Ready"
    case published = "Published"
    case processing = "Processing"
    case rejected = "Rejected"

    var databaseValue: String {
        switch self {
        case .draft:
            return "draft"
        case .pendingApproval:
            return "draft"
        case .inReview:
            return "draft"
        case .ready:
            return "ready"
        case .published:
            return "published"
        case .processing:
            return "processing"
        case .rejected:
            return "rejected"
        }
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let rawValue = try container.decode(String.self)

        switch rawValue.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "draft":
            self = .draft
        case "pending approval", "pending_approval", "pendingapproval", "admin_approval_pending", "awaiting_verification":
            self = .pendingApproval
        case "in review", "in_review", "inreview":
            self = .inReview
        case "ready":
            self = .ready
        case "published":
            self = .published
        case "processing":
            self = .processing
        case "rejected":
            self = .rejected
        default:
            self = AuthorBookStatus(rawValue: rawValue) ?? .draft
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

enum AuthorChapterStatus: String, Codable, CaseIterable {
    case planning = "Planning phase"
    case draft = "Draft review"
    case recording = "Recording in progress"
    case completed = "Completed"
}

enum AuthorGenerationStatus: String, Codable {
    case queued
    case processing
    case readyForPublish
    case published
    case generationFailed
}

enum AuthorVerificationStatus: String, Codable {
    case notStarted
    case documentsSubmitted   // Initial state after documents upload
    case aiAnalysisPending    // AI processing in progress
    case aiAnalysisCompleted  // AI analysis done
    case adminReviewPending   // Waiting for admin approval
    case adminReviewCompleted // Admin decision made
    case verified             // Fully approved
    case rejected             // Verification failed

    // Backward compatibility for data saved before the expanded state machine
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let rawValue = try container.decode(String.self)

        switch rawValue.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "pending":
            // Legacy value (pre–AI verification flow) maps to first real step
            self = .documentsSubmitted
        case "notstarted", "not_started", "not-started":
            self = .notStarted
        case "documentssubmitted", "documents_submitted", "documents-submitted":
            self = .documentsSubmitted
        case "aianalysispending", "ai_analysis_pending", "ai-analysis-pending":
            self = .aiAnalysisPending
        case "aianalysiscompleted", "ai_analysis_completed", "ai-analysis-completed":
            self = .aiAnalysisCompleted
        case "adminreviewpending", "admin_review_pending", "admin-review-pending":
            self = .adminReviewPending
        case "adminreviewcompleted", "admin_review_completed", "admin-review-completed":
            self = .adminReviewCompleted
        case "verified", "approve", "approved", "accept", "accepted", "author_approved":
            self = .verified
        case "rejected", "reject", "declined", "denied", "author_rejected":
            self = .rejected
        default:
            self = AuthorVerificationStatus(rawValue: rawValue) ?? .notStarted
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(self.rawValue)
    }
    
    var displayName: String {
        switch self {
        case .notStarted:
            return "Not Started"
        case .documentsSubmitted:
            return "Documents Submitted"
        case .aiAnalysisPending:
            return "AI Analysis Pending"
        case .aiAnalysisCompleted:
            return "AI Analysis Completed"
        case .adminReviewPending:
            return "Admin Review Pending"
        case .adminReviewCompleted:
            return "Admin Review Completed"
        case .verified:
            return "Verified"
        case .rejected:
            return "Rejected"
        }
    }
    
    var isPending: Bool {
        return [.documentsSubmitted, .aiAnalysisPending, .aiAnalysisCompleted, .adminReviewPending].contains(self)
    }
    
    var isFinal: Bool {
        return [.verified, .rejected].contains(self)
    }

    var databaseValue: String {
        switch self {
        case .notStarted:
            return "not_started"
        case .documentsSubmitted:
            return "documents_submitted"
        case .aiAnalysisPending:
            return "ai_analysis_pending"
        case .aiAnalysisCompleted:
            return "ai_analysis_completed"
        case .adminReviewPending:
            return "admin_review_pending"
        case .adminReviewCompleted:
            return "admin_review_completed"
        case .verified:
            return "verified"
        case .rejected:
            return "rejected"
        }
    }
}

enum AuthorVoiceCloneStatus: String, Codable {
    case notRecorded
    case recording
    case processing
    case ready
    case failed

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let rawValue = try container.decode(String.self)

        switch rawValue.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "notrecorded", "not_recorded", "not-started", "not_started", "none", "idle":
            self = .notRecorded
        case "recording", "in_progress", "in-progress":
            self = .recording
        case "processing", "queued", "pending":
            self = .processing
        case "ready", "completed", "available":
            self = .ready
        case "failed", "error":
            self = .failed
        default:
            self = AuthorVoiceCloneStatus(rawValue: rawValue) ?? .notRecorded
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    var databaseValue: String {
        switch self {
        case .notRecorded:
            return "not_recorded"
        case .recording:
            return "recording"
        case .processing:
            return "processing"
        case .ready:
            return "ready"
        case .failed:
            return "failed"
        }
    }
}

enum AuthorActivityType: String, Codable {
    case bookPublished = "Book Published"
    case reviewReceived = "Review Received"
    case followerGained = "Follower Gained"
    case recordingCompleted = "Recording Completed"
    case milestoneReached = "Milestone Reached"
    case chapterCompleted = "Chapter Completed"
    case draftSaved = "Draft Saved"
    case authorApproved = "Author Approved"
    case audiobookGenerated = "Audiobook Generated"
    case bookUploaded = "Book Uploaded"
    case authorRejected = "Author Rejected"
    case verificationPending = "Verification Pending"

    var databaseValue: String {
        switch self {
        case .bookPublished:
            return "book_published"
        case .reviewReceived:
            return "review_received"
        case .followerGained:
            return "follower_gained"
        case .recordingCompleted:
            return "recording_completed"
        case .milestoneReached:
            return "milestone_reached"
        case .chapterCompleted:
            return "chapter_completed"
        case .draftSaved:
            return "draft_saved"
        case .authorApproved:
            return "author_approved"
        case .audiobookGenerated:
            return "audiobook_generated"
        case .bookUploaded:
            return "book_uploaded"
        case .authorRejected:
            return "author_rejected"
        case .verificationPending:
            return "verification_pending"
        }
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let rawValue = try container.decode(String.self)

        switch rawValue.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "book_published", "book published":
            self = .bookPublished
        case "review_received", "review received":
            self = .reviewReceived
        case "follower_gained", "follower gained":
            self = .followerGained
        case "recording_completed", "recording completed":
            self = .recordingCompleted
        case "milestone_reached", "milestone reached":
            self = .milestoneReached
        case "chapter_completed", "chapter completed":
            self = .chapterCompleted
        case "draft_saved", "draft saved":
            self = .draftSaved
        case "author_approved", "author approved":
            self = .authorApproved
        case "audiobook_generated", "audiobook generated":
            self = .audiobookGenerated
        case "book_uploaded", "book uploaded":
            self = .bookUploaded
        case "author_rejected", "author rejected":
            self = .authorRejected
        case "verification_pending", "verification pending":
            self = .verificationPending
        default:
            self = AuthorActivityType(rawValue: rawValue) ?? .milestoneReached
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

enum AuthorGenre: String, Codable, CaseIterable {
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

// MARK: - Supporting Structures

struct CountryDistribution: Equatable, Codable {
    let country: String
    let listenerCount: Int
    let percentage: Double
}

struct AudienceDemographics: Equatable, Codable {
    var ageGroups: [AgeGroupDistribution]
    var genders: [GenderDistribution]
    
    init() {
        self.ageGroups = []
        self.genders = []
    }
}

struct AgeGroupDistribution: Equatable, Codable {
    let ageGroup: String
    let percentage: Double
}

struct GenderDistribution: Equatable, Codable {
    let gender: String
    let percentage: Double
}

// MARK: - Author Data Container

struct AuthorDataContainer: Equatable, Codable {
    var authors: [Author]
    
    init() {
        self.authors = []
    }
    
    static func ==(lhs: AuthorDataContainer, rhs: AuthorDataContainer) -> Bool {
        return lhs.authors == rhs.authors
    }
}

// MARK: - Author Data Model Manager

class AuthorDataModel {
    
    static let shared = AuthorDataModel()
    
    private let documentsDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
    private let authorsArchiveURL: URL
    
    private var authorDataContainer: AuthorDataContainer
    
    private init() {
        authorsArchiveURL = documentsDirectory.appendingPathComponent("authorsData").appendingPathExtension("json")
        authorDataContainer = AuthorDataContainer()
        loadAuthorData()
    }

    private func deleteDebugLog(_ message: String) {
#if DEBUG
        print("[DraftDeleteDebug][AuthorDataModel] \(message)")
#endif
    }
    
    // MARK: - Private Helper Methods
    
    private func getAuthorIndex(byId authorId: UUID) -> Int? {
        return authorDataContainer.authors.firstIndex { $0.id == authorId }
    }
    
    private func getAuthorIndex(byUserId userId: UUID) -> Int? {
        return authorDataContainer.authors.firstIndex { $0.userId == userId }
    }
    
    // MARK: - Public Helper Methods
    
    /// Get all authors (for published books conversion)
    func getAllAuthors() -> [Author] {
        return authorDataContainer.authors
    }
    
    private func getBookIndex(bookId: UUID, authorIndex: Int) -> Int? {
        return authorDataContainer.authors[authorIndex].books.firstIndex { $0.id == bookId }
    }
    
    private func getDraftIndex(draftId: UUID, authorIndex: Int) -> Int? {
        return authorDataContainer.authors[authorIndex].drafts.firstIndex { $0.id == draftId }
    }
    
    private func getDraftIndexForBook(bookId: UUID, authorIndex: Int) -> Int? {
        return authorDataContainer.authors[authorIndex].drafts.firstIndex { $0.book.id == bookId }
    }
    
    private func normalizedBook(_ book: Book, for authorId: UUID) -> Book {
        guard book.authorId != authorId else { return book }
        
        var normalizedBook = Book(
            id: book.id,
            authorId: authorId,
            title: book.title,
            description: book.description,
            genre: book.genre,
            status: book.status
        )
        normalizedBook.chapters = book.chapters
        normalizedBook.coverImageURL = book.coverImageURL
        normalizedBook.wordCount = book.wordCount
        normalizedBook.createdAt = book.createdAt
        normalizedBook.updatedAt = book.updatedAt
        normalizedBook.progress = book.progress
        normalizedBook.publishedDate = book.publishedDate
        normalizedBook.totalPlays = book.totalPlays
        normalizedBook.totalListeners = book.totalListeners
        normalizedBook.averageRating = book.averageRating
        normalizedBook.audiobook = book.audiobook
        normalizedBook.coverImagePath = book.coverImagePath
        normalizedBook.manuscriptPath = book.manuscriptPath
        normalizedBook.voiceSamplePath = book.voiceSamplePath
        normalizedBook.identityDocumentPaths = book.identityDocumentPaths
        normalizedBook.ownershipDocumentPaths = book.ownershipDocumentPaths
        normalizedBook.audiobookPath = book.audiobookPath
        normalizedBook.processingJobId = book.processingJobId
        normalizedBook.awaitingVerification = book.awaitingVerification
        normalizedBook.verificationId = book.verificationId
        return normalizedBook
    }

    private func dedupeDisplayKey(for book: Book) -> String {
        let titleKey = normalizedDedupeTitleKey(book.title)
        return "\(titleKey)|\(book.genre.rawValue.lowercased())"
    }

    private func normalizedDedupeTitleKey(_ rawTitle: String) -> String {
        let lowered = rawTitle
            .folding(options: [.diacriticInsensitive, .widthInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        let filteredScalars = lowered.unicodeScalars.filter {
            CharacterSet.alphanumerics.contains($0)
        }
        return String(String.UnicodeScalarView(filteredScalars))
    }
    
    private func resolvedAuthorIndex(for authorId: UUID, bookId: UUID? = nil) -> Int? {
        if let directIndex = getAuthorIndex(byId: authorId) {
            return directIndex
        }
        
        guard let bookId else { return nil }
        
        return authorDataContainer.authors.firstIndex { author in
            author.books.contains(where: { $0.id == bookId }) ||
            author.drafts.contains(where: { $0.book.id == bookId })
        }
    }
    
    // MARK: - Author Dashboard Methods
    
    func getAuthorDashboardStats(for authorId: UUID) -> (booksPublished: Int, totalListeners: Int, averageRating: Double, newFollowers: Int)? {
        guard let author = getAuthorById(authorId) else { return nil }
        
        let publishedBooks = author.books.filter { $0.status == .published }
        let booksPublished = publishedBooks.count
        let totalListeners = author.books.reduce(0) { $0 + $1.totalListeners }
        let averageRating: Double = {
            guard !publishedBooks.isEmpty else { return 0.0 }
            let total = publishedBooks.reduce(0.0) { $0 + $1.averageRating }
            return total / Double(publishedBooks.count)
        }()
        
        guard let thirtyDaysAgo = Calendar.current.date(byAdding: .day, value: -30, to: Date()) else {
            return (booksPublished, totalListeners, averageRating, 0)
        }
        
        let newFollowers = author.recentActivities.filter {
            $0.type == .followerGained && $0.timestamp > thirtyDaysAgo
        }.count
        
        return (booksPublished, totalListeners, averageRating, newFollowers)
    }
    
    func getRecentActivitiesForDashboard(for authorId: UUID, limit: Int = 5) -> [(type: AuthorActivityType, title: String, description: String, timeAgo: String)]? {
        guard let author = getAuthorById(authorId) else { return nil }
        
        let sortedActivities = author.recentActivities.sorted { $0.timestamp > $1.timestamp }
        let limitedActivities = Array(sortedActivities.prefix(limit))
        
        return limitedActivities.map { activity in
            let timeAgo = getTimeAgoString(from: activity.timestamp)
            return (activity.type, activity.title, activity.description, timeAgo)
        }
    }
    
    func getRecentBooksForDashboard(for authorId: UUID, limit: Int = 3) -> [(title: String, status: AuthorBookStatus, progress: Double, lastUpdated: String)]? {
        guard let author = getAuthorById(authorId) else { return nil }
        
        let sortedBooks = author.books.sorted { $0.updatedAt > $1.updatedAt }
        let limitedBooks = Array(sortedBooks.prefix(limit))
        
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "MMM d, yyyy"
        
        return limitedBooks.map { book in
            let lastUpdated = dateFormatter.string(from: book.updatedAt)
            return (book.title, book.status, book.progress, lastUpdated)
        }
    }
    
    // MARK: - Author CRUD Operations
    
    func getAuthor(for userId: UUID) -> Author? {
        return authorDataContainer.authors.first { $0.userId == userId }
    }
    
    func getAuthorById(_ authorId: UUID) -> Author? {
        return authorDataContainer.authors.first { $0.id == authorId }
    }
    
    func getAuthorContainingBook(_ bookId: UUID) -> Author? {
        return authorDataContainer.authors.first { author in
            author.books.contains(where: { $0.id == bookId }) ||
            author.drafts.contains(where: { $0.book.id == bookId })
        }
    }
    
    func createAuthor(_ author: Author) {
        var newAuthor = author
        // Initialize empty arrays for the new author
        newAuthor.books = []
        newAuthor.drafts = []
        newAuthor.recentActivities = []
        newAuthor.analytics = AuthorAnalytics()

        if let existingIndex = getAuthorIndex(byUserId: newAuthor.userId) {
            let existingAuthor = authorDataContainer.authors[existingIndex]
            authorDataContainer.authors[existingIndex] = mergeAuthorSnapshots(preferred: newAuthor, fallback: existingAuthor)
            saveAuthorData()
            return
        }

        authorDataContainer.authors.append(newAuthor)
        saveAuthorData()
        
        addRecentActivity(for: newAuthor.id, AuthorRecentActivity(
            type: .milestoneReached,
            title: "Welcome to Resonance!",
            description: "Your author profile has been created"
        ))
        
        // Sync to Supabase
        Task {
            if let syncedAuthor = try? await AuthorDataModelSupabase.shared.createAuthor(newAuthor) {
                self.replaceLocalAuthor(for: newAuthor.userId, with: syncedAuthor)
            }
        }
    }

    func replaceLocalAuthor(for localUserId: UUID, with author: Author) {
        guard author.userId == localUserId else {
            return
        }

        var hydratedAuthor = author
        hydratedAuthor.userId = localUserId
        var targetIndex: Int?

        if let existingIndex = authorDataContainer.authors.firstIndex(where: { $0.userId == localUserId || $0.id == author.id }) {
            let existingBooks = authorDataContainer.authors[existingIndex].books.filter { $0.authorId == hydratedAuthor.id }
            let existingDrafts = authorDataContainer.authors[existingIndex].drafts.filter { $0.book.authorId == hydratedAuthor.id }
            let existingActivities = authorDataContainer.authors[existingIndex].recentActivities
            let existingAnalytics = authorDataContainer.authors[existingIndex].analytics
            let existingTimeSeries = authorDataContainer.authors[existingIndex].analyticsTimeSeries
            let existingVoicePath = authorDataContainer.authors[existingIndex].voiceSamplePath

            if hydratedAuthor.books.isEmpty { hydratedAuthor.books = existingBooks }
            if hydratedAuthor.drafts.isEmpty { hydratedAuthor.drafts = existingDrafts }
            if hydratedAuthor.recentActivities.isEmpty { hydratedAuthor.recentActivities = existingActivities }
            if hydratedAuthor.analytics == nil { hydratedAuthor.analytics = existingAnalytics }
            hydratedAuthor.analyticsTimeSeries = existingTimeSeries
            if hydratedAuthor.voiceSamplePath == nil { hydratedAuthor.voiceSamplePath = existingVoicePath }
            hydratedAuthor.books = hydratedAuthor.books.map { normalizedBook($0, for: hydratedAuthor.id) }
            hydratedAuthor.drafts = hydratedAuthor.drafts.map { draft in
                var updatedDraft = draft
                updatedDraft.book = normalizedBook(draft.book, for: hydratedAuthor.id)
                return updatedDraft
            }

            authorDataContainer.authors[existingIndex] = hydratedAuthor
            targetIndex = existingIndex
        } else {
            hydratedAuthor.books = hydratedAuthor.books.map { normalizedBook($0, for: hydratedAuthor.id) }
            hydratedAuthor.drafts = hydratedAuthor.drafts.map { draft in
                var updatedDraft = draft
                updatedDraft.book = normalizedBook(draft.book, for: hydratedAuthor.id)
                return updatedDraft
            }
            authorDataContainer.authors.append(hydratedAuthor)
            targetIndex = authorDataContainer.authors.count - 1
        }

        if let targetIndex {
            for index in stride(from: authorDataContainer.authors.count - 1, through: 0, by: -1) where index != targetIndex {
                if authorDataContainer.authors[index].userId == localUserId {
                    authorDataContainer.authors.remove(at: index)
                }
            }
        }

        saveAuthorData()
    }

    func reconcileLocalCache(for user: User) {
        var authors = authorDataContainer.authors
        var changed = false

        // Security-first isolation: never keep other users' author payloads
        // in the active local cache.
        let beforePruneCount = authors.count
        authors.removeAll { $0.userId != user.id }
        if authors.count != beforePruneCount {
            changed = true
        }

        let matchingAuthors = authors.enumerated().filter { $0.element.userId == user.id }
        if matchingAuthors.count > 1 {
            let sorted = matchingAuthors.sorted { lhs, rhs in
                authorContentScore(lhs.element) > authorContentScore(rhs.element)
            }

            var merged = sorted[0].element
            for duplicate in sorted.dropFirst() {
                merged = mergeAuthorSnapshots(preferred: merged, fallback: duplicate.element)
            }

            authors.removeAll { $0.userId == user.id }
            authors.append(merged)
            changed = true
        }

        guard changed else { return }

        authorDataContainer.authors = authors
        saveAuthorData()
    }

    /// Clears in-memory cache between sessions to avoid showing stale rows
    /// before the next account sync completes.
    func clearInMemoryCache() {
        authorDataContainer = AuthorDataContainer()
    }
    
    func updateAuthor(_ author: Author) {
        guard let index = getAuthorIndex(byId: author.id) else { return }
        authorDataContainer.authors[index] = author
        saveAuthorData()
        
        // Sync to Supabase
        Task {
            try? await AuthorDataModelSupabase.shared.updateAuthor(author)
        }
    }
    
    func deleteAuthor(_ authorId: UUID) {
        authorDataContainer.authors.removeAll { $0.id == authorId }
        saveAuthorData()
    }
    
    // MARK: - Book CRUD Operations
    
    func getAllBooks(for authorId: UUID) -> [Book]? {
        guard let author = getAuthorById(authorId) else { return nil }
        return author.books
    }
    
    func getBookById(_ bookId: UUID, authorId: UUID) -> Book? {
          guard let authorIndex = resolvedAuthorIndex(for: authorId, bookId: bookId),
              let bookIndex = getBookIndex(bookId: bookId, authorIndex: authorIndex) else { return nil }
          return authorDataContainer.authors[authorIndex].books[bookIndex]
    }
    
    func getBooks(by status: AuthorBookStatus, for authorId: UUID) -> [Book]? {
        guard let author = getAuthorById(authorId) else { return nil }
        return author.books.filter { $0.status == status }
    }
    
    func getPublishedBooks(for authorId: UUID) -> [Book]? {
        return getBooks(by: .published, for: authorId)
    }

    func mergeRemoteBooks(_ books: [Book], into authorId: UUID) {
        guard let authorIndex = getAuthorIndex(byId: authorId), !books.isEmpty else { return }

        var didChange = false

        for book in books {
            if let existingIndex = authorDataContainer.authors[authorIndex].books.firstIndex(where: { $0.id == book.id }) {
                authorDataContainer.authors[authorIndex].books[existingIndex] = book
            } else {
                authorDataContainer.authors[authorIndex].books.append(book)
            }
            didChange = true
        }

        if didChange {
            saveAuthorData()
        }
    }

    /// Security-first sync: replace local list with server-owned books only.
    /// Use this when a Supabase fetch succeeds (including empty result) so stale/cross-user
    /// local artifacts cannot remain visible.
    func replaceRemoteBooks(_ books: [Book], for authorId: UUID) {
        guard let authorIndex = getAuthorIndex(byId: authorId) else { return }

        let ownedRemoteBooks = books.filter { $0.authorId == authorId }
        if ownedRemoteBooks.count != books.count {
        }

        let normalized = ownedRemoteBooks.map { normalizedBook($0, for: authorId) }

        // Deduplicate server/local collisions: first by ID, then by title+genre (case-insensitive).
        var uniqueById: [UUID: Book] = [:]
        for book in normalized {
            if let existing = uniqueById[book.id] {
                uniqueById[book.id] = book.updatedAt >= existing.updatedAt ? book : existing
            } else {
                uniqueById[book.id] = book
            }
        }

        var uniqueByDisplayKey: [String: Book] = [:]
        for book in uniqueById.values {
            let key = dedupeDisplayKey(for: book)
            if let existing = uniqueByDisplayKey[key] {
                uniqueByDisplayKey[key] = book.updatedAt >= existing.updatedAt ? book : existing
            } else {
                uniqueByDisplayKey[key] = book
            }
        }

        let stableBooks = Array(uniqueByDisplayKey.values).sorted { lhs, rhs in
            if lhs.updatedAt != rhs.updatedAt {
                return lhs.updatedAt > rhs.updatedAt
            }
            return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
        }

        authorDataContainer.authors[authorIndex].books = stableBooks
        saveAuthorData()
    }

    @discardableResult
    func ensureLocalAuthor(for user: User, preferredPenName: String? = nil) -> Author {
        if let existingAuthor = getAuthor(for: user.id) {
            return existingAuthor
        }

        let storedPenName = UserDefaults.standard.string(forKey: "author_pen_name_\(user.id.uuidString)")
        let resolvedPenName = (preferredPenName ?? storedPenName ?? user.fullName)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let fallbackAuthor = Author(
            userId: user.id,
            penName: resolvedPenName.isEmpty ? user.fullName : resolvedPenName
        )
        createAuthor(fallbackAuthor)
        return getAuthor(for: user.id) ?? fallbackAuthor
    }

    @discardableResult
    func recoverBooksFromLocalArtifacts(for authorId: UUID) -> [Book] {
        guard let authorIndex = getAuthorIndex(byId: authorId) else { return [] }

        let recoveredBooks = buildRecoveredBooks(
            for: authorId,
            existingBooks: authorDataContainer.authors[authorIndex].books
        )

        guard !recoveredBooks.isEmpty else { return [] }

        for recoveredBook in recoveredBooks {
            if let existingIndex = authorDataContainer.authors[authorIndex].books.firstIndex(where: { $0.id == recoveredBook.id }) {
                let existingBook = authorDataContainer.authors[authorIndex].books[existingIndex]
                authorDataContainer.authors[authorIndex].books[existingIndex] = mergeRecoveredBook(existing: existingBook, recovered: recoveredBook)
            } else {
                authorDataContainer.authors[authorIndex].books.append(recoveredBook)
            }
        }

        saveAuthorData()
        return recoveredBooks
    }
    
    func addBook(_ book: Book, to authorId: UUID) -> Bool {
        guard let authorIndex = getAuthorIndex(byId: authorId) else {
            return false
        }
        
        authorDataContainer.authors[authorIndex].books.append(book)
        saveAuthorData()
        
        addRecentActivity(for: authorId, AuthorRecentActivity(
            type: .draftSaved,
            title: "New book created",
            description: book.title,
            bookId: book.id
        ))
        
        // Sync to Supabase
        Task {
            try? await AuthorDataModelSupabase.shared.addBook(book)
        }
        
        return true
    }
    
    func updateBook(_ book: Book, for authorId: UUID) -> Bool {
        guard let authorIndex = resolvedAuthorIndex(for: authorId, bookId: book.id),
              let bookIndex = getBookIndex(bookId: book.id, authorIndex: authorIndex) else {
            return false
        }
        
        let resolvedAuthorId = authorDataContainer.authors[authorIndex].id
        var updatedBook = normalizedBook(book, for: resolvedAuthorId)
        updatedBook.updatedAt = Date()
        authorDataContainer.authors[authorIndex].books[bookIndex] = updatedBook
        
        if let draftIndex = getDraftIndexForBook(bookId: book.id, authorIndex: authorIndex) {
            authorDataContainer.authors[authorIndex].drafts[draftIndex].book = updatedBook
            authorDataContainer.authors[authorIndex].drafts[draftIndex].lastModified = Date()
        }
        saveAuthorData()
        
        // Sync to Supabase
        Task {
            try? await AuthorDataModelSupabase.shared.updateBook(updatedBook)
        }
        
        return true
    }
    
    func deleteBook(_ bookId: UUID, from authorId: UUID) -> Bool {
        guard let authorIndex = resolvedAuthorIndex(for: authorId, bookId: bookId) else { return false }
        let resolvedAuthorId = authorDataContainer.authors[authorIndex].id
        let deletingBookTitle = authorDataContainer.authors[authorIndex]
            .books
            .first(where: { $0.id == bookId })?
            .title
        
        authorDataContainer.authors[authorIndex].books.removeAll { $0.id == bookId }
        
        // Also remove any drafts that reference this book
        authorDataContainer.authors[authorIndex].drafts.removeAll { $0.book.id == bookId }
        
        saveAuthorData()
        
        // Sync to Supabase
        Task {
            try? await AuthorDataModelSupabase.shared.deleteBook(
                bookId,
                authorId: resolvedAuthorId,
                titleHint: deletingBookTitle
            )
        }
        
        return true
    }

    @MainActor
    func deleteBookEverywhere(_ bookId: UUID, from authorId: UUID) async throws {
        deleteDebugLog("deleteBookEverywhere called bookId=\(bookId.uuidString) requestedAuthorId=\(authorId.uuidString)")
        guard let authorIndex = resolvedAuthorIndex(for: authorId, bookId: bookId) else {
            deleteDebugLog("deleteBookEverywhere failed: local book lookup failed bookId=\(bookId.uuidString)")
            throw NSError(
                domain: "AuthorDataModel",
                code: 404,
                userInfo: [NSLocalizedDescriptionKey: "Book not found in local author profile."]
            )
        }

        let resolvedAuthorId = authorDataContainer.authors[authorIndex].id
        let localBookCountBefore = authorDataContainer.authors[authorIndex].books.count
        let deletingBook = authorDataContainer.authors[authorIndex].books.first(where: { $0.id == bookId })
        let deletingBookTitleKey = normalizedDedupeTitleKey(deletingBook?.title ?? "")
        let deletingBookDisplayKey = deletingBook.map(dedupeDisplayKey)
        let shouldCascadeDeleteLocalDuplicates = deletingBook?.status != .published
            && !deletingBookTitleKey.isEmpty
        deleteDebugLog(
            "deleteBookEverywhere resolvedAuthorId=\(resolvedAuthorId.uuidString) localBooksBefore=\(localBookCountBefore)"
        )
        try await AuthorDataModelSupabase.shared.deleteBook(
            bookId,
            authorId: resolvedAuthorId,
            titleHint: deletingBook?.title
        )
        deleteDebugLog("deleteBookEverywhere remote delete success bookId=\(bookId.uuidString)")

        let localBookIdsToDelete: Set<UUID>
        if shouldCascadeDeleteLocalDuplicates, let deletingBookDisplayKey {
            localBookIdsToDelete = Set(
                authorDataContainer.authors[authorIndex].books.compactMap { localBook in
                    if localBook.id == bookId {
                        return localBook.id
                    }
                    guard localBook.status != .published else { return nil }
                    let sameDisplayKey = dedupeDisplayKey(for: localBook) == deletingBookDisplayKey
                    let sameNormalizedTitle = normalizedDedupeTitleKey(localBook.title) == deletingBookTitleKey
                    guard sameDisplayKey || sameNormalizedTitle else { return nil }
                    return localBook.id
                }
            )
        } else {
            localBookIdsToDelete = Set([bookId])
        }

        authorDataContainer.authors[authorIndex].books.removeAll { localBookIdsToDelete.contains($0.id) }
        authorDataContainer.authors[authorIndex].drafts.removeAll { localBookIdsToDelete.contains($0.book.id) }
        saveAuthorData()
        let localBookCountAfter = authorDataContainer.authors[authorIndex].books.count
        deleteDebugLog(
            "deleteBookEverywhere local delete success bookId=\(bookId.uuidString) removedLocalIds=\(localBookIdsToDelete.count) localBooksAfter=\(localBookCountAfter)"
        )
    }
    
    func publishBook(_ bookId: UUID, for authorId: UUID) -> Bool {
        guard let authorIndex = resolvedAuthorIndex(for: authorId, bookId: bookId),
              let bookIndex = getBookIndex(bookId: bookId, authorIndex: authorIndex) else {
            return false
        }
        
        var book = authorDataContainer.authors[authorIndex].books[bookIndex]
        book = normalizedBook(book, for: authorDataContainer.authors[authorIndex].id)
        book.status = .published
        book.publishedDate = Date()
        authorDataContainer.authors[authorIndex].books[bookIndex] = book
        
        if let draftIndex = getDraftIndexForBook(bookId: bookId, authorIndex: authorIndex) {
            authorDataContainer.authors[authorIndex].drafts[draftIndex].book = book
            authorDataContainer.authors[authorIndex].drafts[draftIndex].lastModified = Date()
        }
        
        saveAuthorData()
        
        addRecentActivity(for: authorId, AuthorRecentActivity(
            type: .bookPublished,
            title: "Book Published",
            description: book.title,
            bookId: book.id
        ))
        
        // Sync to Supabase
        Task {
            let author = self.getAuthorById(authorId)
            if let author = author {
                try? await AuthorDataModelSupabase.shared.publishBook(book, author: author)
            }
        }
        
        return true
    }
    
    // MARK: - Chapter CRUD Operations
    
    func getChapters(for bookId: UUID, authorId: UUID) -> [AuthorChapter]? {
        guard let book = getBookById(bookId, authorId: authorId) else { return nil }
        return book.chapters.sorted { $0.order < $1.order }
    }
    
    func addChapter(_ chapter: AuthorChapter, to bookId: UUID, authorId: UUID) -> Bool {
        guard let authorIndex = getAuthorIndex(byId: authorId),
              let bookIndex = getBookIndex(bookId: bookId, authorIndex: authorIndex) else {
            return false
        }
        
        authorDataContainer.authors[authorIndex].books[bookIndex].chapters.append(chapter)
        authorDataContainer.authors[authorIndex].books[bookIndex].wordCount += chapter.wordCount
        authorDataContainer.authors[authorIndex].books[bookIndex].updatedAt = Date()
        
        saveAuthorData()
        
        if chapter.status == .completed {
            addRecentActivity(for: authorId, AuthorRecentActivity(
                type: .chapterCompleted,
                title: "Chapter completed",
                description: chapter.title,
                bookId: bookId
            ))
        }
        
        return true
    }
    
    func updateChapter(_ chapter: AuthorChapter, for bookId: UUID, authorId: UUID) -> Bool {
        guard let authorIndex = getAuthorIndex(byId: authorId),
              let bookIndex = getBookIndex(bookId: bookId, authorIndex: authorIndex),
              let chapterIndex = authorDataContainer.authors[authorIndex].books[bookIndex].chapters.firstIndex(where: { $0.id == chapter.id }) else {
            return false
        }
        
        var updatedChapter = chapter
        updatedChapter.updatedAt = Date()
        authorDataContainer.authors[authorIndex].books[bookIndex].chapters[chapterIndex] = updatedChapter
        authorDataContainer.authors[authorIndex].books[bookIndex].updatedAt = Date()
        
        saveAuthorData()
        return true
    }
    
    // MARK: - Draft Operations
    
    func getAllDrafts(for authorId: UUID) -> [Draft]? {
        guard let author = getAuthorById(authorId) else { return nil }
        return author.drafts
    }
    
    func addDraft(_ draft: Draft, to authorId: UUID) -> Bool {
        guard let authorIndex = getAuthorIndex(byId: authorId) else { return false }
        
        authorDataContainer.authors[authorIndex].drafts.append(draft)
        saveAuthorData()
        return true
    }
    
    func updateDraft(_ draft: Draft, for authorId: UUID) -> Bool {
        guard let authorIndex = getAuthorIndex(byId: authorId),
              let draftIndex = getDraftIndex(draftId: draft.id, authorIndex: authorIndex) else {
            return false
        }
        
        var updatedDraft = draft
        updatedDraft.lastModified = Date()
        authorDataContainer.authors[authorIndex].drafts[draftIndex] = updatedDraft
        saveAuthorData()
        return true
    }
    
    func convertDraftToBook(_ draftId: UUID, for authorId: UUID) -> Bool {
        guard let authorIndex = getAuthorIndex(byId: authorId),
              let draftIndex = getDraftIndex(draftId: draftId, authorIndex: authorIndex) else {
            return false
        }
        
        let draft = authorDataContainer.authors[authorIndex].drafts[draftIndex]
        var book = draft.book
        book.status = .inReview
        
        // Add to books and remove from drafts
        authorDataContainer.authors[authorIndex].books.append(book)
        authorDataContainer.authors[authorIndex].drafts.remove(at: draftIndex)
        
        saveAuthorData()
        return true
    }
    
    // MARK: - Audiobook Operations
    
    func getAudiobook(for bookId: UUID, authorId: UUID) -> AuthorAudiobook? {
        return getBookById(bookId, authorId: authorId)?.audiobook
    }
    
    func addOrUpdateAudiobook(_ audiobook: AuthorAudiobook, for bookId: UUID, authorId: UUID) -> Bool {
        guard let authorIndex = getAuthorIndex(byId: authorId),
              let bookIndex = getBookIndex(bookId: bookId, authorIndex: authorIndex) else {
            return false
        }
        
        authorDataContainer.authors[authorIndex].books[bookIndex].audiobook = audiobook
        saveAuthorData()
        
        if audiobook.generationStatus == .published {
            addRecentActivity(for: authorId, AuthorRecentActivity(
                type: .recordingCompleted,
                title: "Audiobook published",
                description: "Your audiobook is now live",
                bookId: bookId
            ))
        }
        
        return true
    }
    
    // MARK: - Recent Activities
    
    func getRecentActivities(for authorId: UUID, limit: Int? = nil) -> [AuthorRecentActivity]? {
        guard let author = getAuthorById(authorId) else { return nil }
        
        let sorted = author.recentActivities.sorted { $0.timestamp > $1.timestamp }
        
        if let limit = limit {
            return Array(sorted.prefix(limit))
        }
        return sorted
    }
    
    func addRecentActivity(for authorId: UUID, _ activity: AuthorRecentActivity) {
        guard let authorIndex = getAuthorIndex(byId: authorId) else { return }
        
        authorDataContainer.authors[authorIndex].recentActivities.append(activity)
        
        // Keep only last 100 activities
        if authorDataContainer.authors[authorIndex].recentActivities.count > 100 {
            let sorted = authorDataContainer.authors[authorIndex].recentActivities.sorted { $0.timestamp > $1.timestamp }
            authorDataContainer.authors[authorIndex].recentActivities = Array(sorted.prefix(100))
        }
        
        saveAuthorData()
    }
    
    func generateSampleNotificationsIfNeeded(for authorId: UUID) {
        guard let author = getAuthorById(authorId) else { return }
        let activities = author.recentActivities
        
        let hasApproval = activities.contains { $0.type == .authorApproved }
        let hasAudiobook = activities.contains { $0.type == .audiobookGenerated }
        let hasUpload = activities.contains { $0.type == .bookUploaded }
        
        if !hasApproval {
            addRecentActivity(for: authorId, AuthorRecentActivity(
                type: .authorApproved,
                title: "Author Account Approved",
                description: "Your author account has been approved by the admin"
            ))
        }
        
        if !hasAudiobook {
            addRecentActivity(for: authorId, AuthorRecentActivity(
                type: .audiobookGenerated,
                title: "Audiobook Generated",
                description: "Your audiobook has been generated"
            ))
        }
        
        if !hasUpload {
            addRecentActivity(for: authorId, AuthorRecentActivity(
                type: .bookUploaded,
                title: "Book Uploaded",
                description: "Your book has been uploaded"
            ))
        }
    }

    // MARK: - Analytics Seeder
    
    // MARK: - Analytics
    
    func getAnalytics(for authorId: UUID) -> AuthorAnalytics? {
        return getAuthorById(authorId)?.analytics
    }
    
    func updateAnalytics(_ newAnalytics: AuthorAnalytics, for authorId: UUID) -> Bool {
        guard let authorIndex = getAuthorIndex(byId: authorId) else { return false }
        
        authorDataContainer.authors[authorIndex].analytics = newAnalytics
        saveAuthorData()
        return true
    }
    
    func calculateAnalytics(for authorId: UUID) -> AuthorAnalytics? {
        guard let author = getAuthorById(authorId) else { return nil }
        
        var analytics = AuthorAnalytics()
        let publishedBooks = author.books.filter { $0.status == .published }
        
        analytics.totalPlays = publishedBooks.reduce(0) { $0 + $1.totalPlays }
        analytics.totalListeners = publishedBooks.reduce(0) { $0 + $1.totalListeners }
        analytics.totalStreams = analytics.totalPlays
        analytics.totalFollowers = author.followerCount
        
        if !publishedBooks.isEmpty {
            let totalRating = publishedBooks.reduce(0.0) { $0 + $1.averageRating }
            analytics.averageRating = totalRating / Double(publishedBooks.count)
        }
        
        // Calculate engagement rate
        if analytics.totalFollowers > 0 {
            analytics.engagementRate = (Double(analytics.totalPlays) / Double(analytics.totalFollowers)) * 100
        }
        
        // Get top countries from time series
        analytics.topCountries = getTopCountries(for: authorId, limit: 5)
        
        return analytics
    }
    
    // MARK: - Time-Series Analytics
    
    func recordDailySnapshot(for authorId: UUID) {
        guard let authorIndex = getAuthorIndex(byId: authorId) else { return }
        
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let today = dateFormatter.string(from: Date())
        
        var snapshot = authorDataContainer.authors[authorIndex].analyticsTimeSeries.dailySnapshots[today] ?? AnalyticsSnapshot()
        
        // Update snapshot with current data
        let author = authorDataContainer.authors[authorIndex]
        snapshot.plays = author.books.reduce(0) { $0 + $1.totalPlays }
        snapshot.uniqueListeners = author.books.reduce(0) { $0 + $1.totalListeners }
        snapshot.averageRating = author.analytics?.averageRating ?? 0.0
        
        authorDataContainer.authors[authorIndex].analyticsTimeSeries.dailySnapshots[today] = snapshot
        saveAuthorData()
    }
    
    func getAnalyticsForPeriod(authorId: UUID, days: Int) -> [AnalyticsSnapshot] {
        guard let author = getAuthorById(authorId) else { return [] }
        return author.analyticsTimeSeries.getSnapshots(forDays: days)
    }
    
    func calculateGrowthRate(for authorId: UUID, metric: String, days: Int) -> Double {
        let snapshots = getAnalyticsForPeriod(authorId: authorId, days: days)
        
        guard snapshots.count >= 2 else { return 0.0 }
        
        let oldValue: Int
        let newValue: Int
        
        switch metric {
        case "plays":
            oldValue = snapshots.first?.plays ?? 0
            newValue = snapshots.last?.plays ?? 0
        case "listeners":
            oldValue = snapshots.first?.uniqueListeners ?? 0
            newValue = snapshots.last?.uniqueListeners ?? 0
        case "followers":
            oldValue = snapshots.first?.newFollowers ?? 0
            newValue = snapshots.last?.newFollowers ?? 0
        default:
            return 0.0
        }
        
        guard oldValue > 0 else { return 0.0 }
        
        return ((Double(newValue) - Double(oldValue)) / Double(oldValue)) * 100.0
    }
    
    func getTopCountries(for authorId: UUID, limit: Int = 5) -> [CountryDistribution] {
        guard let author = getAuthorById(authorId) else { return [] }
        
        var countryTotals: [String: Int] = [:]
        
        // Aggregate countries from all daily snapshots
        for (_, snapshot) in author.analyticsTimeSeries.dailySnapshots {
            for (country, count) in snapshot.countries {
                countryTotals[country, default: 0] += count
            }
        }
        
        let totalListeners = countryTotals.values.reduce(0, +)
        
        // Convert to CountryDistribution and sort
        let distributions = countryTotals.map { country, count in
            let percentage = totalListeners > 0 ? (Double(count) / Double(totalListeners)) * 100.0 : 0.0
            return CountryDistribution(country: country, listenerCount: count, percentage: percentage)
        }.sorted { $0.listenerCount > $1.listenerCount }
        
        return Array(distributions.prefix(limit))
    }
    
    func incrementPlayCount(for bookId: UUID, authorId: UUID) {
        guard let authorIndex = getAuthorIndex(byId: authorId),
              let bookIndex = getBookIndex(bookId: bookId, authorIndex: authorIndex) else { return }
        
        authorDataContainer.authors[authorIndex].books[bookIndex].totalPlays += 1
        
        // Update daily snapshot
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let today = dateFormatter.string(from: Date())
        
        var snapshot = authorDataContainer.authors[authorIndex].analyticsTimeSeries.dailySnapshots[today] ?? AnalyticsSnapshot()
        snapshot.plays += 1
        authorDataContainer.authors[authorIndex].analyticsTimeSeries.dailySnapshots[today] = snapshot
        
        saveAuthorData()
    }
    
    func addListenerToBook(bookId: UUID, authorId: UUID, listenerId: UUID, country: String) {
        guard let authorIndex = getAuthorIndex(byId: authorId),
              let bookIndex = getBookIndex(bookId: bookId, authorIndex: authorIndex) else { return }
        
        authorDataContainer.authors[authorIndex].books[bookIndex].totalListeners += 1
        
        // Update daily snapshot
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let today = dateFormatter.string(from: Date())
        
        var snapshot = authorDataContainer.authors[authorIndex].analyticsTimeSeries.dailySnapshots[today] ?? AnalyticsSnapshot()
        snapshot.uniqueListeners += 1
        snapshot.countries[country, default: 0] += 1
        authorDataContainer.authors[authorIndex].analyticsTimeSeries.dailySnapshots[today] = snapshot
        
        saveAuthorData()
    }
    
    func updateBookRating(bookId: UUID, authorId: UUID, newRating: Double) {
        guard let authorIndex = getAuthorIndex(byId: authorId),
              let bookIndex = getBookIndex(bookId: bookId, authorIndex: authorIndex) else { return }
        
        let book = authorDataContainer.authors[authorIndex].books[bookIndex]
        
        // Calculate new average (simple moving average)
        let currentRating = book.averageRating
        let currentPlays = book.totalPlays
        
        if currentPlays > 0 {
            let totalRating = currentRating * Double(currentPlays) + newRating
            authorDataContainer.authors[authorIndex].books[bookIndex].averageRating = totalRating / Double(currentPlays + 1)
        } else {
            authorDataContainer.authors[authorIndex].books[bookIndex].averageRating = newRating
        }
        
        saveAuthorData()
    }
    
    // MARK: - Search and Filter Operations
    
    func searchBooks(query: String, for authorId: UUID) -> [Book]? {
        guard let author = getAuthorById(authorId) else { return nil }
        
        if query.isEmpty {
            return author.books
        }
        
        return author.books.filter { book in
            book.title.localizedCaseInsensitiveContains(query) ||
            book.description.localizedCaseInsensitiveContains(query) ||
            book.genre.rawValue.localizedCaseInsensitiveContains(query)
        }
    }
    
    // MARK: - Utility Methods
    
    private func getTimeAgoString(from date: Date) -> String {
        let now = Date()
        // Guard against future timestamps (clock skew, etc.)
        if date > now { return "Just now" }
        
        let components = Calendar.current.dateComponents([.minute, .hour, .day], from: date, to: now)
        
        if let minutes = components.minute, minutes < 60 {
            return "\(minutes) minutes ago"
        } else if let hours = components.hour, hours < 24 {
            return "\(hours) hours ago"
        } else if let days = components.day {
            return days == 1 ? "1 day ago" : "\(days) days ago"
        } else {
            return "Just now"
        }
    }

    private func authorContentScore(_ author: Author) -> Int {
        (author.books.count * 1000) + (author.drafts.count * 100) + author.recentActivities.count
    }

    private func mergeAuthorSnapshots(preferred: Author, fallback: Author) -> Author {
        var merged = preferred

        if merged.books.isEmpty {
            merged.books = fallback.books
        } else {
            for book in fallback.books where !merged.books.contains(where: { $0.id == book.id }) {
                merged.books.append(book)
            }
        }

        if merged.drafts.isEmpty {
            merged.drafts = fallback.drafts
        } else {
            for draft in fallback.drafts where !merged.drafts.contains(where: { $0.id == draft.id }) {
                merged.drafts.append(draft)
            }
        }

        if merged.recentActivities.isEmpty {
            merged.recentActivities = fallback.recentActivities
        } else {
            for activity in fallback.recentActivities where !merged.recentActivities.contains(where: { $0.id == activity.id }) {
                merged.recentActivities.append(activity)
            }
        }

        if (merged.bio?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true) {
            merged.bio = fallback.bio
        }
        if merged.genres.isEmpty {
            merged.genres = fallback.genres
        }
        if merged.profileImageURL == nil {
            merged.profileImageURL = fallback.profileImageURL
        }
        if merged.voiceSamplePath == nil {
            merged.voiceSamplePath = fallback.voiceSamplePath
        }
        if merged.analytics == nil {
            merged.analytics = fallback.analytics
        }
        if merged.analyticsTimeSeries.dailySnapshots.isEmpty {
            merged.analyticsTimeSeries = fallback.analyticsTimeSeries
        }

        merged.rating = max(merged.rating, fallback.rating)
        merged.followerCount = max(merged.followerCount, fallback.followerCount)
        merged.followingCount = max(merged.followingCount, fallback.followingCount)
        if fallback.memberSince < merged.memberSince {
            merged.memberSince = fallback.memberSince
        }

        let trimmedPenName = merged.penName.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedPenName.isEmpty {
            merged.penName = fallback.penName
        }

        return merged
    }

    private func buildRecoveredBooks(for authorId: UUID, existingBooks: [Book]) -> [Book] {
        let booksDirectory = documentsDirectory.appendingPathComponent("Books")
        let manuscriptURLs = (try? FileManager.default.contentsOfDirectory(
            at: booksDirectory,
            includingPropertiesForKeys: nil
        )) ?? []

        let manuscriptIDs: [UUID: String] = manuscriptURLs.reduce(into: [:]) { partialResult, url in
            guard
                url.lastPathComponent.hasPrefix("manuscript_"),
                let bookId = extractUUID(from: url.deletingPathExtension().lastPathComponent)
            else {
                return
            }

            partialResult[bookId] = "Books/\(url.lastPathComponent)"
        }

        guard !manuscriptIDs.isEmpty else { return [] }

        let libraryByBookId = Dictionary(
            uniqueKeysWithValues: loadLocalLibraryItems().map { ($0.audiobook.bookId, $0.audiobook) }
        )

        return manuscriptIDs.compactMap { bookId, manuscriptPath in
            guard !existingBooks.contains(where: { $0.id == bookId }) else { return nil }

            let audiobook = libraryByBookId[bookId]
            // Recovery is only allowed when local library explicitly points to the same author.
            guard let audiobook, audiobook.authorId == authorId else { return nil }
            let resolvedGenre = AuthorGenre(rawValue: audiobook.genre.rawValue) ?? .fiction
            let resolvedTitle = audiobook.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
                ? audiobook.title
                : "Recovered Draft"
            let resolvedDescription = audiobook.description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
                ? audiobook.description
                : "Recovered from local files"

            var recoveredBook = Book(
                id: bookId,
                authorId: authorId,
                title: resolvedTitle,
                description: resolvedDescription,
                genre: resolvedGenre,
                status: audiobook.chapters.isEmpty ? .draft : .ready
            )

            recoveredBook.manuscriptPath = manuscriptPath
            recoveredBook.coverImagePath = audiobook.coverImageURL?.hasPrefix("Images/") == true ? audiobook.coverImageURL : nil
            recoveredBook.coverImageURL = audiobook.coverImageURL
            recoveredBook.createdAt = audiobook.releaseDate
            recoveredBook.updatedAt = audiobook.releaseDate
            recoveredBook.progress = recoveredBook.status == .ready ? 1.0 : 0.0
            recoveredBook.averageRating = audiobook.rating

            recoveredBook.chapters = audiobook.chapters.enumerated().map { index, chapter in
                var recoveredChapter = AuthorChapter(
                    bookId: bookId,
                    title: chapter.title,
                    order: chapter.order > 0 ? chapter.order : index + 1,
                    status: .completed
                )
                recoveredChapter.duration = chapter.duration
                recoveredChapter.audioFileURL = chapter.audioUrl
                return recoveredChapter
            }

            if !recoveredBook.chapters.isEmpty {
                var recoveredAudiobook = AuthorAudiobook(bookId: bookId)
                recoveredAudiobook.generationStatus = .readyForPublish
                recoveredAudiobook.generationProgress = 1.0
                recoveredAudiobook.totalDuration = audiobook.duration
                recoveredAudiobook.stats.averageRating = audiobook.rating
                recoveredBook.audiobook = recoveredAudiobook
            }

            return recoveredBook
        }
    }

    private func loadLocalLibraryItems() -> [LibraryItem] {
        let libraryURL = documentsDirectory.appendingPathComponent("library").appendingPathExtension("json")
        guard
            let data = try? Data(contentsOf: libraryURL),
            let items = try? JSONDecoder().decode([LibraryItem].self, from: data)
        else {
            return []
        }

        return items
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

    private func mergeRecoveredBook(existing: Book, recovered: Book) -> Book {
        var merged = existing

        if merged.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            merged.title = recovered.title
        }
        if merged.description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            merged.description = recovered.description
        }
        if merged.chapters.isEmpty {
            merged.chapters = recovered.chapters
        }
        if merged.manuscriptPath == nil {
            merged.manuscriptPath = recovered.manuscriptPath
        }
        if merged.coverImagePath == nil {
            merged.coverImagePath = recovered.coverImagePath
        }
        if merged.coverImageURL == nil {
            merged.coverImageURL = recovered.coverImageURL
        }
        if merged.audiobook == nil {
            merged.audiobook = recovered.audiobook
        }
        if merged.status == .draft && recovered.status != .draft {
            merged.status = recovered.status
        }
        if merged.progress == 0 {
            merged.progress = recovered.progress
        }

        return merged
    }
    
    // MARK: - Data Persistence
    
    /// Get the path to the JSON file for debugging
    func getJSONFilePath() -> String {
        return authorsArchiveURL.path
    }
    
    /// Force reload data from disk (for debugging)
    func reloadFromDisk() {
        loadAuthorData()
    }
    
    private func loadAuthorData() {
        if let savedData: AuthorDataContainer = loadFromDisk(url: authorsArchiveURL, type: AuthorDataContainer.self) {
            authorDataContainer = savedData
        } else {
            authorDataContainer = AuthorDataContainer()
        }
    }
    
    private func loadFromDisk<T: Codable>(url: URL, type: T.Type) -> T? {
        guard FileManager.default.fileExists(atPath: url.path) else {
            return nil
        }
        
        do {
            let codedData = try Data(contentsOf: url)
            
            let decoder = JSONDecoder()
            let decoded = try decoder.decode(T.self, from: codedData)
            return decoded
        } catch let error as DecodingError {
            switch error {
            case .keyNotFound(_, _):
                break
            case .typeMismatch(_, _):
                break
            case .valueNotFound(_, _):
                break
            case .dataCorrupted(_):
                break
            @unknown default:
                break
            }
            return nil
        } catch {
            return nil
        }
    }
    
    private func saveAuthorData() {
        saveToDisk(data: authorDataContainer, url: authorsArchiveURL)
    }
    
    private func saveToDisk<T: Codable>(data: T, url: URL) {
        let jsonEncoder = JSONEncoder()
        jsonEncoder.outputFormatting = .prettyPrinted
        do {
            let codedData = try jsonEncoder.encode(data)
            
            // Atomic write to avoid partial writes
            try codedData.write(to: url, options: [.atomic])
            
            // Verify the write
            _ = FileManager.default.fileExists(atPath: url.path)
        } catch {
        }
    }
    
}
