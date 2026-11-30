//
//  AnalyticsService.swift
//  Resonance
//
//  Provides analytics event tracking and retrieval via Supabase.
//  Every play, view, listening session, etc. is logged as an event row.
//  The analytics_daily table is auto-aggregated by a Postgres function/trigger.
//

import Foundation

final class AnalyticsService {

    static let shared = AnalyticsService()
    private let supabase = SupabaseDataService.shared

    private init() {}

    // MARK: - Event Logging

    /// Call when a user opens a book detail page.
    func trackBookView(publishedBookId: UUID, authorId: UUID, userId: UUID? = nil) async {
        let resolvedBookId = await resolvedPublishedBookId(from: publishedBookId)
        try? await supabase.logAnalyticsEvent(
            eventType: "book_view",
            userId: resolvedUserId(preferred: userId),
            publishedBookId: resolvedBookId,
            authorId: authorId,
            countryCode: currentCountryCode()
        )
    }

    /// Call when playback starts.
    func trackBookPlay(publishedBookId: UUID, authorId: UUID, userId: UUID? = nil) async {
        let resolvedBookId = await resolvedPublishedBookId(from: publishedBookId)
        try? await supabase.logAnalyticsEvent(
            eventType: "book_play",
            userId: resolvedUserId(preferred: userId),
            publishedBookId: resolvedBookId,
            authorId: authorId,
            countryCode: currentCountryCode()
        )
    }

    /// Call when a listening session ends (pause, stop, or app background).
    func trackListeningSession(publishedBookId: UUID, authorId: UUID, userId: UUID? = nil, durationSeconds: Double) async {
        let resolvedBookId = await resolvedPublishedBookId(from: publishedBookId)
        try? await supabase.logAnalyticsEvent(
            eventType: "listening_session",
            userId: resolvedUserId(preferred: userId),
            publishedBookId: resolvedBookId,
            authorId: authorId,
            durationSeconds: durationSeconds,
            countryCode: currentCountryCode()
        )
    }

    /// Call when a listener finishes the entire audiobook.
    func trackBookCompleted(publishedBookId: UUID, authorId: UUID, userId: UUID? = nil) async {
        let resolvedBookId = await resolvedPublishedBookId(from: publishedBookId)
        try? await supabase.logAnalyticsEvent(
            eventType: "book_completed",
            userId: resolvedUserId(preferred: userId),
            publishedBookId: resolvedBookId,
            authorId: authorId,
            countryCode: currentCountryCode()
        )
    }

    /// Call when a listener rates a book.
    func trackBookRated(publishedBookId: UUID, authorId: UUID, userId: UUID? = nil, rating: Double) async {
        let resolvedBookId = await resolvedPublishedBookId(from: publishedBookId)
        try? await supabase.logAnalyticsEvent(
            eventType: "book_rated",
            userId: resolvedUserId(preferred: userId),
            publishedBookId: resolvedBookId,
            authorId: authorId,
            metadata: ["rating": String(rating)],
            countryCode: currentCountryCode()
        )
    }

    /// Call when a listener follows an author.
    func trackAuthorFollowed(authorId: UUID, userId: UUID? = nil) async {
        try? await supabase.logAnalyticsEvent(
            eventType: "author_followed",
            userId: resolvedUserId(preferred: userId),
            authorId: authorId,
            countryCode: currentCountryCode()
        )
    }

    /// Call when a listener unfollows an author.
    func trackAuthorUnfollowed(authorId: UUID, userId: UUID? = nil) async {
        try? await supabase.logAnalyticsEvent(
            eventType: "author_unfollowed",
            userId: resolvedUserId(preferred: userId),
            authorId: authorId
        )
    }

    /// Call when a listener adds a book to their library.
    func trackBookAddedToLibrary(publishedBookId: UUID, authorId: UUID, userId: UUID? = nil) async {
        let resolvedBookId = await resolvedPublishedBookId(from: publishedBookId)
        try? await supabase.logAnalyticsEvent(
            eventType: "book_added_to_library",
            userId: resolvedUserId(preferred: userId),
            publishedBookId: resolvedBookId,
            authorId: authorId
        )
    }

    /// Call when a search is performed.
    func trackSearch(userId: UUID? = nil, query: String) async {
        try? await supabase.logAnalyticsEvent(
            eventType: "search_performed",
            userId: resolvedUserId(preferred: userId),
            metadata: ["query": query]
        )
    }

    // MARK: - Analytics Retrieval (Author Dashboard)

    /// Returns daily snapshots for the author's analytics dashboard.
    func getDailyAnalytics(authorId: UUID, days: Int) async throws -> [SupabaseDataService.AnalyticsDailyRow] {
        return try await supabase.getDailyAnalytics(authorId: authorId, days: days)
    }

    /// Calculates the growth rate for a metric over a given period.
    func calculateGrowthRate(snapshots: [SupabaseDataService.AnalyticsDailyRow], metric: String) -> Double {
        guard snapshots.count >= 2 else { return 0 }

        let firstHalf = snapshots.prefix(snapshots.count / 2)
        let secondHalf = snapshots.suffix(snapshots.count / 2)

        let extractValue: (SupabaseDataService.AnalyticsDailyRow) -> Double = { row in
            switch metric {
            case "plays": return Double(row.plays)
            case "listeners": return Double(row.uniqueListeners)
            case "views": return Double(row.bookViews)
            case "followers": return Double(row.newFollowers)
            default: return 0
            }
        }

        let firstTotal = firstHalf.reduce(0.0) { $0 + extractValue($1) }
        let secondTotal = secondHalf.reduce(0.0) { $0 + extractValue($1) }

        guard firstTotal > 0 else { return secondTotal > 0 ? 100.0 : 0 }
        return ((secondTotal - firstTotal) / firstTotal) * 100.0
    }

    /// Aggregates country data from daily snapshots.
    func getTopCountries(snapshots: [SupabaseDataService.AnalyticsDailyRow], limit: Int = 5) -> [(country: String, count: Int)] {
        var countryTotals: [String: Int] = [:]

        for row in snapshots {
            if let countries = row.countries {
                for (code, count) in countries {
                    countryTotals[code, default: 0] += count
                }
            }
        }

        return countryTotals
            .sorted { $0.value > $1.value }
            .prefix(limit)
            .map { (country: $0.key, count: $0.value) }
    }

    // MARK: - Helpers

    private func currentCountryCode() -> String? {
        // Country analytics disabled per product requirement.
        return nil
    }

    private func resolvedUserId(preferred userId: UUID?) -> UUID? {
        if let currentUserId = UserDataModelSupabase.shared.cachedCurrentUser?.id {
            return currentUserId
        }
        if let localUserId = UserDataModel.shared.getCurrentUser()?.id {
            return localUserId
        }
        return userId
    }

    private func resolvedPublishedBookId(from candidate: UUID) async -> UUID {
        if let cachedMatch = ListenerDataModelSupabase.shared.cachedPublishedBooks.first(where: { $0.id == candidate }) {
            return cachedMatch.id
        }
        if let cachedMatch = ListenerDataModelSupabase.shared.cachedPublishedBooks.first(where: { $0.bookId == candidate }) {
            return cachedMatch.id
        }
        if let remoteMatch = try? await supabase.getPublishedBook(byBookId: candidate) {
            return remoteMatch.id
        }
        if let remoteMatch = try? await supabase.getPublishedBook(byId: candidate) {
            return remoteMatch.id
        }
        return candidate
    }
}
