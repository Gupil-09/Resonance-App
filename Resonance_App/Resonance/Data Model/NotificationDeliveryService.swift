//
//  NotificationDeliveryService.swift
//  Resonance
//
//  Service for delivering in-app notifications to authors about verification decisions
//  and other important events.
//

import Foundation

/// Service responsible for creating and delivering in-app notifications to authors
class NotificationDeliveryService {
    
    static let shared = NotificationDeliveryService()
    
    private let authorDataModel = AuthorDataModelSupabase.shared
    private let supabase = SupabaseDataService.shared
    
    private init() {}
    
    // MARK: - Verification Notifications
    
    /// Notifies an author that their verification has been approved
    func notifyVerificationApproved(
        authorId: UUID,
        verificationId: UUID,
        bookId: UUID?,
        bookTitle: String
    ) async throws {
        let title = "Verification Approved! "
        let description = "Your book \"\(bookTitle)\" has been approved. You can now proceed with recording your audiobook."
        
        try await createNotification(
            authorId: authorId,
            type: AuthorActivityType.authorApproved,
            title: title,
            description: description,
            relatedVerificationId: verificationId,
            relatedBookId: bookId
        )
        
        // Post NotificationCenter event for real-time UI updates
        await MainActor.run {
            NotificationCenter.default.post(
                name: .authorVerificationStatusChanged,
                object: nil,
                userInfo: [
                    "authorId": authorId,
                    "status": AuthorVerificationStatus.verified,
                    "verificationId": verificationId
                ]
            )
        }
        
    }
    
    /// Notifies an author that their verification has been rejected
    func notifyVerificationRejected(
        authorId: UUID,
        verificationId: UUID,
        bookId: UUID?,
        bookTitle: String,
        adminNotes: String?
    ) async throws {
        let title = "Verification Requires Attention"
        let description: String
        
        if let notes = adminNotes, !notes.isEmpty {
            description = "Your verification for \"\(bookTitle)\" needs revision. Admin feedback: \(notes)"
        } else {
            description = "Your verification for \"\(bookTitle)\" needs revision. Please review the feedback and resubmit."
        }
        
        try await createNotification(
            authorId: authorId,
            type: AuthorActivityType.authorRejected,
            title: title,
            description: description,
            relatedVerificationId: verificationId,
            relatedBookId: bookId
        )
        
        // Post NotificationCenter event
        await MainActor.run {
            NotificationCenter.default.post(
                name: .authorVerificationStatusChanged,
                object: nil,
                userInfo: [
                    "authorId": authorId,
                    "status": AuthorVerificationStatus.rejected,
                    "verificationId": verificationId
                ]
            )
        }
        
    }
    
    /// Notifies an author that more information is required
    func notifyMoreInformationRequired(
        authorId: UUID,
        verificationId: UUID,
        bookId: UUID?,
        bookTitle: String,
        adminNotes: String?
    ) async throws {
        let title = "More Information Required"
        let description: String
        
        if let notes = adminNotes, !notes.isEmpty {
            description = "Additional information needed for \"\(bookTitle)\": \(notes)"
        } else {
            description = "Please provide additional information for \"\(bookTitle)\"."
        }
        
        try await createNotification(
            authorId: authorId,
            type: AuthorActivityType.verificationPending,
            title: title,
            description: description,
            relatedVerificationId: verificationId,
            relatedBookId: bookId
        )
        
    }
    
    // MARK: - Audiobook Generation Notifications
    
    /// Notifies an author that their audiobook has been generated
    func notifyAudiobookGenerated(
        authorId: UUID,
        bookId: UUID,
        bookTitle: String
    ) async throws {
        let title = "Audiobook Ready! "
        let description = "Your audiobook \"\(bookTitle)\" has been successfully generated and is ready to publish."
        
        try await createNotification(
            authorId: authorId,
            type: AuthorActivityType.audiobookGenerated,
            title: title,
            description: description,
            relatedVerificationId: nil,
            relatedBookId: bookId
        )
        
    }
    
    // MARK: - Private Helper Methods
    
    /// Creates a notification in the database
    private func createNotification(
        authorId: UUID,
        type: AuthorActivityType,
        title: String,
        description: String,
        relatedVerificationId: UUID?,
        relatedBookId: UUID?
    ) async throws {
        // Store in Supabase author_notifications table
        try await supabase.createAuthorNotification(
            authorId: authorId,
            notificationType: type.databaseValue,
            title: title,
            description: description,
            relatedVerificationId: relatedVerificationId,
            relatedBookId: relatedBookId
        )
    }
}
