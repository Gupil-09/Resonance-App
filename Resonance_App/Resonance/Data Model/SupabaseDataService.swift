//
//  SupabaseDataService.swift
//  Resonance
//
//  Comprehensive Supabase CRUD service for all data operations.
//  Ported from SUPABASE RESONANCE reference and extended for:
//  • Admin / verification workflow
//  • Full analytics event tracking
//  • Library items
//  • Generation job tracking
//  • Bookmarks & reviews
//  • Notifications
//

import Foundation
import UIKit
import Supabase

final class SupabaseDataService {
    static let shared = SupabaseDataService()
    private let client = SupabaseManager.shared.client

    private init() {}

    nonisolated private func draftDeleteDebugLog(_ message: String) {
#if DEBUG
        print("[DraftDeleteDebug][SupabaseDataService] \(message)")
#endif
    }

    private func verificationDebugLog(_ message: String) {
#if DEBUG
        print("[VerificationEmailDebug][SupabaseDataService] \(message)")
#endif
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - User Operations
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    func createUser(authId: UUID, email: String, fullName: String, role: UserRole) async throws -> User {
        let userData: [String: String] = [
            "auth_id": authId.uuidString,
            "email": email,
            "full_name": fullName,
            "role": role.databaseValue
        ]

        let user: User = try await client
            .from("users")
            .insert(userData)
            .select()
            .single()
            .execute()
            .value

        return user
    }

    func getUser(byEmail email: String) async throws -> User? {
        let response: [User] = try await client
            .from("users")
            .select()
            .eq("email", value: email)
            .execute()
            .value

        return response.first
    }

    func getUser(byId id: UUID) async throws -> User? {
        let response: User = try await client
            .from("users")
            .select()
            .eq("id", value: id.uuidString)
            .single()
            .execute()
            .value

        return response
    }

    func getUser(byAuthId authId: UUID) async throws -> User? {
        let response: [User] = try await client
            .from("users")
            .select()
            .eq("auth_id", value: authId.uuidString)
            .execute()
            .value

        return response.first
    }

    func updateUser(_ user: User) async throws {
        // Only update columns that exist in the DB
        let userData: [String: AnyEncodable] = [
            "email": AnyEncodable(user.email),
            "full_name": AnyEncodable(user.fullName),
            "role": AnyEncodable(user.role.databaseValue),
            "profile_image_url": AnyEncodable(user.profileImageURL),
            "has_completed_author_verification": AnyEncodable(user.hasCompletedAuthorVerification)
        ]

        try await client
            .from("users")
            .update(userData)
            .eq("id", value: user.id.uuidString)
            .execute()
    }

    /// Lightweight patch — only updates profile_image_url (avoids missing-column errors)
    func updateProfileImageURL(userId: UUID, url: String) async throws {
        let patch: [String: AnyEncodable] = ["profile_image_url": AnyEncodable(url)]
        try await client
            .from("users")
            .update(patch)
            .eq("id", value: userId.uuidString)
            .execute()
    }

    /// Saves listener onboarding data (age, country, city) to the users table for analytics.
    func updateListenerProfile(userId: UUID, age: Int, country: String, city: String) async throws {
        var patch: [String: AnyEncodable] = [
            "age": AnyEncodable(age),
            "country": AnyEncodable(country)
        ]
        if !city.isEmpty {
            patch["city"] = AnyEncodable(city)
        }
        try await client
            .from("users")
            .update(patch)
            .eq("id", value: userId.uuidString)
            .execute()
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Author Operations
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    func createAuthor(_ author: Author) async throws -> Author {
        let genresJSON = try JSONEncoder().encode(author.genres)

        // Do not force status columns here; DB defaults/check constraints are the source of truth.
        // This prevents client enum drift from breaking author creation.
        let authorData: [String: AnyEncodable] = [
            "id": AnyEncodable(author.id.uuidString),
            "user_id": AnyEncodable(author.userId.uuidString),
            "pen_name": AnyEncodable(author.penName),
            "bio": AnyEncodable(author.bio),
            "genres": AnyEncodable(String(data: genresJSON, encoding: .utf8) ?? "[]"),
            "rating": AnyEncodable(author.rating),
            "member_since": AnyEncodable(ISO8601DateFormatter().string(from: author.memberSince)),
            "follower_count": AnyEncodable(author.followerCount),
            "following_count": AnyEncodable(author.followingCount)
        ]

        try await client
            .from("authors")
            .insert(authorData)
            .execute()

        return author
    }

    func createAuthor(userId: UUID, penName: String, bio: String?, genres: [AuthorGenre]) async throws -> Author {
        try await createAuthor(Author(userId: userId, penName: penName, bio: bio, genres: genres))
    }

    func getAuthor(byUserId userId: UUID) async throws -> Author? {
        let response: [Author] = try await client
            .from("authors")
            .select()
            .eq("user_id", value: userId.uuidString)
            .execute()
            .value

        return response.first
    }
    
    func getAuthors(byUserId userId: UUID) async throws -> [Author] {
        let response: [Author] = try await client
            .from("authors")
            .select()
            .eq("user_id", value: userId.uuidString)
            .execute()
            .value
        
        return response
    }

    func getAuthor(byId authorId: UUID) async throws -> Author? {
        let response: [Author] = try await client
            .from("authors")
            .select()
            .eq("id", value: authorId.uuidString)
            .execute()
            .value

        return response.first
    }

    func getAllAuthors() async throws -> [Author] {
        let response: [Author] = try await client
            .from("authors")
            .select()
            .execute()
            .value

        return response
    }

    func updateAuthor(_ author: Author) async throws {
        let genresJSON = try JSONEncoder().encode(author.genres)

        // Keep generic profile updates schema-safe; status transitions should be done
        // through dedicated verification/voice workflows.
        let authorData: [String: AnyEncodable] = [
            "pen_name": AnyEncodable(author.penName),
            "bio": AnyEncodable(author.bio),
            "genres": AnyEncodable(String(data: genresJSON, encoding: .utf8) ?? "[]"),
            "rating": AnyEncodable(author.rating),
            "profile_image_url": AnyEncodable(author.profileImageURL),
            "follower_count": AnyEncodable(author.followerCount),
            "following_count": AnyEncodable(author.followingCount),
            "voice_sample_path": AnyEncodable(author.voiceSamplePath)
        ]

        try await client
            .from("authors")
            .update(authorData)
            .eq("id", value: author.id.uuidString)
            .execute()
    }

    func updateAuthorVerificationStatus(authorId: UUID, status: AuthorVerificationStatus) async throws {
        let fullPayload: [String: AnyEncodable] = [
            "verification_status": AnyEncodable(status.databaseValue),
            "updated_at": AnyEncodable(ISO8601DateFormatter().string(from: Date()))
        ]

        do {
            try await client
                .from("authors")
                .update(fullPayload)
                .eq("id", value: authorId.uuidString)
                .execute()
        } catch {
            // Some deployed schemas do not include authors.updated_at.
            let normalized = error.localizedDescription.lowercased()
            guard normalized.contains("updated_at") else { throw error }

            let statusOnlyPayload: [String: AnyEncodable] = [
                "verification_status": AnyEncodable(status.databaseValue)
            ]

            try await client
                .from("authors")
                .update(statusOnlyPayload)
                .eq("id", value: authorId.uuidString)
                .execute()
        }
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Book Operations
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    func createBook(_ book: Book) async throws {
        let chaptersJSON = try JSONEncoder().encode(book.chapters)

        let bookData: [String: AnyEncodable] = [
            "id": AnyEncodable(book.id.uuidString),
            "author_id": AnyEncodable(book.authorId.uuidString),
            "title": AnyEncodable(book.title),
            "description": AnyEncodable(book.description),
            "genre": AnyEncodable(book.genre.rawValue),
            "status": AnyEncodable(book.status.databaseValue),
            "cover_image_url": AnyEncodable(book.coverImageURL),
            "word_count": AnyEncodable(book.wordCount),
            "created_at": AnyEncodable(ISO8601DateFormatter().string(from: book.createdAt)),
            "updated_at": AnyEncodable(ISO8601DateFormatter().string(from: book.updatedAt)),
            "progress": AnyEncodable(book.progress),
            "total_plays": AnyEncodable(book.totalPlays),
            "total_listeners": AnyEncodable(book.totalListeners),
            "average_rating": AnyEncodable(book.averageRating),
            "cover_image_path": AnyEncodable(book.coverImagePath),
            "manuscript_path": AnyEncodable(book.manuscriptPath),
            "audiobook_path": AnyEncodable(book.audiobookPath),
            "processing_job_id": AnyEncodable(book.processingJobId),
            "awaiting_verification": AnyEncodable(book.awaitingVerification),
            "verification_id": AnyEncodable(book.verificationId?.uuidString),
            "rejection_reason": AnyEncodable(book.rejectionReason),
            "chapters": AnyEncodable(String(data: chaptersJSON, encoding: .utf8) ?? "[]")
        ]

        try await client
            .from("books")
            .insert(bookData)
            .execute()
    }

    func getBooks(forAuthorId authorId: UUID) async throws -> [Book] {
        let response: [Book] = try await client
            .from("books")
            .select()
            .eq("author_id", value: authorId.uuidString)
            .execute()
            .value

        return hydratedAuthorBooks(response)
    }

    func getBook(byId bookId: UUID) async throws -> Book? {
        let response: [Book] = try await client
            .from("books")
            .select()
            .eq("id", value: bookId.uuidString)
            .execute()
            .value

        return hydratedAuthorBook(response.first)
    }

    private func hydratedAuthorBooks(_ books: [Book]) -> [Book] {
        books.compactMap { hydratedAuthorBook($0) }
    }

    private func hydratedAuthorBook(_ book: Book?) -> Book? {
        guard var hydratedBook = book else { return nil }

        if let resolvedCoverURL = resolvedCoverImageURL(
            coverImageURL: hydratedBook.coverImageURL,
            coverImagePath: hydratedBook.coverImagePath,
            bookId: hydratedBook.id
        ) {
            hydratedBook.coverImageURL = resolvedCoverURL
        }

        return hydratedBook
    }

    private func resolvedCoverImageURL(coverImageURL: String?, coverImagePath: String?, bookId: UUID) -> String? {
        var pathCandidates: [String] = []
        let trimmedCoverURL = coverImageURL?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !trimmedCoverURL.isEmpty {
            pathCandidates.append(trimmedCoverURL)
        }
        if let coverImagePath {
            let trimmedPath = coverImagePath.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedPath.isEmpty {
                pathCandidates.append(trimmedPath)
            }
        }
        pathCandidates.append("covers/\(bookId.uuidString).jpg")

        for candidate in pathCandidates {
            guard !candidate.isEmpty else { continue }

            if let candidateURL = URL(string: candidate),
               let scheme = candidateURL.scheme?.lowercased(),
               scheme == "http" || scheme == "https" {
                return candidate
            }

            let normalizedCandidate = candidate.hasPrefix("/") ? String(candidate.dropFirst()) : candidate
            var storagePathsToTry: [String] = normalizedCandidate.hasPrefix("covers/")
                ? [normalizedCandidate]
                : [normalizedCandidate, "covers/\(normalizedCandidate)"]

            if normalizedCandidate.hasPrefix("Images/") || normalizedCandidate.hasPrefix("/Images/") {
                let filename = URL(fileURLWithPath: normalizedCandidate).lastPathComponent
                if !filename.isEmpty {
                    storagePathsToTry.append(filename)
                    storagePathsToTry.append("covers/\(filename)")
                }
            }

            if let extractedBookId = extractedUUID(from: normalizedCandidate) {
                let uuid = extractedBookId.uuidString
                storagePathsToTry.append("\(uuid).jpg")
                storagePathsToTry.append("covers/\(uuid).jpg")
                storagePathsToTry.append("Book_Cover_\(uuid).jpg")
                storagePathsToTry.append("covers/Book_Cover_\(uuid).jpg")
            }

            for storagePath in storagePathsToTry {
                for candidatePath in storagePathVariantsForBucket(storagePath, bucket: "covers") {
                    if let publicURL = try? SupabaseManager.shared.getPublicURL(bucket: "covers", path: candidatePath) {
                        return publicURL
                    }
                }
            }
        }

        return nil
    }

    private func normalizedStoragePathForBucket(_ rawPath: String, bucket: String) -> String? {
        var path = rawPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !path.isEmpty else { return nil }

        if let queryIndex = path.firstIndex(of: "?") {
            path = String(path[..<queryIndex])
        }

        if let fragmentIndex = path.firstIndex(of: "#") {
            path = String(path[..<fragmentIndex])
        }

        if let decoded = path.removingPercentEncoding {
            path = decoded
        }

        while path.hasPrefix("/") {
            path.removeFirst()
        }

        if path.hasPrefix("\(bucket)/") {
            path.removeFirst(bucket.count + 1)
        }

        return path.isEmpty ? nil : path
    }

    private func storagePathVariantsForBucket(_ rawPath: String, bucket: String) -> [String] {
        var path = rawPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !path.isEmpty else { return [] }

        if let queryIndex = path.firstIndex(of: "?") {
            path = String(path[..<queryIndex])
        }
        if let fragmentIndex = path.firstIndex(of: "#") {
            path = String(path[..<fragmentIndex])
        }
        if let decoded = path.removingPercentEncoding {
            path = decoded
        }
        while path.hasPrefix("/") {
            path.removeFirst()
        }
        guard !path.isEmpty else { return [] }

        var variants: [String] = []

        func appendVariant(_ value: String) {
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            if !variants.contains(trimmed) {
                variants.append(trimmed)
            }
        }

        appendVariant(path)
        if path.hasPrefix("\(bucket)/") {
            appendVariant(String(path.dropFirst(bucket.count + 1)))
        } else {
            appendVariant("\(bucket)/\(path)")
        }

        return variants
    }

    private func extractedUUID(from source: String) -> UUID? {
        let pattern = "[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let nsSource = source as NSString
        let range = NSRange(location: 0, length: nsSource.length)
        guard let match = regex.firstMatch(in: source, options: [], range: range) else { return nil }
        let uuidString = nsSource.substring(with: match.range)
        return UUID(uuidString: uuidString)
    }

    func updateBook(_ book: Book) async throws {
        let chaptersJSON = try JSONEncoder().encode(book.chapters)

        let bookData: [String: AnyEncodable] = [
            "author_id": AnyEncodable(book.authorId.uuidString),
            "title": AnyEncodable(book.title),
            "description": AnyEncodable(book.description),
            "genre": AnyEncodable(book.genre.rawValue),
            "status": AnyEncodable(book.status.databaseValue),
            "cover_image_url": AnyEncodable(book.coverImageURL),
            "cover_image_path": AnyEncodable(book.coverImagePath),
            "manuscript_path": AnyEncodable(book.manuscriptPath),
            "word_count": AnyEncodable(book.wordCount),
            "updated_at": AnyEncodable(ISO8601DateFormatter().string(from: Date())),
            "progress": AnyEncodable(book.progress),
            "published_date": AnyEncodable(book.publishedDate.map { ISO8601DateFormatter().string(from: $0) }),
            "total_plays": AnyEncodable(book.totalPlays),
            "total_listeners": AnyEncodable(book.totalListeners),
            "average_rating": AnyEncodable(book.averageRating),
            "audiobook_path": AnyEncodable(book.audiobookPath),
            "processing_job_id": AnyEncodable(book.processingJobId),
            "awaiting_verification": AnyEncodable(book.awaitingVerification),
            "verification_id": AnyEncodable(book.verificationId?.uuidString),
            "rejection_reason": AnyEncodable(book.rejectionReason),
            "chapters": AnyEncodable(String(data: chaptersJSON, encoding: .utf8) ?? "[]")
        ]

        try await client
            .from("books")
            .update(bookData)
            .eq("id", value: book.id.uuidString)
            .execute()
    }

    func deleteBook(bookId: UUID, authorId: UUID? = nil, titleHint: String? = nil) async throws {
        let bookIdValue = bookId.uuidString
        draftDeleteDebugLog(
            "deleteBook start bookId=\(bookIdValue) authorId=\(authorId?.uuidString ?? "nil")"
        )

        let duplicateBookIds = await duplicateDraftBookIdsToDelete(
            for: bookId,
            authorId: authorId
        )
        var allBookIdsToDelete = Set(duplicateBookIds + [bookId])
        let fallbackTitleKey: String? = {
            let normalized = normalizedDedupeTitleKey(titleHint ?? "")
            return normalized.isEmpty ? nil : normalized
        }()
        let deletedTitleKey = await normalizedTitleKeyForBook(bookId: bookId, authorId: authorId) ?? fallbackTitleKey

        if !duplicateBookIds.isEmpty {
            draftDeleteDebugLog(
                "deleteBook duplicate cleanup scheduled rootBookId=\(bookIdValue) duplicateCount=\(duplicateBookIds.count)"
            )
        }

        // Requested book delete must succeed.
        try await deleteSingleBookEverywhere(bookId: bookId, authorId: authorId)

        // Duplicate cleanup is best-effort so one stale sibling does not block user flow.
        for duplicateBookId in duplicateBookIds {
            do {
                try await deleteSingleBookEverywhere(bookId: duplicateBookId, authorId: authorId)
                draftDeleteDebugLog("deleteBook duplicate cleanup deleted bookId=\(duplicateBookId.uuidString)")
            } catch {
                draftDeleteDebugLog(
                    "deleteBook duplicate cleanup failed bookId=\(duplicateBookId.uuidString) error=\(error.localizedDescription)"
                )
            }
        }

        if let authorId, let deletedTitleKey {
            let siblingDeletedBookIds = await cleanupSiblingDraftBooksByTitle(
                authorId: authorId,
                deletedTitleKey: deletedTitleKey,
                excluding: allBookIdsToDelete
            )
            allBookIdsToDelete.formUnion(siblingDeletedBookIds)
        }

        if let authorId {
            await cleanupVerificationArtifactsForDeletedBooks(
                authorId: authorId,
                deletedBookIds: allBookIdsToDelete,
                deletedTitleKey: deletedTitleKey
            )
        }

        draftDeleteDebugLog(
            "deleteBook completed bookId=\(bookIdValue) duplicateCleanupCount=\(duplicateBookIds.count)"
        )
    }

    private func deleteSingleBookEverywhere(bookId: UUID, authorId: UUID?) async throws {
        let bookIdValue = bookId.uuidString

        // Best-effort dependency cleanup. Different environments may have
        // extra FK relationships (generation jobs, published rows, etc.).
        let publishedBookIds = await getPublishedBookIds(forBookId: bookId)
        if !publishedBookIds.isEmpty {
            draftDeleteDebugLog("deleteBook found published rows bookId=\(bookIdValue) publishedCount=\(publishedBookIds.count)")
            await withTaskGroup(of: Void.self) { group in
                for publishedBookId in publishedBookIds {
                    group.addTask { [weak self] in
                        guard let self else { return }
                        await self.cleanupPublishedBookDependencies(publishedBookId: publishedBookId)
                    }
                }
            }
        }

        let detachBookPayload: [String: AnyEncodable] = [
            "book_id": AnyEncodable(Optional<String>.none)
        ]

        await withTaskGroup(of: Void.self) { group in
            // Remove analytics rows that directly reference the author-side book row.
            group.addTask { [weak self] in
                guard let self else { return }
                do {
                    try await self.client
                        .from("analytics_events")
                        .delete()
                        .eq("book_id", value: bookIdValue)
                        .execute()
                    draftDeleteDebugLog("deleteBook cleanup analytics_events(book_id) ok bookId=\(bookIdValue)")
                } catch {
                    draftDeleteDebugLog("deleteBook cleanup analytics_events(book_id) failed bookId=\(bookIdValue) error=\(error.localizedDescription)")
                }
            }

            group.addTask { [weak self] in
                guard let self else { return }
                do {
                    try await self.client
                        .from("author_notifications")
                        .delete()
                        .eq("related_book_id", value: bookIdValue)
                        .execute()
                    draftDeleteDebugLog("deleteBook cleanup author_notifications(related_book_id) ok bookId=\(bookIdValue)")
                } catch {
                    draftDeleteDebugLog("deleteBook cleanup author_notifications(related_book_id) failed bookId=\(bookIdValue) error=\(error.localizedDescription)")
                }
            }

            group.addTask { [weak self] in
                guard let self else { return }
                do {
                    try await self.client
                        .from("chapters")
                        .delete()
                        .eq("book_id", value: bookIdValue)
                        .execute()
                    draftDeleteDebugLog("deleteBook cleanup chapters ok bookId=\(bookIdValue)")
                } catch {
                    draftDeleteDebugLog("deleteBook cleanup chapters failed bookId=\(bookIdValue) error=\(error.localizedDescription)")
                }
            }

            group.addTask { [weak self] in
                guard let self else { return }
                do {
                    try await self.client
                        .from("generation_jobs")
                        .delete()
                        .eq("book_id", value: bookIdValue)
                        .execute()
                    draftDeleteDebugLog("deleteBook cleanup generation_jobs ok bookId=\(bookIdValue)")
                } catch {
                    draftDeleteDebugLog("deleteBook cleanup generation_jobs failed bookId=\(bookIdValue) error=\(error.localizedDescription)")
                }
            }

            group.addTask { [weak self] in
                guard let self else { return }
                do {
                    try await self.client
                        .from("author_verifications")
                        .update(detachBookPayload)
                        .eq("book_id", value: bookIdValue)
                        .execute()
                    draftDeleteDebugLog("deleteBook detach author_verifications ok bookId=\(bookIdValue)")
                } catch {
                    draftDeleteDebugLog("deleteBook detach author_verifications failed bookId=\(bookIdValue) error=\(error.localizedDescription)")
                }
            }
        }

        do {
            try await client
                .from("published_books")
                .delete()
                .eq("book_id", value: bookIdValue)
                .execute()
            draftDeleteDebugLog("deleteBook cleanup published_books ok bookId=\(bookIdValue)")
        } catch {
            let message = error.localizedDescription.lowercased()
            if message.contains("analytics_events_published_book_id_fkey") || message.contains("analytics_events") {
                draftDeleteDebugLog("deleteBook cleanup published_books retrying after dependency sweep bookId=\(bookIdValue)")
                for publishedBookId in publishedBookIds {
                    await cleanupPublishedBookDependencies(publishedBookId: publishedBookId)
                }
                do {
                    try await client
                        .from("published_books")
                        .delete()
                        .eq("book_id", value: bookIdValue)
                        .execute()
                    draftDeleteDebugLog("deleteBook cleanup published_books retry ok bookId=\(bookIdValue)")
                } catch {
                    draftDeleteDebugLog("deleteBook cleanup published_books retry failed bookId=\(bookIdValue) error=\(error.localizedDescription)")
                }
            } else {
                draftDeleteDebugLog("deleteBook cleanup published_books failed bookId=\(bookIdValue) error=\(error.localizedDescription)")
            }
        }

        if let authorId {
            draftDeleteDebugLog("deleteBook hard delete by id+author bookId=\(bookIdValue) authorId=\(authorId.uuidString)")
            try await client
                .from("books")
                .delete()
                .eq("id", value: bookIdValue)
                .eq("author_id", value: authorId.uuidString)
                .execute()
        } else {
            draftDeleteDebugLog("deleteBook hard delete by id only bookId=\(bookIdValue)")
            try await client
                .from("books")
                .delete()
                .eq("id", value: bookIdValue)
                .execute()
        }
    }

    private struct PublishedBookIDRow: Codable {
        let id: UUID
    }

    private func getPublishedBookIds(forBookId bookId: UUID) async -> [UUID] {
        let rows: [PublishedBookIDRow] = (try? await client
            .from("published_books")
            .select("id")
            .eq("book_id", value: bookId.uuidString)
            .execute()
            .value) ?? []

        return rows.map(\.id)
    }

    private func cleanupPublishedBookDependencies(publishedBookId: UUID) async {
        let publishedBookIdValue = publishedBookId.uuidString

        await withTaskGroup(of: Void.self) { group in
            group.addTask { [weak self] in
                guard let self else { return }
                do {
                    try await self.client
                        .from("reviews")
                        .delete()
                        .eq("published_book_id", value: publishedBookIdValue)
                        .execute()
                    draftDeleteDebugLog("deleteBook cleanup reviews ok publishedBookId=\(publishedBookIdValue)")
                } catch {
                    draftDeleteDebugLog("deleteBook cleanup reviews failed publishedBookId=\(publishedBookIdValue) error=\(error.localizedDescription)")
                }
            }

            group.addTask { [weak self] in
                guard let self else { return }
                do {
                    try await self.client
                        .from("bookmarks")
                        .delete()
                        .eq("published_book_id", value: publishedBookIdValue)
                        .execute()
                    draftDeleteDebugLog("deleteBook cleanup bookmarks ok publishedBookId=\(publishedBookIdValue)")
                } catch {
                    draftDeleteDebugLog("deleteBook cleanup bookmarks failed publishedBookId=\(publishedBookIdValue) error=\(error.localizedDescription)")
                }
            }

            group.addTask { [weak self] in
                guard let self else { return }
                do {
                    try await self.client
                        .from("library_items")
                        .delete()
                        .eq("published_book_id", value: publishedBookIdValue)
                        .execute()
                    draftDeleteDebugLog("deleteBook cleanup library_items ok publishedBookId=\(publishedBookIdValue)")
                } catch {
                    draftDeleteDebugLog("deleteBook cleanup library_items failed publishedBookId=\(publishedBookIdValue) error=\(error.localizedDescription)")
                }
            }
        }

        // Keep this last: downstream delete triggers on reviews/bookmarks/library
        // can create fresh analytics rows that would otherwise re-block FK deletion.
        do {
            try await client
                .from("analytics_events")
                .delete()
                .eq("published_book_id", value: publishedBookIdValue)
                .execute()
            draftDeleteDebugLog("deleteBook cleanup analytics_events(published_book_id) ok publishedBookId=\(publishedBookIdValue)")
        } catch {
            draftDeleteDebugLog("deleteBook cleanup analytics_events(published_book_id) failed publishedBookId=\(publishedBookIdValue) error=\(error.localizedDescription)")
        }
    }

    private func duplicateDraftBookIdsToDelete(for bookId: UUID, authorId: UUID?) async -> [UUID] {
        guard let authorId else { return [] }

        let allBooks = (try? await getBooks(forAuthorId: authorId)) ?? []
        guard let targetBook = allBooks.first(where: { $0.id == bookId }) else {
            return []
        }
        guard targetBook.status != .published else { return [] }
        let targetTitleKey = normalizedDedupeTitleKey(targetBook.title)
        guard !targetTitleKey.isEmpty else { return [] }

        let targetDisplayKey = dedupeDisplayKey(for: targetBook)

        return allBooks
            .filter { candidate in
                guard candidate.id != bookId else { return false }
                guard candidate.status != .published else { return false }
                let candidateTitleKey = normalizedDedupeTitleKey(candidate.title)
                guard !candidateTitleKey.isEmpty else { return false }

                // Primary rule: exact display key (normalized title + genre).
                if dedupeDisplayKey(for: candidate) == targetDisplayKey {
                    return true
                }

                // Fallback: same normalized title even if legacy rows drifted genre casing/value.
                return candidateTitleKey == targetTitleKey
            }
            .map(\.id)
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

    private func normalizedTitleKeyForBook(bookId: UUID, authorId: UUID?) async -> String? {
        guard let authorId else { return nil }
        let allBooks = (try? await getBooks(forAuthorId: authorId)) ?? []
        guard let targetBook = allBooks.first(where: { $0.id == bookId }) else { return nil }
        let normalized = normalizedDedupeTitleKey(targetBook.title)
        return normalized.isEmpty ? nil : normalized
    }

    private func cleanupVerificationArtifactsForDeletedBooks(
        authorId: UUID,
        deletedBookIds: Set<UUID>,
        deletedTitleKey: String?
    ) async {
        let requests = (try? await getVerificationRequests(forAuthorId: authorId)) ?? []
        guard !requests.isEmpty else { return }

        let requestIdsToDelete = Set(requests.compactMap { request -> UUID? in
            if let linkedBookId = request.bookId, deletedBookIds.contains(linkedBookId) {
                return request.id
            }

            guard request.bookId == nil else { return nil }
            guard let deletedTitleKey, !deletedTitleKey.isEmpty else { return nil }
            let requestTitleKey = normalizedDedupeTitleKey(request.bookTitle)
            return requestTitleKey == deletedTitleKey ? request.id : nil
        })

        guard !requestIdsToDelete.isEmpty else { return }
        draftDeleteDebugLog("deleteBook verification cascade count=\(requestIdsToDelete.count)")

        await withTaskGroup(of: Void.self) { group in
            for requestId in requestIdsToDelete {
                group.addTask { [weak self] in
                    guard let self else { return }
                    await self.deleteVerificationCascade(requestId: requestId)
                }
            }
        }
    }

    private func cleanupSiblingDraftBooksByTitle(
        authorId: UUID,
        deletedTitleKey: String,
        excluding excludedBookIds: Set<UUID>
    ) async -> Set<UUID> {
        guard !deletedTitleKey.isEmpty else { return [] }

        let allBooks = (try? await getBooks(forAuthorId: authorId)) ?? []
        let siblingsToDelete = allBooks.filter { candidate in
            guard !excludedBookIds.contains(candidate.id) else { return false }
            guard candidate.status != .published else { return false }
            return normalizedDedupeTitleKey(candidate.title) == deletedTitleKey
        }

        guard !siblingsToDelete.isEmpty else { return [] }

        draftDeleteDebugLog(
            "deleteBook sibling title cleanup scheduled titleKey=\(deletedTitleKey) count=\(siblingsToDelete.count)"
        )

        var deletedSiblingIds: Set<UUID> = []
        for sibling in siblingsToDelete {
            do {
                try await deleteSingleBookEverywhere(bookId: sibling.id, authorId: authorId)
                deletedSiblingIds.insert(sibling.id)
                draftDeleteDebugLog("deleteBook sibling title cleanup deleted bookId=\(sibling.id.uuidString)")
            } catch {
                draftDeleteDebugLog(
                    "deleteBook sibling title cleanup failed bookId=\(sibling.id.uuidString) error=\(error.localizedDescription)"
                )
            }
        }

        return deletedSiblingIds
    }

    private func deleteVerificationCascade(requestId: UUID) async {
        let requestIdValue = requestId.uuidString

        // Clear book references first in case schema enforces FK constraints.
        let detachBooksPayload: [String: AnyEncodable] = [
            "verification_id": AnyEncodable(Optional<String>.none),
            "awaiting_verification": AnyEncodable(false)
        ]
        do {
            try await client
                .from("books")
                .update(detachBooksPayload)
                .eq("verification_id", value: requestIdValue)
                .execute()
            draftDeleteDebugLog("deleteBook verification cascade detach books ok requestId=\(requestIdValue)")
        } catch {
            draftDeleteDebugLog("deleteBook verification cascade detach books failed requestId=\(requestIdValue) error=\(error.localizedDescription)")
        }

        await withTaskGroup(of: Void.self) { group in
            group.addTask { [weak self] in
                guard let self else { return }
                do {
                    try await self.client
                        .from("admin_reviews")
                        .delete()
                        .eq("verification_id", value: requestIdValue)
                        .execute()
                    draftDeleteDebugLog("deleteBook verification cascade admin_reviews ok requestId=\(requestIdValue)")
                } catch {
                    draftDeleteDebugLog("deleteBook verification cascade admin_reviews failed requestId=\(requestIdValue) error=\(error.localizedDescription)")
                }
            }

            group.addTask { [weak self] in
                guard let self else { return }
                do {
                    try await self.client
                        .from("ai_analysis_results")
                        .delete()
                        .eq("verification_id", value: requestIdValue)
                        .execute()
                    draftDeleteDebugLog("deleteBook verification cascade ai_analysis_results ok requestId=\(requestIdValue)")
                } catch {
                    draftDeleteDebugLog("deleteBook verification cascade ai_analysis_results failed requestId=\(requestIdValue) error=\(error.localizedDescription)")
                }
            }

            group.addTask { [weak self] in
                guard let self else { return }
                do {
                    try await self.client
                        .from("verification_documents")
                        .delete()
                        .eq("verification_id", value: requestIdValue)
                        .execute()
                    draftDeleteDebugLog("deleteBook verification cascade verification_documents ok requestId=\(requestIdValue)")
                } catch {
                    draftDeleteDebugLog("deleteBook verification cascade verification_documents failed requestId=\(requestIdValue) error=\(error.localizedDescription)")
                }
            }

            group.addTask { [weak self] in
                guard let self else { return }
                do {
                    try await self.client
                        .from("author_notifications")
                        .delete()
                        .eq("related_verification_id", value: requestIdValue)
                        .execute()
                    draftDeleteDebugLog("deleteBook verification cascade author_notifications ok requestId=\(requestIdValue)")
                } catch {
                    draftDeleteDebugLog("deleteBook verification cascade author_notifications failed requestId=\(requestIdValue) error=\(error.localizedDescription)")
                }
            }
        }

        do {
            try await client
                .from("author_verifications")
                .delete()
                .eq("id", value: requestIdValue)
                .execute()
            draftDeleteDebugLog("deleteBook verification cascade author_verifications ok requestId=\(requestIdValue)")
        } catch {
            draftDeleteDebugLog("deleteBook verification cascade author_verifications failed requestId=\(requestIdValue) error=\(error.localizedDescription)")
        }
    }

    /// Admin cleanup utility: removes an author and all related verification rows.
    /// Uses best-effort deletes in dependency order to handle partially migrated schemas.
    func deleteAuthorCascade(authorId: UUID) async throws {
        let authorIdValue = authorId.uuidString

        let verificationRows: [SupabaseVerificationRequest] = (try? await client
            .from("author_verifications")
            .select()
            .eq("author_id", value: authorIdValue)
            .execute()
            .value) ?? []

        for request in verificationRows {
            let requestId = request.id.uuidString
            _ = try? await client
                .from("admin_reviews")
                .delete()
                .eq("verification_id", value: requestId)
                .execute()

            _ = try? await client
                .from("ai_analysis_results")
                .delete()
                .eq("verification_id", value: requestId)
                .execute()

            _ = try? await client
                .from("verification_documents")
                .delete()
                .eq("verification_id", value: requestId)
                .execute()
        }

        _ = try? await client
            .from("author_notifications")
            .delete()
            .eq("author_id", value: authorIdValue)
            .execute()

        _ = try? await client
            .from("author_verifications")
            .delete()
            .eq("author_id", value: authorIdValue)
            .execute()

        _ = try? await client
            .from("books")
            .delete()
            .eq("author_id", value: authorIdValue)
            .execute()

        try await client
            .from("authors")
            .delete()
            .eq("id", value: authorIdValue)
            .execute()
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Published Books
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    func getPublishedBooks() async throws -> [SupabasePublishedBook] {
        let response: [SupabasePublishedBook] = try await client
            .from("published_books")
            .select()
            .execute()
            .value

        return await hydratedPublishedBooks(response)
    }

    func getPublishedBooks(byAuthorId authorId: UUID) async throws -> [SupabasePublishedBook] {
        let response: [SupabasePublishedBook] = try await client
            .from("published_books")
            .select()
            .eq("author_id", value: authorId.uuidString)
            .execute()
            .value
        return await hydratedPublishedBooks(response)
    }

    func getPublishedBook(byId id: UUID) async throws -> SupabasePublishedBook? {
        let response: [SupabasePublishedBook] = try await client
            .from("published_books")
            .select()
            .eq("id", value: id.uuidString)
            .execute()
            .value

        return await hydratedPublishedBooks(response).first
    }

    func getPublishedBook(byBookId bookId: UUID) async throws -> SupabasePublishedBook? {
        let response: [SupabasePublishedBook] = try await client
            .from("published_books")
            .select()
            .eq("book_id", value: bookId.uuidString)
            .execute()
            .value

        return await hydratedPublishedBooks(response).first
    }

    private func hydratedPublishedBooks(_ books: [SupabasePublishedBook]) async -> [SupabasePublishedBook] {
        guard !books.isEmpty else { return books }

        var hydratedBooks = books
        var authorNameCache: [UUID: String] = [:]

        for index in hydratedBooks.indices {
            let authorId = hydratedBooks[index].authorId

            if let cachedName = authorNameCache[authorId] {
                hydratedBooks[index].authorName = cachedName
            } else {
                let resolvedName = await resolveAuthorDisplayName(
                    forAuthorId: authorId,
                    fallback: hydratedBooks[index].authorName
                )
                authorNameCache[authorId] = resolvedName
                hydratedBooks[index].authorName = resolvedName
            }

            if let resolvedCoverURL = resolvedPublishedCoverImageURL(
                coverImageURL: hydratedBooks[index].coverImageURL,
                bookId: hydratedBooks[index].bookId
            ) {
                hydratedBooks[index].coverImageURL = resolvedCoverURL
            }
        }

        return hydratedBooks
    }

    private func resolvedPublishedCoverImageURL(coverImageURL: String?, bookId: UUID) -> String? {
        var pathCandidates: [String] = []
        let trimmedCoverURL = coverImageURL?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !trimmedCoverURL.isEmpty {
            pathCandidates.append(trimmedCoverURL)
        }
        pathCandidates.append("covers/\(bookId.uuidString).jpg")
        pathCandidates.append("\(bookId.uuidString).jpg")

        for candidate in pathCandidates {
            guard !candidate.isEmpty else { continue }

            if let candidateURL = URL(string: candidate),
               let scheme = candidateURL.scheme?.lowercased(),
               scheme == "http" || scheme == "https" {
                return candidate
            }

            let normalizedCandidate = candidate.hasPrefix("/") ? String(candidate.dropFirst()) : candidate
            var storagePathsToTry: [String] = normalizedCandidate.hasPrefix("covers/")
                ? [normalizedCandidate]
                : [normalizedCandidate, "covers/\(normalizedCandidate)"]

            if normalizedCandidate.hasPrefix("Images/") || normalizedCandidate.hasPrefix("/Images/") {
                let filename = URL(fileURLWithPath: normalizedCandidate).lastPathComponent
                if !filename.isEmpty {
                    storagePathsToTry.append(filename)
                    storagePathsToTry.append("covers/\(filename)")
                }
            }

            if let extractedBookId = extractedUUID(from: normalizedCandidate) {
                let uuid = extractedBookId.uuidString
                storagePathsToTry.append("\(uuid).jpg")
                storagePathsToTry.append("covers/\(uuid).jpg")
                storagePathsToTry.append("Book_Cover_\(uuid).jpg")
                storagePathsToTry.append("covers/Book_Cover_\(uuid).jpg")
            }

            for storagePath in storagePathsToTry {
                for candidatePath in storagePathVariantsForBucket(storagePath, bucket: "covers") {
                    if let publicURL = try? SupabaseManager.shared.getPublicURL(bucket: "covers", path: candidatePath) {
                        return publicURL
                    }
                }
            }
        }

        return nil
    }

    private func resolveAuthorDisplayName(forAuthorId authorId: UUID, fallback: String?) async -> String {
        if let author = try? await getAuthor(byId: authorId) {
            let penName = author.penName.trimmingCharacters(in: .whitespacesAndNewlines)
            if !penName.isEmpty {
                return penName
            }

            if let user = try? await getUser(byId: author.userId) {
                let fullName = user.fullName.trimmingCharacters(in: .whitespacesAndNewlines)
                if !fullName.isEmpty {
                    return fullName
                }
            }
        }

        let fallbackName = fallback?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return fallbackName.isEmpty ? "Unknown Author" : fallbackName
    }

    func publishBook(_ publishedBook: SupabasePublishedBook) async throws {
        let chaptersJSON = try JSONEncoder().encode(publishedBook.chapters)

        let bookData: [String: AnyEncodable] = [
            "id": AnyEncodable(publishedBook.id.uuidString),
            "book_id": AnyEncodable(publishedBook.bookId.uuidString),
            "author_id": AnyEncodable(publishedBook.authorId.uuidString),
            "title": AnyEncodable(publishedBook.title),
            "description": AnyEncodable(publishedBook.bookDescription),
            "genre": AnyEncodable(publishedBook.genre),
            "cover_image_url": AnyEncodable(publishedBook.coverImageURL),
            "audio_file_url": AnyEncodable(publishedBook.audioFileURL),
            "total_duration": AnyEncodable(publishedBook.totalDuration),
            "chapter_count": AnyEncodable(publishedBook.chapterCount),
            "chapters": AnyEncodable(String(data: chaptersJSON, encoding: .utf8) ?? "[]"),
            "author_name": AnyEncodable(publishedBook.authorName),
            "author_profile_image_url": AnyEncodable(publishedBook.authorProfileImageURL),
            "published_date": AnyEncodable(ISO8601DateFormatter().string(from: publishedBook.publishedDate)),
            "average_rating": AnyEncodable(publishedBook.averageRating),
            "total_ratings": AnyEncodable(publishedBook.totalRatings),
            "total_listeners": AnyEncodable(publishedBook.totalListeners),
            "total_plays": AnyEncodable(publishedBook.totalPlays),
            "total_views": AnyEncodable(publishedBook.totalViews),
            "word_count": AnyEncodable(publishedBook.wordCount)
        ]

        try await client
            .from("published_books")
            .insert(bookData)
            .execute()
    }

    func updatePublishedBook(_ book: SupabasePublishedBook) async throws {
        let data: [String: AnyEncodable] = [
            "average_rating": AnyEncodable(book.averageRating),
            "total_ratings": AnyEncodable(book.totalRatings),
            "total_listeners": AnyEncodable(book.totalListeners),
            "total_plays": AnyEncodable(book.totalPlays),
            "total_views": AnyEncodable(book.totalViews)
        ]

        try await client
            .from("published_books")
            .update(data)
            .eq("id", value: book.id.uuidString)
            .execute()
    }

    /// Delete a published book row (hard delete - removes completely)
    func deletePublishedBook(bookId: UUID) async throws {
        let publishedBookIds = await getPublishedBookIds(forBookId: bookId)
        for publishedBookId in publishedBookIds {
            await cleanupPublishedBookDependencies(publishedBookId: publishedBookId)
        }

        try await client
            .from("published_books")
            .delete()
            .eq("book_id", value: bookId.uuidString)
            .execute()
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Listener Operations
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    func createListener(userId: UUID) async throws -> Listener {
        let listener = Listener(userId: userId)

        let prefsJSON = try JSONEncoder().encode(listener.preferences)
        let statsJSON = try JSONEncoder().encode(listener.stats)

        let listenerData: [String: AnyEncodable] = [
            "id": AnyEncodable(listener.id.uuidString),
            "user_id": AnyEncodable(userId.uuidString),
            "preferences": AnyEncodable(String(data: prefsJSON, encoding: .utf8) ?? "{}"),
            "stats": AnyEncodable(String(data: statsJSON, encoding: .utf8) ?? "{}"),
            "member_since": AnyEncodable(ISO8601DateFormatter().string(from: listener.memberSince))
        ]

        try await client
            .from("listeners")
            .insert(listenerData)
            .execute()

        return listener
    }

    func getListener(byUserId userId: UUID) async throws -> Listener? {
        let response: [Listener] = try await client
            .from("listeners")
            .select()
            .eq("user_id", value: userId.uuidString)
            .execute()
            .value

        return response.first
    }

    func getListener(byId listenerId: UUID) async throws -> Listener? {
        let response: [Listener] = try await client
            .from("listeners")
            .select()
            .eq("id", value: listenerId.uuidString)
            .execute()
            .value

        return response.first
    }

    func updateListener(_ listener: Listener) async throws {
        let prefsJSON = try JSONEncoder().encode(listener.preferences)
        let statsJSON = try JSONEncoder().encode(listener.stats)
        let achievementsJSON = try JSONEncoder().encode(listener.achievements)
        let followingJSON = try JSONEncoder().encode(listener.followingAuthors)

        let listenerData: [String: AnyEncodable] = [
            "preferences": AnyEncodable(String(data: prefsJSON, encoding: .utf8) ?? "{}"),
            "stats": AnyEncodable(String(data: statsJSON, encoding: .utf8) ?? "{}"),
            "achievements": AnyEncodable(String(data: achievementsJSON, encoding: .utf8) ?? "[]"),
            "profile_image_url": AnyEncodable(listener.profileImageURL),
            "following_authors": AnyEncodable(String(data: followingJSON, encoding: .utf8) ?? "[]")
        ]

        try await client
            .from("listeners")
            .update(listenerData)
            .eq("id", value: listener.id.uuidString)
            .execute()
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Library Items
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    struct SupabaseLibraryItem: Codable {
        let id: UUID
        let listenerId: UUID
        let publishedBookId: UUID
        let addedAt: Date
        var lastPlayedAt: Date?
        var playbackPosition: Double
        var currentChapter: Int
        var isCompleted: Bool
        var isDownloaded: Bool

        enum CodingKeys: String, CodingKey {
            case id
            case listenerId = "listener_id"
            case publishedBookId = "published_book_id"
            case addedAt = "added_at"
            case lastPlayedAt = "last_played_at"
            case playbackPosition = "playback_position"
            case currentChapter = "current_chapter"
            case isCompleted = "is_completed"
            case isDownloaded = "is_downloaded"
        }
    }

    func addToLibrary(listenerId: UUID, publishedBookId: UUID) async throws {
        let data: [String: AnyEncodable] = [
            "listener_id": AnyEncodable(listenerId.uuidString),
            "published_book_id": AnyEncodable(publishedBookId.uuidString)
        ]

        try await client
            .from("library_items")
            .insert(data)
            .execute()
    }

    func getLibrary(forListenerId listenerId: UUID) async throws -> [SupabaseLibraryItem] {
        let response: [SupabaseLibraryItem] = try await client
            .from("library_items")
            .select()
            .eq("listener_id", value: listenerId.uuidString)
            .order("added_at", ascending: false)
            .execute()
            .value

        return response
    }

    func updateLibraryItem(id: UUID, playbackPosition: Double, currentChapter: Int, isCompleted: Bool) async throws {
        let data: [String: AnyEncodable] = [
            "playback_position": AnyEncodable(playbackPosition),
            "current_chapter": AnyEncodable(currentChapter),
            "is_completed": AnyEncodable(isCompleted),
            "last_played_at": AnyEncodable(ISO8601DateFormatter().string(from: Date()))
        ]

        try await client
            .from("library_items")
            .update(data)
            .eq("id", value: id.uuidString)
            .execute()
    }

    func removeFromLibrary(listenerId: UUID, publishedBookId: UUID) async throws {
        try await client
            .from("library_items")
            .delete()
            .eq("listener_id", value: listenerId.uuidString)
            .eq("published_book_id", value: publishedBookId.uuidString)
            .execute()
    }

    /// Remove book from all listeners' libraries (called when author deletes book)
    func removeBookFromAllLibraries(publishedBookId: UUID) async throws {
        try await client
            .from("library_items")
            .delete()
            .eq("published_book_id", value: publishedBookId.uuidString)
            .execute()
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Analytics Events
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    func logAnalyticsEvent(
        eventType: String,
        userId: UUID? = nil,
        bookId: UUID? = nil,
        publishedBookId: UUID? = nil,
        authorId: UUID? = nil,
        metadata: [String: String]? = nil,
        durationSeconds: Double? = nil,
        countryCode: String? = nil
    ) async throws {
        var data: [String: AnyEncodable] = [
            "event_type": AnyEncodable(eventType)
        ]

        if let userId = userId { data["user_id"] = AnyEncodable(userId.uuidString) }
        if let bookId = bookId { data["book_id"] = AnyEncodable(bookId.uuidString) }
        if let publishedBookId = publishedBookId { data["published_book_id"] = AnyEncodable(publishedBookId.uuidString) }
        if let authorId = authorId { data["author_id"] = AnyEncodable(authorId.uuidString) }
        if let durationSeconds = durationSeconds { data["duration_seconds"] = AnyEncodable(durationSeconds) }
        if let countryCode = countryCode { data["country_code"] = AnyEncodable(countryCode) }
        if let metadata = metadata,
           let metadataJSON = try? JSONSerialization.data(withJSONObject: metadata),
           let metadataString = String(data: metadataJSON, encoding: .utf8) {
            data["metadata"] = AnyEncodable(metadataString)
        }

        try await client
            .from("analytics_events")
            .insert(data)
            .execute()
    }

    struct AnalyticsDailyRow: Codable {
        let id: UUID
        let authorId: UUID
        let date: String
        var plays: Int
        var uniqueListeners: Int
        var listeningMinutes: Double
        var newFollowers: Int
        var bookViews: Int
        var bookCompletions: Int
        var averageRating: Double
        var countries: [String: Int]?

        enum CodingKeys: String, CodingKey {
            case id
            case authorId = "author_id"
            case date, plays
            case uniqueListeners = "unique_listeners"
            case listeningMinutes = "listening_minutes"
            case newFollowers = "new_followers"
            case bookViews = "book_views"
            case bookCompletions = "book_completions"
            case averageRating = "average_rating"
            case countries
        }
    }

    private struct PlayHistoryAnalyticsEvent: Codable {
        let userId: String?
        let durationSeconds: Double?
        let country: String?
        let createdAt: Date?

        enum CodingKeys: String, CodingKey {
            case userId = "user_id"
            case durationSeconds = "duration_seconds"
            case country
            case createdAt = "created_at"
        }
    }

    /// Returns per-day counts of first-time listeners for the author within the selected window.
    /// A listener is counted only on their first-ever play event for that author.
    func getDailyFirstTimeListeners(authorId: UUID, days: Int) async throws -> [String: Int] {
        let calendar = Calendar.current
        let normalizedDays = max(1, days)
        let today = calendar.startOfDay(for: Date())
        let startDate = calendar.date(byAdding: .day, value: -(normalizedDays - 1), to: today) ?? today

        let events: [PlayHistoryAnalyticsEvent] = try await client
            .from("play_history")
            .select("user_id,created_at")
            .eq("author_id", value: authorId.uuidString)
            .order("created_at", ascending: true)
            .execute()
            .value

        let dateFormatter = DateFormatter()
        dateFormatter.calendar = calendar
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.dateFormat = "yyyy-MM-dd"

        var seenListeners: Set<String> = []
        var firstTimeCountsByDate: [String: Int] = [:]

        for event in events {
            guard let createdAt = event.createdAt else { continue }
            guard let rawUserId = event.userId?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !rawUserId.isEmpty else {
                continue
            }
            guard !seenListeners.contains(rawUserId) else { continue }

            seenListeners.insert(rawUserId)

            let firstListenDay = calendar.startOfDay(for: createdAt)
            guard firstListenDay >= startDate && firstListenDay <= today else { continue }

            let dayKey = dateFormatter.string(from: firstListenDay)
            firstTimeCountsByDate[dayKey, default: 0] += 1
        }

        return firstTimeCountsByDate
    }

    func getDailyAnalytics(authorId: UUID, days: Int) async throws -> [AnalyticsDailyRow] {
        let calendar = Calendar.current
        let normalizedDays = max(1, days)
        let startDate = calendar.date(byAdding: .day, value: -(normalizedDays - 1), to: Date()) ?? Date()
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let startString = dateFormatter.string(from: startDate)

        let response: [AnalyticsDailyRow] = try await client
            .from("analytics_daily")
            .select()
            .eq("author_id", value: authorId.uuidString)
            .gte("date", value: startString)
            .order("date", ascending: true)
            .execute()
            .value

        return response
    }

    /// Fallback when analytics_daily aggregation is delayed.
    /// Builds per-day snapshots directly from raw play_history events.
    func getDailyAnalyticsFromPlayHistory(authorId: UUID, days: Int) async throws -> [AnalyticsDailyRow] {
        let calendar = Calendar.current
        let normalizedDays = max(1, days)
        let today = calendar.startOfDay(for: Date())
        let startDate = calendar.date(byAdding: .day, value: -(normalizedDays - 1), to: today) ?? today

        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let fallbackISOFormatter = ISO8601DateFormatter()
        fallbackISOFormatter.formatOptions = [.withInternetDateTime]
        let startISO = isoFormatter.string(from: startDate)
        let startISOWithoutFraction = fallbackISOFormatter.string(from: startDate)

        let events: [PlayHistoryAnalyticsEvent]
        do {
            events = try await client
                .from("play_history")
                .select("user_id,duration_seconds,country,created_at")
                .eq("author_id", value: authorId.uuidString)
                .gte("created_at", value: startISO)
                .order("created_at", ascending: true)
                .execute()
                .value
        } catch {
            events = try await client
                .from("play_history")
                .select("user_id,duration_seconds,country,created_at")
                .eq("author_id", value: authorId.uuidString)
                .gte("created_at", value: startISOWithoutFraction)
                .order("created_at", ascending: true)
                .execute()
                .value
        }

        struct DayAccumulator {
            var plays: Int = 0
            var listeningMinutes: Double = 0
            var uniqueListeners: Set<String> = []
            var countries: [String: Int] = [:]
        }

        let dateFormatter = DateFormatter()
        dateFormatter.calendar = calendar
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.dateFormat = "yyyy-MM-dd"

        var byDate: [String: DayAccumulator] = [:]
        for event in events {
            guard let createdAt = event.createdAt else { continue }
            let dayDate = calendar.startOfDay(for: createdAt)
            let dayKey = dateFormatter.string(from: dayDate)

            var entry = byDate[dayKey] ?? DayAccumulator()
            entry.plays += 1

            if let userId = event.userId, !userId.isEmpty {
                entry.uniqueListeners.insert(userId)
            }

            if let duration = event.durationSeconds, duration > 0 {
                entry.listeningMinutes += (duration / 60.0)
            }

            if let country = event.country?.trimmingCharacters(in: .whitespacesAndNewlines),
               !country.isEmpty {
                let normalizedCountry = country.uppercased()
                entry.countries[normalizedCountry, default: 0] += 1
            }

            byDate[dayKey] = entry
        }

        var rows: [AnalyticsDailyRow] = []
        for dayOffset in stride(from: normalizedDays - 1, through: 0, by: -1) {
            guard let date = calendar.date(byAdding: .day, value: -dayOffset, to: today) else { continue }
            let dateKey = dateFormatter.string(from: date)
            let snapshot = byDate[dateKey] ?? DayAccumulator()

            rows.append(
                AnalyticsDailyRow(
                    id: UUID(),
                    authorId: authorId,
                    date: dateKey,
                    plays: snapshot.plays,
                    uniqueListeners: snapshot.uniqueListeners.count,
                    listeningMinutes: snapshot.listeningMinutes,
                    newFollowers: 0,
                    bookViews: 0,
                    bookCompletions: 0,
                    averageRating: 0,
                    countries: snapshot.countries.isEmpty ? nil : snapshot.countries
                )
            )
        }

        return rows
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Admin Operations
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    struct SupabaseAdmin: Codable {
        let id: UUID
        let userId: UUID
        let email: String
        let fullName: String
        let role: String
        let createdAt: Date?
        let lastLoginDate: Date?
        let profileImageURL: String?

        enum CodingKeys: String, CodingKey {
            case id
            case userId = "user_id"
            case email
            case fullName = "full_name"
            case role
            case createdAt = "created_at"
            case lastLoginDate = "last_login_date"
            case profileImageURL = "profile_image_url"
        }
    }

    func getAdmin(byUserId userId: UUID) async throws -> SupabaseAdmin? {
        let response: [SupabaseAdmin] = try await client
            .from("admins")
            .select()
            .eq("user_id", value: userId.uuidString)
            .execute()
            .value

        return response.first
    }

    func getAllAdmins() async throws -> [SupabaseAdmin] {
        let response: [SupabaseAdmin] = try await client
            .from("admins")
            .select()
            .execute()
            .value
        return response
    }

    func createAdmin(userId: UUID, email: String, fullName: String, isSuperAdmin: Bool = false) async throws {
        let data: [String: AnyEncodable] = [
            "user_id": AnyEncodable(userId.uuidString),
            "email": AnyEncodable(email),
            "full_name": AnyEncodable(fullName),
            "role": AnyEncodable(isSuperAdmin ? "super_admin" : "admin")
        ]
        try await client
            .from("admins")
            .insert(data)
            .execute()
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Verification Requests
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    struct SupabaseVerificationRequest: Codable {
        let id: UUID
        let authorId: UUID
        let authorName: String?
        let authorEmail: String?
        let bookId: UUID?
        let bookTitle: String
        let bookDescription: String?
        let bookGenre: String?
        let fullName: String
        let penName: String?
        let country: String
        let dateOfBirth: String
        var verificationStatus: String
        let submissionDate: Date?
        let completionDate: Date?
        let ownershipDeclaration: String?
        let createdAt: Date?
        let updatedAt: Date?

        var status: String { verificationStatus }
        var submittedAt: Date? { submissionDate }
        var email: String? { authorEmail }

        enum CodingKeys: String, CodingKey {
            case id
            case authorId = "author_id"
            case authorName = "author_name"
            case authorEmail = "author_email"
            case bookId = "book_id"
            case bookTitle = "book_title"
            case bookDescription = "book_description"
            case bookGenre = "book_genre"
            case fullName = "full_name"
            case penName = "pen_name"
            case country
            case dateOfBirth = "date_of_birth"
            case verificationStatus = "verification_status"
            case submissionDate = "submission_date"
            case completionDate = "completion_date"
            case ownershipDeclaration = "ownership_declaration"
            case createdAt = "created_at"
            case updatedAt = "updated_at"
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)

            id = try container.decode(UUID.self, forKey: .id)
            authorId = try container.decode(UUID.self, forKey: .authorId)
            authorName = try container.decodeIfPresent(String.self, forKey: .authorName)
            authorEmail = try container.decodeIfPresent(String.self, forKey: .authorEmail)
            bookId = try container.decodeIfPresent(UUID.self, forKey: .bookId)
            bookTitle = try container.decodeIfPresent(String.self, forKey: .bookTitle) ?? ""
            bookDescription = try container.decodeIfPresent(String.self, forKey: .bookDescription)
            bookGenre = try container.decodeIfPresent(String.self, forKey: .bookGenre)
            fullName = try container.decodeIfPresent(String.self, forKey: .fullName) ?? (authorName ?? "")
            penName = try container.decodeIfPresent(String.self, forKey: .penName)
            country = try container.decodeIfPresent(String.self, forKey: .country) ?? ""
            dateOfBirth = try container.decodeIfPresent(String.self, forKey: .dateOfBirth) ?? ""
            verificationStatus = try container.decodeIfPresent(String.self, forKey: .verificationStatus) ?? "not_started"
            submissionDate = try container.decodeIfPresent(Date.self, forKey: .submissionDate)
            completionDate = try container.decodeIfPresent(Date.self, forKey: .completionDate)
            ownershipDeclaration = try container.decodeIfPresent(String.self, forKey: .ownershipDeclaration)
            createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt)
            updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt)
        }
    }

    func createVerificationRequest(authorId: UUID, authorName: String, email: String, penName: String?) async throws -> UUID {
        return try await createVerificationRequest(
            authorId: authorId,
            authorName: authorName,
            authorEmail: email,
            bookId: nil,
            bookTitle: "Untitled",
            bookDescription: nil,
            bookGenre: nil,
            fullName: authorName,
            penName: penName,
            country: "Unknown",
            dateOfBirth: Date(timeIntervalSince1970: 0),
            ownershipDeclaration: nil
        )
    }

    func createVerificationRequest(
        authorId: UUID,
        authorName: String,
        authorEmail: String?,
        bookId: UUID?,
        bookTitle: String,
        bookDescription: String?,
        bookGenre: String?,
        fullName: String,
        penName: String?,
        country: String,
        dateOfBirth: Date,
        ownershipDeclaration: String?
    ) async throws -> UUID {
        let dobFormatter = DateFormatter()
        dobFormatter.calendar = Calendar(identifier: .gregorian)
        dobFormatter.locale = Locale(identifier: "en_US_POSIX")
        dobFormatter.dateFormat = "yyyy-MM-dd"

        let data: [String: AnyEncodable] = [
            "author_id": AnyEncodable(authorId.uuidString),
            "author_name": AnyEncodable(authorName),
            "author_email": AnyEncodable(authorEmail),
            "book_id": AnyEncodable(bookId?.uuidString),
            "book_title": AnyEncodable(bookTitle),
            "book_description": AnyEncodable(bookDescription),
            "book_genre": AnyEncodable(bookGenre),
            "full_name": AnyEncodable(fullName),
            "pen_name": AnyEncodable(penName),
            "country": AnyEncodable(country),
            "date_of_birth": AnyEncodable(dobFormatter.string(from: dateOfBirth)),
            "ownership_declaration": AnyEncodable(ownershipDeclaration),
            // Create directly in admin queue for immediate review visibility.
            "verification_status": AnyEncodable(AuthorVerificationStatus.adminReviewPending.databaseValue)
        ]

        verificationDebugLog(
            "createVerificationRequest start authorId=\(authorId.uuidString) bookId=\(bookId?.uuidString ?? "nil") " +
            "bookTitle=\(bookTitle) authorEmail=\(authorEmail ?? "nil")"
        )

        let response: SupabaseVerificationRequest = try await client
            .from("author_verifications")
            .insert(data)
            .select()
            .single()
            .execute()
            .value

        verificationDebugLog(
            "createVerificationRequest success verificationId=\(response.id.uuidString) " +
            "status=\(response.verificationStatus) submissionDate=\(response.submissionDate?.description ?? "nil")"
        )

        return response.id
    }

    func getVerificationRequests(status: String? = nil) async throws -> [SupabaseVerificationRequest] {
        var query = client
            .from("author_verifications")
            .select()

        if let status, !status.isEmpty {
            query = query.eq("verification_status", value: status)
        }

        let response: [SupabaseVerificationRequest] = try await query
            .order("submission_date", ascending: false)
            .execute()
            .value

        return response
    }

    func getVerificationRequests(forAuthorId authorId: UUID, status: String? = nil) async throws -> [SupabaseVerificationRequest] {
        var query = client
            .from("author_verifications")
            .select()
            .eq("author_id", value: authorId.uuidString)

        if let status, !status.isEmpty {
            query = query.eq("verification_status", value: status)
        }

        let response: [SupabaseVerificationRequest] = try await query
            .order("submission_date", ascending: false)
            .execute()
            .value

        return response
    }

    func getVerificationRequest(byId id: UUID) async throws -> SupabaseVerificationRequest? {
        let response: [SupabaseVerificationRequest] = try await client
            .from("author_verifications")
            .select()
            .eq("id", value: id.uuidString)
            .execute()
            .value

        return response.first
    }

    func updateVerificationRequestStatus(requestId: UUID, status: String) async throws {
        let normalizedStatus = normalizedVerificationStatusForPersistence(status)
        let nowISO = ISO8601DateFormatter().string(from: Date())
        let isCompletionStatus = normalizedStatus == AuthorVerificationStatus.verified.databaseValue
            || normalizedStatus == AuthorVerificationStatus.rejected.databaseValue
            || normalizedStatus == AuthorVerificationStatus.adminReviewCompleted.databaseValue

        var fullPayload: [String: AnyEncodable] = [
            "verification_status": AnyEncodable(normalizedStatus),
            "updated_at": AnyEncodable(nowISO)
        ]
        if isCompletionStatus {
            fullPayload["completion_date"] = AnyEncodable(nowISO)
        }

        do {
            try await client
                .from("author_verifications")
                .update(fullPayload)
                .eq("id", value: requestId.uuidString)
                .execute()
            await syncLinkedBookVerificationStateAfterStatusUpdate(
                requestId: requestId,
                normalizedStatus: normalizedStatus,
                isCompletionStatus: isCompletionStatus
            )
            return
        } catch {
            let normalizedError = error.localizedDescription.lowercased()
            guard normalizedError.contains("updated_at") || normalizedError.contains("completion_date") else {
                throw error
            }
        }

        var fallbackPayload: [String: AnyEncodable] = [
            "verification_status": AnyEncodable(normalizedStatus)
        ]
        if isCompletionStatus {
            fallbackPayload["completion_date"] = AnyEncodable(nowISO)
        }

        do {
            try await client
                .from("author_verifications")
                .update(fallbackPayload)
                .eq("id", value: requestId.uuidString)
                .execute()
            await syncLinkedBookVerificationStateAfterStatusUpdate(
                requestId: requestId,
                normalizedStatus: normalizedStatus,
                isCompletionStatus: isCompletionStatus
            )
            return
        } catch {
            let normalizedError = error.localizedDescription.lowercased()
            guard normalizedError.contains("completion_date") else {
                throw error
            }
        }

        let minimalPayload: [String: AnyEncodable] = [
            "verification_status": AnyEncodable(normalizedStatus)
        ]

        try await client
            .from("author_verifications")
            .update(minimalPayload)
            .eq("id", value: requestId.uuidString)
            .execute()

        await syncLinkedBookVerificationStateAfterStatusUpdate(
            requestId: requestId,
            normalizedStatus: normalizedStatus,
            isCompletionStatus: isCompletionStatus
        )
    }

    private func syncLinkedBookVerificationStateAfterStatusUpdate(
        requestId: UUID,
        normalizedStatus: String,
        isCompletionStatus: Bool
    ) async {
        guard isCompletionStatus else { return }

        let shouldAttachVerificationId = normalizedStatus != AuthorVerificationStatus.rejected.databaseValue
        let nowISO = ISO8601DateFormatter().string(from: Date())
        let payload: [String: AnyEncodable] = [
            "awaiting_verification": AnyEncodable(false),
            "status": AnyEncodable(AuthorBookStatus.draft.databaseValue),
            "updated_at": AnyEncodable(nowISO),
            "verification_id": AnyEncodable(shouldAttachVerificationId ? requestId.uuidString : nil)
        ]

        let fallbackPayload: [String: AnyEncodable] = [
            "awaiting_verification": AnyEncodable(false),
            "status": AnyEncodable(AuthorBookStatus.draft.databaseValue),
            "verification_id": AnyEncodable(shouldAttachVerificationId ? requestId.uuidString : nil)
        ]

        // 1) Update all books that already point to this verification row.
        do {
            try await client
                .from("books")
                .update(payload)
                .eq("verification_id", value: requestId.uuidString)
                .execute()
        } catch {
            let message = error.localizedDescription.lowercased()
            if message.contains("updated_at") {
                _ = try? await client
                    .from("books")
                    .update(fallbackPayload)
                    .eq("verification_id", value: requestId.uuidString)
                    .execute()
            }
        }

        // 2) Backfill by verification.book_id when available.
        guard let request = try? await getVerificationRequest(byId: requestId),
              let relatedBookId = request.bookId else {
            return
        }

        do {
            try await client
                .from("books")
                .update(payload)
                .eq("id", value: relatedBookId.uuidString)
                .execute()
        } catch {
            let message = error.localizedDescription.lowercased()
            if message.contains("updated_at") {
                _ = try? await client
                    .from("books")
                    .update(fallbackPayload)
                    .eq("id", value: relatedBookId.uuidString)
                    .execute()
            }
        }
    }

    func linkVerificationRequestToBook(requestId: UUID, bookId: UUID) async throws {
        let nowISO = ISO8601DateFormatter().string(from: Date())
        let fullPayload: [String: AnyEncodable] = [
            "book_id": AnyEncodable(bookId.uuidString),
            "updated_at": AnyEncodable(nowISO)
        ]

        do {
            try await client
                .from("author_verifications")
                .update(fullPayload)
                .eq("id", value: requestId.uuidString)
                .execute()
        } catch {
            let normalizedError = error.localizedDescription.lowercased()
            guard normalizedError.contains("updated_at") else {
                throw error
            }

            let fallbackPayload: [String: AnyEncodable] = [
                "book_id": AnyEncodable(bookId.uuidString)
            ]

            try await client
                .from("author_verifications")
                .update(fallbackPayload)
                .eq("id", value: requestId.uuidString)
                .execute()
        }
    }

    private func normalizedVerificationStatusForPersistence(_ status: String) -> String {
        let normalized = status.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch normalized {
        case "approve", "approved", "accept", "accepted", "author_approved":
            return AuthorVerificationStatus.verified.databaseValue
        case "reject", "declined", "denied", "author_rejected":
            return AuthorVerificationStatus.rejected.databaseValue
        default:
            return normalized
        }
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Verification Documents
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    struct SupabaseVerificationDocument: Codable {
        let id: UUID
        let verificationId: UUID
        let documentType: String
        let storagePath: String
        let storageBucket: String?
        let documentURL: String?
        let fileName: String?
        let description: String?
        let uploadedAt: Date?

        enum CodingKeys: String, CodingKey {
            case id
            case verificationId = "verification_id"
            case documentType = "document_type"
            case storagePath = "storage_path"
            case storageBucket = "storage_bucket"
            case documentURL = "document_url"
            case fileName = "file_name"
            case description
            case uploadedAt = "uploaded_at"
        }
    }

    private func normalizedDocumentType(_ rawType: String) -> String {
        switch rawType.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "identitycard", "identity_card", "identity photo", "identity_photo", "passport", "driverlicense", "driver_license":
            return "identity_photo"
        case "ownershipdocument", "ownership_document", "proof_of_ownership", "proof of ownership":
            return "proof_of_ownership"
        case "bookcover", "book_cover":
            return "book_cover"
        case "copyrightpage", "copyright_page":
            return "copyright_page"
        default:
            return "other"
        }
    }

    func addVerificationDocument(requestId: UUID, documentType: String, filePath: String, fileURL: String?) async throws {
        let normalizedType = normalizedDocumentType(documentType)
        let fileName = URL(fileURLWithPath: filePath).lastPathComponent

        let data: [String: AnyEncodable] = [
            "verification_id": AnyEncodable(requestId.uuidString),
            "document_type": AnyEncodable(normalizedType),
            "storage_path": AnyEncodable(filePath),
            "storage_bucket": AnyEncodable("verification-documents"),
            "document_url": AnyEncodable(fileURL),
            "file_name": AnyEncodable(fileName),
            "description": AnyEncodable(documentType)
        ]

        try await client
            .from("verification_documents")
            .insert(data)
            .execute()
    }

    func getVerificationDocuments(requestId: UUID) async throws -> [SupabaseVerificationDocument] {
        let response: [SupabaseVerificationDocument] = try await client
            .from("verification_documents")
            .select()
            .eq("verification_id", value: requestId.uuidString)
            .order("uploaded_at", ascending: true)
            .execute()
            .value

        return response
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - AI Analysis Results
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    struct SupabaseAIAnalysisResult: Codable {
        let id: UUID
        let verificationId: UUID
        let documentQualityScore: Double
        let faceMatchScore: Double
        let documentAuthenticityScore: Double
        let overallScore: Double
        let confidenceLevel: String
        let findings: [String]?
        let recommendations: [String]?
        let analysisDate: Date?

        enum CodingKeys: String, CodingKey {
            case id
            case verificationId = "verification_id"
            case documentQualityScore = "document_quality_score"
            case faceMatchScore = "face_match_score"
            case documentAuthenticityScore = "document_authenticity_score"
            case overallScore = "overall_score"
            case confidenceLevel = "confidence_level"
            case findings
            case recommendations
            case analysisDate = "analysis_date"
        }
    }

    func addAIAnalysisResult(
        requestId: UUID,
        overallScore: Double,
        confidenceLevel: String,
        faceMatchScore: Double,
        documentQualityScore: Double,
        documentAuthenticityScore: Double,
        findings: [String]
    ) async throws {
        let data: [String: AnyEncodable] = [
            "verification_id": AnyEncodable(requestId.uuidString),
            "overall_score": AnyEncodable(overallScore),
            "confidence_level": AnyEncodable(confidenceLevel),
            "face_match_score": AnyEncodable(faceMatchScore),
            "document_quality_score": AnyEncodable(documentQualityScore),
            "document_authenticity_score": AnyEncodable(documentAuthenticityScore),
            "findings": AnyEncodable(findings),
            "recommendations": AnyEncodable([String]())
        ]

        try await client
            .from("ai_analysis_results")
            .insert(data)
            .execute()
    }

    func getAIAnalysisResult(requestId: UUID) async throws -> SupabaseAIAnalysisResult? {
        let response: [SupabaseAIAnalysisResult] = try await client
            .from("ai_analysis_results")
            .select()
            .eq("verification_id", value: requestId.uuidString)
            .execute()
            .value
        return response.first
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Admin Reviews
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    private func normalizedAdminDecision(_ rawDecision: String) -> String {
        switch rawDecision.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "approve", "approved":
            return "approve"
        case "reject", "rejected":
            return "reject"
        default:
            return "request_more_info"
        }
    }

    private func getAdminById(_ id: UUID) async throws -> SupabaseAdmin? {
        let response: [SupabaseAdmin] = try await client
            .from("admins")
            .select()
            .eq("id", value: id.uuidString)
            .execute()
            .value
        return response.first
    }

    func addAdminReview(requestId: UUID, adminId: UUID, decision: String, notes: String?) async throws {
        var resolvedAdmin = try? await getAdminById(adminId)
        if resolvedAdmin == nil, let session = try? await client.auth.session {
            resolvedAdmin = try? await getAdmin(byUserId: session.user.id)
        }

        let normalizedDecision = normalizedAdminDecision(decision)
        let data: [String: AnyEncodable] = [
            "verification_id": AnyEncodable(requestId.uuidString),
            "admin_id": AnyEncodable((resolvedAdmin?.id ?? adminId).uuidString),
            "decision": AnyEncodable(normalizedDecision),
            "notes": AnyEncodable(notes),
            "admin_name": AnyEncodable(resolvedAdmin?.fullName ?? "Admin"),
            "admin_email": AnyEncodable(resolvedAdmin?.email ?? "")
        ]

        try await client
            .from("admin_reviews")
            .insert(data)
            .execute()
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Author Notifications
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    func createAuthorNotification(
        authorId: UUID,
        notificationType: String,
        title: String,
        description: String,
        relatedVerificationId: UUID?,
        relatedBookId: UUID?
    ) async throws {
        let data: [String: AnyEncodable] = [
            "author_id": AnyEncodable(authorId.uuidString),
            "notification_type": AnyEncodable(notificationType),
            "title": AnyEncodable(title),
            "description": AnyEncodable(description),
            "related_verification_id": AnyEncodable(relatedVerificationId?.uuidString),
            "related_book_id": AnyEncodable(relatedBookId?.uuidString),
            "is_read": AnyEncodable(false)
        ]

        try await client
            .from("author_notifications")
            .insert(data)
            .execute()
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Generation Jobs
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    struct SupabaseGenerationJob: Codable {
        let id: UUID
        let bookId: UUID
        let authorId: UUID
        let backendJobId: String
        var status: String
        var progress: Double
        var audioUrl: String?
        var errorMessage: String?
        let startedAt: Date?
        var completedAt: Date?
        var updatedAt: Date?

        enum CodingKeys: String, CodingKey {
            case id
            case bookId = "book_id"
            case authorId = "author_id"
            case backendJobId = "backend_job_id"
            case status, progress
            case audioUrl = "audio_url"
            case errorMessage = "error_message"
            case startedAt = "started_at"
            case completedAt = "completed_at"
            case updatedAt = "updated_at"
        }
    }

    func createGenerationJob(bookId: UUID, authorId: UUID, backendJobId: String) async throws {
        let data: [String: AnyEncodable] = [
            "book_id": AnyEncodable(bookId.uuidString),
            "author_id": AnyEncodable(authorId.uuidString),
            "backend_job_id": AnyEncodable(backendJobId),
            "status": AnyEncodable("processing"),
            "progress": AnyEncodable(0.0)
        ]

        try await client
            .from("generation_jobs")
            .insert(data)
            .execute()
    }

    func updateGenerationJob(
        backendJobId: String,
        status: String,
        progress: Double,
        audioUrl: String? = nil,
        errorMessage: String? = nil
    ) async throws {
        var data: [String: AnyEncodable] = [
            "status": AnyEncodable(status),
            "progress": AnyEncodable(progress),
            "updated_at": AnyEncodable(ISO8601DateFormatter().string(from: Date()))
        ]

        if let audioUrl = audioUrl { data["audio_url"] = AnyEncodable(audioUrl) }
        if let errorMessage = errorMessage { data["error_message"] = AnyEncodable(errorMessage) }
        if status == "completed" || status == "failed" {
            data["completed_at"] = AnyEncodable(ISO8601DateFormatter().string(from: Date()))
        }

        try await client
            .from("generation_jobs")
            .update(data)
            .eq("backend_job_id", value: backendJobId)
            .execute()
    }

    func getPendingGenerationJobs() async throws -> [SupabaseGenerationJob] {
        let response: [SupabaseGenerationJob] = try await client
            .from("generation_jobs")
            .select()
            .eq("status", value: "processing")
            .execute()
            .value

        return response
    }

    func getGenerationJob(byBackendJobId jobId: String) async throws -> SupabaseGenerationJob? {
        let response: [SupabaseGenerationJob] = try await client
            .from("generation_jobs")
            .select()
            .eq("backend_job_id", value: jobId)
            .execute()
            .value

        return response.first
    }

    /// Convenience: update only progress for a processing job
    func updateGenerationJobProgress(backendJobId: String, progress: Double) async throws {
        try await updateGenerationJob(backendJobId: backendJobId, status: "processing", progress: progress)
    }

    /// Convenience: mark a generation job as completed
    func completeGenerationJob(backendJobId: String, audioUrl: String) async throws {
        try await updateGenerationJob(backendJobId: backendJobId, status: "completed", progress: 1.0, audioUrl: audioUrl)
    }

    /// Convenience: mark a generation job as failed
    func failGenerationJob(backendJobId: String, errorMessage: String) async throws {
        try await updateGenerationJob(backendJobId: backendJobId, status: "failed", progress: 0.0, errorMessage: errorMessage)
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Notifications
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    struct SupabaseNotification: Codable {
        let id: UUID
        let authorId: UUID
        let notificationType: String
        let title: String
        let description: String
        var relatedBookId: UUID?
        var relatedVerificationId: UUID?
        var isRead: Bool
        let createdAt: Date?

        var activityType: String { notificationType }

        enum CodingKeys: String, CodingKey {
            case id
            case authorId = "author_id"
            case notificationType = "notification_type"
            case title, description
            case relatedBookId = "related_book_id"
            case relatedVerificationId = "related_verification_id"
            case isRead = "is_read"
            case createdAt = "created_at"
        }
    }

    func createNotification(authorId: UUID, activityType: String, title: String, description: String, relatedBookId: UUID? = nil) async throws {
        let normalizedType = activityType.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let mappedType: String
        switch normalizedType {
        case "author_approved":
            mappedType = "author_approved"
        case "author_rejected":
            mappedType = "author_rejected"
        case "verification_pending", "pending":
            mappedType = "verification_pending"
        case "audiobook_generated":
            mappedType = "audiobook_generated"
        case "book_uploaded", "book_published", "bookpublished":
            mappedType = "book_uploaded"
        default:
            mappedType = "general"
        }
        var data: [String: AnyEncodable] = [
            "author_id": AnyEncodable(authorId.uuidString),
            "notification_type": AnyEncodable(mappedType),
            "title": AnyEncodable(title),
            "description": AnyEncodable(description)
        ]

        if let relatedBookId = relatedBookId { data["related_book_id"] = AnyEncodable(relatedBookId.uuidString) }

        try await client
            .from("author_notifications")
            .insert(data)
            .execute()
    }

    func getNotifications(forAuthorId authorId: UUID) async throws -> [SupabaseNotification] {
        let response: [SupabaseNotification] = try await client
            .from("author_notifications")
            .select()
            .eq("author_id", value: authorId.uuidString)
            .order("created_at", ascending: false)
            .execute()
            .value

        return response
    }

    func markNotificationRead(id: UUID) async throws {
        let data: [String: AnyEncodable] = ["is_read": AnyEncodable(true)]

        try await client
            .from("author_notifications")
            .update(data)
            .eq("id", value: id.uuidString)
            .execute()
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Bookmarks
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    struct SupabaseBookmark: Codable {
        let id: UUID
        let listenerId: UUID
        let publishedBookId: UUID
        var chapterIndex: Int
        var positionSeconds: Double
        var note: String?
        let createdAt: Date?

        enum CodingKeys: String, CodingKey {
            case id
            case listenerId = "listener_id"
            case publishedBookId = "published_book_id"
            case chapterIndex = "chapter_index"
            case positionSeconds = "position_seconds"
            case note
            case createdAt = "created_at"
        }
    }

    func addBookmark(listenerId: UUID, publishedBookId: UUID, chapterIndex: Int, positionSeconds: Double, note: String? = nil) async throws {
        var data: [String: AnyEncodable] = [
            "listener_id": AnyEncodable(listenerId.uuidString),
            "published_book_id": AnyEncodable(publishedBookId.uuidString),
            "chapter_index": AnyEncodable(chapterIndex),
            "position_seconds": AnyEncodable(positionSeconds)
        ]

        if let note = note { data["note"] = AnyEncodable(note) }

        try await client
            .from("bookmarks")
            .insert(data)
            .execute()
    }

    func getBookmarks(forListenerId listenerId: UUID, publishedBookId: UUID? = nil) async throws -> [SupabaseBookmark] {
        var query = client
            .from("bookmarks")
            .select()
            .eq("listener_id", value: listenerId.uuidString)

        if let publishedBookId = publishedBookId {
            query = query.eq("published_book_id", value: publishedBookId.uuidString)
        }

        let response: [SupabaseBookmark] = try await query
            .order("created_at", ascending: false)
            .execute()
            .value

        return response
    }

    func deleteBookmark(id: UUID) async throws {
        try await client
            .from("bookmarks")
            .delete()
            .eq("id", value: id.uuidString)
            .execute()
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Reviews
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    struct SupabaseReview: Codable {
        let id: UUID
        let listenerId: UUID
        let publishedBookId: UUID
        let rating: Double
        var reviewText: String?
        let createdAt: Date?

        enum CodingKeys: String, CodingKey {
            case id
            case listenerId = "listener_id"
            case publishedBookId = "published_book_id"
            case rating
            case reviewText = "review_text"
            case createdAt = "created_at"
        }
    }

    struct BookRatingStats {
        let averageRating: Double
        let totalRatings: Int
    }

    func addReview(listenerId: UUID, publishedBookId: UUID, rating: Double, reviewText: String? = nil) async throws {
        try ModerationService.shared.validateUserGeneratedText(reviewText)

        let boundedRating = max(1.0, min(5.0, rating))
        var payload: [String: AnyEncodable] = [
            "listener_id": AnyEncodable(listenerId.uuidString),
            "published_book_id": AnyEncodable(publishedBookId.uuidString),
            "rating": AnyEncodable(boundedRating)
        ]

        if let reviewText = reviewText {
            payload["review_text"] = AnyEncodable(reviewText)
        }

        let existing: [SupabaseReview] = try await client
            .from("reviews")
            .select()
            .eq("listener_id", value: listenerId.uuidString)
            .eq("published_book_id", value: publishedBookId.uuidString)
            .limit(1)
            .execute()
            .value

        if let existingReview = existing.first {
            var updateData: [String: AnyEncodable] = [
                "rating": AnyEncodable(boundedRating)
            ]
            if let reviewText = reviewText {
                updateData["review_text"] = AnyEncodable(reviewText)
            }

            try await client
                .from("reviews")
                .update(updateData)
                .eq("id", value: existingReview.id.uuidString)
                .execute()
        } else {
            try await client
                .from("reviews")
                .insert(payload)
                .execute()
        }

        // Keep denormalized published book rating fields fresh when DB-side
        // trigger sync is missing or delayed.
        let ratingStats = try await getRatingStats(forPublishedBookId: publishedBookId)
        let publishedBookUpdate: [String: AnyEncodable] = [
            "average_rating": AnyEncodable(ratingStats.averageRating),
            "total_ratings": AnyEncodable(ratingStats.totalRatings)
        ]
        _ = try? await client
            .from("published_books")
            .update(publishedBookUpdate)
            .eq("id", value: publishedBookId.uuidString)
            .execute()
    }

    func getReviews(forPublishedBookId publishedBookId: UUID) async throws -> [SupabaseReview] {
        let response: [SupabaseReview] = try await client
            .from("reviews")
            .select()
            .eq("published_book_id", value: publishedBookId.uuidString)
            .eq("is_hidden", value: false)
            .order("created_at", ascending: false)
            .execute()
            .value

        return response
    }

    func getRatingStats(forPublishedBookId publishedBookId: UUID) async throws -> BookRatingStats {
        let reviews = try await getReviews(forPublishedBookId: publishedBookId)
        guard !reviews.isEmpty else {
            return BookRatingStats(averageRating: 0.0, totalRatings: 0)
        }

        let total = reviews.reduce(0.0) { partial, review in
            partial + max(1.0, min(5.0, review.rating))
        }
        let average = total / Double(reviews.count)
        return BookRatingStats(averageRating: average, totalRatings: reviews.count)
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - Moderation
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    struct SupabaseContentReport: Codable {
        let id: UUID
        let reporterUserId: UUID
        let targetType: String
        let targetId: UUID
        let reportedUserId: UUID?
        let reportedAuthorId: UUID?
        let reason: String
        let details: String?
        let status: String
        let createdAt: Date?

        enum CodingKeys: String, CodingKey {
            case id
            case reporterUserId = "reporter_user_id"
            case targetType = "target_type"
            case targetId = "target_id"
            case reportedUserId = "reported_user_id"
            case reportedAuthorId = "reported_author_id"
            case reason
            case details
            case status
            case createdAt = "created_at"
        }
    }

    struct SupabaseUserBlock: Codable {
        let id: UUID
        let blockerUserId: UUID
        let blockedUserId: UUID
        let blockedAuthorId: UUID?
        let reason: String?
        let createdAt: Date?

        enum CodingKeys: String, CodingKey {
            case id
            case blockerUserId = "blocker_user_id"
            case blockedUserId = "blocked_user_id"
            case blockedAuthorId = "blocked_author_id"
            case reason
            case createdAt = "created_at"
        }
    }

    func createContentReport(
        reporterUserId: UUID,
        targetType: ModerationTargetType,
        targetId: UUID,
        reportedUserId: UUID? = nil,
        reportedAuthorId: UUID? = nil,
        reason: ModerationReportReason,
        details: String? = nil
    ) async throws -> SupabaseContentReport {
        try ModerationService.shared.validateUserGeneratedText(details)

        var data: [String: AnyEncodable] = [
            "reporter_user_id": AnyEncodable(reporterUserId.uuidString),
            "target_type": AnyEncodable(targetType.rawValue),
            "target_id": AnyEncodable(targetId.uuidString),
            "reason": AnyEncodable(reason.rawValue)
        ]

        if let reportedUserId {
            data["reported_user_id"] = AnyEncodable(reportedUserId.uuidString)
        }

        if let reportedAuthorId {
            data["reported_author_id"] = AnyEncodable(reportedAuthorId.uuidString)
        }

        if let details,
           !details.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            data["details"] = AnyEncodable(details)
        }

        let report: SupabaseContentReport = try await client
            .from("content_reports")
            .insert(data)
            .select()
            .single()
            .execute()
            .value

        return report
    }

    func createUserBlock(
        blockerUserId: UUID,
        blockedUserId: UUID,
        blockedAuthorId: UUID? = nil,
        reason: String? = nil
    ) async throws -> SupabaseUserBlock {
        try ModerationService.shared.validateUserGeneratedText(reason)

        var data: [String: AnyEncodable] = [
            "blocker_user_id": AnyEncodable(blockerUserId.uuidString),
            "blocked_user_id": AnyEncodable(blockedUserId.uuidString)
        ]

        if let blockedAuthorId {
            data["blocked_author_id"] = AnyEncodable(blockedAuthorId.uuidString)
        }

        if let reason,
           !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            data["reason"] = AnyEncodable(reason)
        }

        let block: SupabaseUserBlock = try await client
            .from("user_blocks")
            .insert(data)
            .select()
            .single()
            .execute()
            .value

        return block
    }

    func getUserBlocks(forBlockerUserId blockerUserId: UUID) async throws -> [SupabaseUserBlock] {
        let response: [SupabaseUserBlock] = try await client
            .from("user_blocks")
            .select()
            .eq("blocker_user_id", value: blockerUserId.uuidString)
            .execute()
            .value

        return response
    }

    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    // MARK: - File Upload Helpers
    // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    func uploadCoverImage(_ image: UIImage, bookId: UUID) async throws -> String {
        guard let imageData = image.jpegData(compressionQuality: 0.8) else {
            throw NSError(domain: "ImageError", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed to convert image"])
        }

        let path = "covers/\(bookId.uuidString).jpg"
        return try await SupabaseManager.shared.uploadFile(imageData, bucket: "covers", path: path, contentType: "image/jpeg")
    }

    func uploadAudioFile(_ fileURL: URL, bookId: UUID) async throws -> String {
        let audioData = try Data(contentsOf: fileURL)
        let path = "audiobooks/\(bookId.uuidString).wav"
        return try await SupabaseManager.shared.uploadFile(audioData, bucket: "audiobooks", path: path, contentType: "audio/wav")
    }

    func uploadVoiceSample(
        _ fileURL: URL,
        authorId: UUID,
        recordingName: String? = nil,
        sourceFileName: String? = nil
    ) async throws -> String {
        let audioData = try Data(contentsOf: fileURL)
        let ext = fileURL.pathExtension.isEmpty ? "wav" : fileURL.pathExtension.lowercased()
        let timestamp = Int(Date().timeIntervalSince1970)
        let uniqueToken = UUID().uuidString.prefix(8)
        let path = "\(authorId.uuidString)/voice_sample_\(timestamp)_\(uniqueToken).\(ext)"
        let contentType = ext == "m4a" ? "audio/m4a" : "audio/wav"

        let publicURL = try await SupabaseManager.shared.uploadFile(
            audioData,
            bucket: "voice-samples",
            path: path,
            contentType: contentType
        )

        await persistVoiceRecordingMetadata(
            authorId: authorId,
            storagePath: path,
            publicURL: publicURL,
            recordingName: recordingName,
            sourceFileName: sourceFileName ?? fileURL.lastPathComponent
        )

        return publicURL
    }

    struct SupabaseVoiceSample: Equatable {
        let name: String
        let path: String
        let publicURL: String
        let createdAt: Date?
        let sourceFileName: String?
    }

    func listVoiceSamples(authorId: UUID) async throws -> [SupabaseVoiceSample] {
        let folder = authorId.uuidString
        let objects = try await SupabaseManager.shared.listFiles(bucket: "voice-samples", path: folder)
        let cloudStoragePaths = Set(objects.compactMap { object -> String? in
            let name = object.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty, !name.hasSuffix("/") else { return nil }
            if name.hasPrefix("\(folder)/") {
                return name.lowercased()
            }
            return "\(folder)/\(name)".lowercased()
        })

        let metadataRows = await fetchVoiceRecordingMetadata(authorId: authorId)
        await pruneOrphanedVoiceRecordingMetadata(metadataRows: metadataRows, cloudStoragePaths: cloudStoragePaths)
        let metadataByPath = Dictionary(uniqueKeysWithValues: metadataRows.map { ($0.storagePath.lowercased(), $0) })

        let samples: [SupabaseVoiceSample] = objects.compactMap { object in
            let name = object.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty, !name.hasSuffix("/") else { return nil }

            let normalizedPath: String
            if name.hasPrefix("\(folder)/") {
                normalizedPath = name
            } else {
                normalizedPath = "\(folder)/\(name)"
            }

            guard let publicURL = try? SupabaseManager.shared.getPublicURL(bucket: "voice-samples", path: normalizedPath) else {
                return nil
            }

            let metadata = metadataByPath[normalizedPath.lowercased()]
            let preferredName = metadata?.recordingName?.trimmingCharacters(in: .whitespacesAndNewlines)
            let resolvedName = (preferredName?.isEmpty == false) ? preferredName! : name

            return SupabaseVoiceSample(
                name: resolvedName,
                path: normalizedPath,
                publicURL: publicURL,
                createdAt: metadata?.createdAt ?? object.createdAt,
                sourceFileName: metadata?.sourceFileName
            )
        }

        return samples.sorted { lhs, rhs in
            (lhs.createdAt ?? Date.distantPast) > (rhs.createdAt ?? Date.distantPast)
        }
    }

    func deleteVoiceRecordingMetadata(storagePath: String) async {
        do {
            try await client
                .from("author_voice_recordings")
                .delete()
                .eq("storage_path", value: storagePath)
                .execute()
        } catch {
            // Metadata cleanup is best-effort and should not block UX.
        }
    }

    private struct SupabaseVoiceRecordingRow: Codable {
        let authorId: UUID
        let storagePath: String
        let publicURL: String?
        let recordingName: String?
        let sourceFileName: String?
        let createdAt: Date?

        enum CodingKeys: String, CodingKey {
            case authorId = "author_id"
            case storagePath = "storage_path"
            case publicURL = "public_url"
            case recordingName = "recording_name"
            case sourceFileName = "source_file_name"
            case createdAt = "created_at"
        }
    }

    private func persistVoiceRecordingMetadata(
        authorId: UUID,
        storagePath: String,
        publicURL: String,
        recordingName: String?,
        sourceFileName: String?
    ) async {
        let cleanedName = recordingName?.trimmingCharacters(in: .whitespacesAndNewlines)
        let payload: [String: AnyEncodable] = [
            "author_id": AnyEncodable(authorId.uuidString),
            "storage_path": AnyEncodable(storagePath),
            "public_url": AnyEncodable(publicURL),
            "recording_name": AnyEncodable(cleanedName?.isEmpty == false ? cleanedName : nil),
            "source_file_name": AnyEncodable(sourceFileName),
            "created_at": AnyEncodable(ISO8601DateFormatter().string(from: Date()))
        ]

        do {
            try await client
                .from("author_voice_recordings")
                .insert(payload)
                .execute()
        } catch {
            // Keep upload flow resilient if metadata table is unavailable.
        }
    }

    private func fetchVoiceRecordingMetadata(authorId: UUID) async -> [SupabaseVoiceRecordingRow] {
        do {
            let rows: [SupabaseVoiceRecordingRow] = try await client
                .from("author_voice_recordings")
                .select()
                .eq("author_id", value: authorId.uuidString)
                .order("created_at", ascending: false)
                .execute()
                .value
            return rows
        } catch {
            return []
        }
    }

    private func pruneOrphanedVoiceRecordingMetadata(
        metadataRows: [SupabaseVoiceRecordingRow],
        cloudStoragePaths: Set<String>
    ) async {
        guard !metadataRows.isEmpty else { return }

        let orphanedPaths = metadataRows
            .map { $0.storagePath.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .filter { !cloudStoragePaths.contains($0.lowercased()) }

        guard !orphanedPaths.isEmpty else { return }

        for path in orphanedPaths {
            await deleteVoiceRecordingMetadata(storagePath: path)
        }
    }

    func uploadManuscript(_ fileURL: URL, bookId: UUID) async throws -> String {
        let fileData = try Data(contentsOf: fileURL)
        let ext = fileURL.pathExtension.isEmpty ? "pdf" : fileURL.pathExtension
        let path = "manuscripts/\(bookId.uuidString).\(ext)"
        return try await SupabaseManager.shared.uploadFile(fileData, bucket: "manuscripts", path: path, contentType: "application/pdf")
    }

    func uploadVerificationDocument(
        _ documentData: Data,
        requestId: UUID,
        documentType: String,
        sourcePath: String? = nil
    ) async throws -> String {
        let sanitizedType = normalizedDocumentType(documentType)
        let ext = verificationDocumentExtension(from: sourcePath)
        let contentType = contentTypeForVerificationExtension(ext)
        let path = "\(requestId.uuidString)/\(sanitizedType)_\(UUID().uuidString).\(ext)"
        return try await SupabaseManager.shared.uploadFile(
            documentData,
            bucket: "verification-documents",
            path: path,
            contentType: contentType
        )
    }

    private func verificationDocumentExtension(from sourcePath: String?) -> String {
        guard let sourcePath = sourcePath?.trimmingCharacters(in: .whitespacesAndNewlines),
              !sourcePath.isEmpty else {
            return "jpg"
        }

        if let url = URL(string: sourcePath), let scheme = url.scheme, !scheme.isEmpty {
            let ext = url.pathExtension.lowercased()
            if !ext.isEmpty { return ext }
        }

        let ext = URL(fileURLWithPath: sourcePath).pathExtension.lowercased()
        return ext.isEmpty ? "jpg" : ext
    }

    private func contentTypeForVerificationExtension(_ ext: String) -> String {
        switch ext.lowercased() {
        case "jpg", "jpeg":
            return "image/jpeg"
        case "png":
            return "image/png"
        case "heic":
            return "image/heic"
        case "pdf":
            return "application/pdf"
        default:
            return "application/octet-stream"
        }
    }

    func uploadProfileImage(_ image: UIImage, userId: UUID) async throws -> String {
        guard let imageData = image.jpegData(compressionQuality: 0.8) else {
            throw NSError(domain: "ImageError", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed to convert image"])
        }

        let path = "profile-images/\(userId.uuidString).jpg"
        let publicURL = try await SupabaseManager.shared.uploadFile(
            imageData,
            bucket: "profile-images",
            path: path,
            contentType: "image/jpeg"
        )

        // Keep the same object path (upsert) but version the URL so clients/CDNs
        // do not keep serving a stale avatar from cache.
        let version = String(Int(Date().timeIntervalSince1970))
        guard var components = URLComponents(string: publicURL) else {
            return publicURL + (publicURL.contains("?") ? "&v=\(version)" : "?v=\(version)")
        }
        var queryItems = components.queryItems ?? []
        queryItems.removeAll(where: { $0.name == "v" })
        queryItems.append(URLQueryItem(name: "v", value: version))
        components.queryItems = queryItems
        return components.url?.absoluteString ?? publicURL
    }
    
    // MARK: - Followers System
    
    struct AuthorFollowerProfile: Codable {
        let followerUserId: UUID
        let userId: UUID
        let authId: UUID?
        let fullName: String?
        let email: String?
        let profileImageURL: String?
        
        enum CodingKeys: String, CodingKey {
            case followerUserId = "follower_user_id"
            case userId = "user_id"
            case authId = "auth_id"
            case fullName = "full_name"
            case email
            case profileImageURL = "profile_image_url"
        }
    }
    
    /// Follow an author
    func followAuthor(userId: UUID, authorId: UUID) async throws {
        // Get the authenticated user's auth ID (not the users table id)
        let session = try await client.auth.session
        let authUserId = session.user.id
        
        let data: [String: AnyEncodable] = [
            "follower_user_id": AnyEncodable(authUserId.uuidString),
            "following_author_id": AnyEncodable(authorId.uuidString)
        ]
        
        try await client.from("user_follows")
            .insert(data)
            .execute()
    }
    
    /// Unfollow an author
    func unfollowAuthor(userId: UUID, authorId: UUID) async throws {
        // Get the authenticated user's auth ID (not the users table id)
        let session = try await client.auth.session
        let authUserId = session.user.id
        
        try await client.from("user_follows")
            .delete()
            .eq("follower_user_id", value: authUserId.uuidString)
            .eq("following_author_id", value: authorId.uuidString)
            .execute()
    }
    
    /// Get follower count for an author  
    func getFollowerCount(authorId: UUID) async throws -> Int {
        let count: Int = try await client.rpc("get_author_follower_count", params: [
            "author_id_param": AnyJSON.string(authorId.uuidString)
        ]).execute().value
        
        return count
    }
    
    /// Check if a user is following an author
    func isFollowing(userId: UUID, authorId: UUID) async throws -> Bool {
        // Get the authenticated user's auth ID
        do {
            let session = try await client.auth.session
            let authUserId = session.user.id
            
            let isFollowing: Bool = try await client.rpc("is_following_author", params: [
                "user_id_param": AnyJSON.string(authUserId.uuidString),
                "author_id_param": AnyJSON.string(authorId.uuidString)
            ]).execute().value
            
            return isFollowing
        } catch {
            return false
        }
    }
    
    /// Get list of authors a user is following
    func getFollowingAuthors(userId: UUID) async throws -> [UUID] {
        // Get the authenticated user's auth ID
        do {
            let session = try await client.auth.session
            let authUserId = session.user.id
            
            struct FollowRecord: Codable {
                let following_author_id: String
            }
            
            let records: [FollowRecord] = try await client.from("user_follows")
                .select("following_author_id")
                .eq("follower_user_id", value: authUserId.uuidString)
                .execute()
                .value
            
            return records.compactMap { UUID(uuidString: $0.following_author_id) }
        } catch {
            return []
        }
    }
    
    /// Get list of followers for an author (returns user IDs)
    func getFollowers(for authorId: UUID) async throws -> [UUID] {
        struct FollowRecord: Codable {
            let follower_user_id: String
        }
        
        let records: [FollowRecord] = try await client.from("user_follows")
            .select("follower_user_id")
            .eq("following_author_id", value: authorId.uuidString)
            .execute()
            .value
        
        return records.compactMap { UUID(uuidString: $0.follower_user_id) }
    }
    
    /// Returns full follower profile rows for an author the current user owns.
    /// Uses a SECURITY DEFINER RPC to safely bypass users-table self-only RLS.
    func getAuthorFollowersWithProfiles(authorId: UUID) async throws -> [AuthorFollowerProfile] {
        let records: [AuthorFollowerProfile] = try await client.rpc("get_author_followers_with_profiles", params: [
            "author_id_param": AnyJSON.string(authorId.uuidString)
        ]).execute().value
        
        return records
    }
    
    // MARK: - Analytics & Play Tracking
    
    /// Record a play event
    func recordPlayEvent(userId: UUID, bookId: UUID, chapterId: UUID?, authorId: UUID, durationSeconds: Int, completionPercentage: Double, country: String?, age: Int?) async throws {
        // Get the authenticated user's auth ID
        let session = try await client.auth.session
        let authUserId = session.user.id
        
        let data: [String: AnyEncodable] = [
            "user_id": AnyEncodable(authUserId.uuidString),
            "book_id": AnyEncodable(bookId.uuidString),
            "chapter_id": AnyEncodable(chapterId?.uuidString),
            "author_id": AnyEncodable(authorId.uuidString),
            "duration_seconds": AnyEncodable(durationSeconds),
            "completion_percentage": AnyEncodable(completionPercentage),
            "country": AnyEncodable(country),
            "age": AnyEncodable(age)
        ]
        
        try await client.from("play_history")
            .insert(data)
            .execute()
    }
    
    /// Get total plays for a book
    func getBookTotalPlays(bookId: UUID) async throws -> Int {
        let count: Int = try await client.rpc("get_book_total_plays", params: [
            "book_id_param": AnyJSON.string(bookId.uuidString)
        ]).execute().value
        
        return count
    }
    
    /// Get unique listeners for a book
    func getBookUniqueListeners(bookId: UUID) async throws -> Int {
        let count: Int = try await client.rpc("get_book_unique_listeners", params: [
            "book_id_param": AnyJSON.string(bookId.uuidString)
        ]).execute().value
        
        return count
    }
    
    /// Get total plays for an author
    func getAuthorTotalPlays(authorId: UUID) async throws -> Int {
        let count: Int = try await client.rpc("get_author_total_plays", params: [
            "author_id_param": AnyJSON.string(authorId.uuidString)
        ]).execute().value
        
        return count
    }
    
    /// Get unique listeners for an author
    func getAuthorUniqueListeners(authorId: UUID) async throws -> Int {
        let count: Int = try await client.rpc("get_author_unique_listeners", params: [
            "author_id_param": AnyJSON.string(authorId.uuidString)
        ]).execute().value
        
        return count
    }
    
    /// Get top countries for an author
    func getAuthorTopCountries(authorId: UUID, limit: Int) async throws -> [CountryDistribution] {
        struct CountryRecord: Codable {
            let country: String
            let listener_count: Int
            let percentage: Double
        }
        
        let records: [CountryRecord] = try await client.rpc("get_author_top_countries", params: [
            "author_id_param": AnyJSON.string(authorId.uuidString),
            "limit_param": AnyJSON.string("\(limit)")
        ]).execute().value
        
        return records.map { CountryDistribution(country: $0.country, listenerCount: $0.listener_count, percentage: $0.percentage) }
    }
}

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
// MARK: - SupabasePublishedBook Model
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

/// Denormalized row in `published_books` table for fast listener-side reads.
struct SupabasePublishedBook: Codable, Equatable {
    let id: UUID
    let bookId: UUID
    let authorId: UUID
    var title: String
    var bookDescription: String
    var genre: String
    var coverImageURL: String?
    var coverImagePath: String?
    var audioFileURL: String?
    var totalDuration: Double
    var chapterCount: Int
    var chapters: [ListenerChapter]
    var authorName: String
    var authorProfileImageURL: String?
    var publishedDate: Date
    var averageRating: Double
    var totalRatings: Int
    var totalListeners: Int
    var totalPlays: Int
    var totalViews: Int
    var wordCount: Int

    var resolvedDuration: TimeInterval {
        let chapterDuration = chapters.reduce(0.0) { $0 + max(0, $1.duration) }
        let candidates = [totalDuration, chapterDuration]
        return candidates.max() ?? 0
    }

    enum CodingKeys: String, CodingKey {
        case id
        case bookId = "book_id"
        case authorId = "author_id"
        case title
        case bookDescription = "description"
        case genre
        case coverImageURL = "cover_image_url"
        case coverImagePath = "cover_image_path"
        case audioFileURL = "audio_file_url"
        case totalDuration = "total_duration"
        case chapterCount = "chapter_count"
        case chapters
        case authorName = "author_name"
        case authorProfileImageURL = "author_profile_image_url"
        case publishedDate = "published_date"
        case averageRating = "average_rating"
        case totalRatings = "total_ratings"
        case totalListeners = "total_listeners"
        case totalPlays = "total_plays"
        case totalViews = "total_views"
        case wordCount = "word_count"
    }

    init(
        bookId: UUID,
        authorId: UUID,
        title: String,
        description: String,
        genre: String,
        coverImageURL: String? = nil,
        coverImagePath: String? = nil,
        audioFileURL: String? = nil,
        totalDuration: Double = 0,
        chapterCount: Int = 0,
        chapters: [ListenerChapter] = [],
        authorName: String,
        authorProfileImageURL: String? = nil,
        wordCount: Int = 0
    ) {
        self.id = UUID()
        self.bookId = bookId
        self.authorId = authorId
        self.title = title
        self.bookDescription = description
        self.genre = genre
        self.coverImageURL = coverImageURL
        self.coverImagePath = coverImagePath
        self.audioFileURL = audioFileURL
        self.totalDuration = totalDuration
        self.chapterCount = chapterCount
        self.chapters = chapters
        self.authorName = authorName
        self.authorProfileImageURL = authorProfileImageURL
        self.publishedDate = Date()
        self.averageRating = 0.0
        self.totalRatings = 0
        self.totalListeners = 0
        self.totalPlays = 0
        self.totalViews = 0
        self.wordCount = wordCount
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        id = try container.decode(UUID.self, forKey: .id)
        bookId = try container.decode(UUID.self, forKey: .bookId)
        authorId = try container.decode(UUID.self, forKey: .authorId)
        title = try container.decode(String.self, forKey: .title)
        bookDescription = try container.decode(String.self, forKey: .bookDescription)
        genre = try container.decode(String.self, forKey: .genre)
        coverImageURL = try container.decodeIfPresent(String.self, forKey: .coverImageURL)
        coverImagePath = try container.decodeIfPresent(String.self, forKey: .coverImagePath)
        if coverImageURL == nil || coverImageURL?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == true {
            coverImageURL = coverImagePath
        }
        audioFileURL = try container.decodeIfPresent(String.self, forKey: .audioFileURL)
        totalDuration = try container.decodeIfPresent(Double.self, forKey: .totalDuration) ?? 0
        chapterCount = try container.decodeIfPresent(Int.self, forKey: .chapterCount) ?? 0

        if let decodedChapters = try? container.decodeIfPresent([ListenerChapter].self, forKey: .chapters) {
            chapters = decodedChapters
        } else if let chaptersJSONString = try container.decodeIfPresent(String.self, forKey: .chapters) {
            chapters = SupabasePublishedBook.decodeChapters(from: chaptersJSONString)
        } else {
            chapters = []
        }

        authorName = try container.decodeIfPresent(String.self, forKey: .authorName) ?? "Unknown Author"
        authorProfileImageURL = try container.decodeIfPresent(String.self, forKey: .authorProfileImageURL)

        if let date = try? container.decode(Date.self, forKey: .publishedDate) {
            publishedDate = date
        } else if let isoString = try? container.decode(String.self, forKey: .publishedDate),
                  let date = ISO8601DateFormatter().date(from: isoString) {
            publishedDate = date
        } else {
            publishedDate = Date()
        }

        averageRating = try container.decodeIfPresent(Double.self, forKey: .averageRating) ?? 0
        totalRatings = try container.decodeIfPresent(Int.self, forKey: .totalRatings) ?? 0
        totalListeners = try container.decodeIfPresent(Int.self, forKey: .totalListeners) ?? 0
        totalPlays = try container.decodeIfPresent(Int.self, forKey: .totalPlays) ?? 0
        totalViews = try container.decodeIfPresent(Int.self, forKey: .totalViews) ?? 0
        wordCount = try container.decodeIfPresent(Int.self, forKey: .wordCount) ?? 0
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(bookId, forKey: .bookId)
        try container.encode(authorId, forKey: .authorId)
        try container.encode(title, forKey: .title)
        try container.encode(bookDescription, forKey: .bookDescription)
        try container.encode(genre, forKey: .genre)
        try container.encodeIfPresent(coverImageURL, forKey: .coverImageURL)
        try container.encodeIfPresent(audioFileURL, forKey: .audioFileURL)
        try container.encode(totalDuration, forKey: .totalDuration)
        try container.encode(chapterCount, forKey: .chapterCount)
        try container.encode(chapters, forKey: .chapters)
        try container.encode(authorName, forKey: .authorName)
        try container.encodeIfPresent(authorProfileImageURL, forKey: .authorProfileImageURL)
        try container.encode(publishedDate, forKey: .publishedDate)
        try container.encode(averageRating, forKey: .averageRating)
        try container.encode(totalRatings, forKey: .totalRatings)
        try container.encode(totalListeners, forKey: .totalListeners)
        try container.encode(totalPlays, forKey: .totalPlays)
        try container.encode(totalViews, forKey: .totalViews)
        try container.encode(wordCount, forKey: .wordCount)
    }

    private static func decodeChapters(from jsonString: String) -> [ListenerChapter] {
        guard let jsonData = jsonString.data(using: .utf8) else { return [] }
        return (try? JSONDecoder().decode([ListenerChapter].self, from: jsonData)) ?? []
    }
}
