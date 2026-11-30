//
//  ModerationService.swift
//  Resonance
//
//  Central moderation helper for reporting, blocking, and text validation.
//

import Foundation

enum ModerationTargetType: String, Codable {
    case author
    case book
    case review
}

enum ModerationReportReason: String, Codable, CaseIterable {
    case abusiveContent = "abusive_content"
    case harassment = "harassment"
    case hateSpeech = "hate_speech"
    case sexualContent = "sexual_content"
    case spam = "spam"
    case misinformation = "misinformation"
    case copyright = "copyright"
    case other = "other"

    var displayTitle: String {
        switch self {
        case .abusiveContent:
            return "Abusive or Offensive Content"
        case .harassment:
            return "Harassment or Bullying"
        case .hateSpeech:
            return "Hate Speech"
        case .sexualContent:
            return "Sexual or Inappropriate Content"
        case .spam:
            return "Spam or Scam"
        case .misinformation:
            return "Misleading Information"
        case .copyright:
            return "Copyright Issue"
        case .other:
            return "Other"
        }
    }
}

enum ModerationServiceError: LocalizedError {
    case accountRequired
    case guestAccountRestricted
    case invalidAuthor
    case cannotBlockSelf
    case authorAlreadyBlocked
    case prohibitedLanguage

    var errorDescription: String? {
        switch self {
        case .accountRequired:
            return "You need to sign in before using safety tools."
        case .guestAccountRestricted:
            return "Guest users cannot report or block users. Please sign up or log in."
        case .invalidAuthor:
            return "We could not find that author right now."
        case .cannotBlockSelf:
            return "You cannot block your own author account."
        case .authorAlreadyBlocked:
            return "This author is already blocked."
        case .prohibitedLanguage:
            return "Your text contains language that is not allowed by the community guidelines."
        }
    }
}

final class ModerationService {
    static let shared = ModerationService()

    private let supabase = SupabaseDataService.shared
    private(set) var blockedAuthorIds: Set<UUID> = []

    private let prohibitedWordTokens: Set<String> = [
        "asshole",
        "bastard",
        "bitch",
        "bullshit",
        "damn",
        "dick",
        "fuck",
        "fucking",
        "motherfucker",
        "shit",
        "slut",
        "whore"
    ]

    private let prohibitedPhrases: [String] = [
        "go to hell",
        "piece of shit"
    ]

    private init() {}

    func validateUserGeneratedText(_ text: String?) throws {
        guard let text else { return }

        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let lowered = trimmed.lowercased()
        if prohibitedPhrases.contains(where: { lowered.contains($0) }) {
            throw ModerationServiceError.prohibitedLanguage
        }

        let tokens = lowered.split { !$0.isLetter && !$0.isNumber }
        if tokens.contains(where: { prohibitedWordTokens.contains(String($0)) }) {
            throw ModerationServiceError.prohibitedLanguage
        }
    }

    func isAuthorBlocked(_ authorId: UUID) -> Bool {
        blockedAuthorIds.contains(authorId)
    }

    @discardableResult
    func refreshCurrentUserBlocks() async throws -> Set<UUID> {
        guard let user = try await UserDataModelSupabase.shared.getCurrentUser() else {
            blockedAuthorIds = []
            return []
        }

        if user.isGuest {
            blockedAuthorIds = []
            return []
        }

        let blocks = try await supabase.getUserBlocks(forBlockerUserId: user.id)
        let authorIds = Set(blocks.compactMap(\.blockedAuthorId))
        blockedAuthorIds = authorIds
        return authorIds
    }

    func submitAuthorReport(authorId: UUID, reason: ModerationReportReason, details: String? = nil) async throws {
        let user = try await currentUserForModeration()
        let author = try await supabase.getAuthor(byId: authorId)

        _ = try await supabase.createContentReport(
            reporterUserId: user.id,
            targetType: .author,
            targetId: authorId,
            reportedUserId: author?.userId,
            reportedAuthorId: authorId,
            reason: reason,
            details: details
        )
    }

    func submitBookReport(bookId: UUID, authorId: UUID, reason: ModerationReportReason, details: String? = nil) async throws {
        let user = try await currentUserForModeration()
        let author = try await supabase.getAuthor(byId: authorId)

        _ = try await supabase.createContentReport(
            reporterUserId: user.id,
            targetType: .book,
            targetId: bookId,
            reportedUserId: author?.userId,
            reportedAuthorId: authorId,
            reason: reason,
            details: details
        )
    }

    func blockAuthor(authorId: UUID, reason: String? = "Blocked from listener safety menu") async throws {
        let user = try await currentUserForModeration()

        if blockedAuthorIds.contains(authorId) {
            throw ModerationServiceError.authorAlreadyBlocked
        }

        guard let author = try await supabase.getAuthor(byId: authorId) else {
            throw ModerationServiceError.invalidAuthor
        }

        if author.userId == user.id {
            throw ModerationServiceError.cannotBlockSelf
        }

        _ = try await supabase.createUserBlock(
            blockerUserId: user.id,
            blockedUserId: author.userId,
            blockedAuthorId: authorId,
            reason: reason
        )

        _ = try await refreshCurrentUserBlocks()
        NotificationCenter.default.post(name: .moderationBlocksChanged, object: nil)
        NotificationCenter.default.post(name: .listenerCatalogChanged, object: nil)
    }

    private func currentUserForModeration() async throws -> User {
        guard let user = try await UserDataModelSupabase.shared.getCurrentUser() else {
            throw ModerationServiceError.accountRequired
        }

        if user.isGuest {
            throw ModerationServiceError.guestAccountRestricted
        }

        return user
    }
}