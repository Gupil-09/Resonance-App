//
//  VerificationRepository.swift
//  Resonance
//
//  Created on 20/02/26.
//

import Foundation

// MARK: - Verification Repository Protocol
// This protocol defines the interface for verification data persistence
// Implementations can use local JSON files or remote database (Supabase)

protocol VerificationRepository {
    // Verification Requests
    func saveVerificationRequest(_ request: VerificationRequest) -> Bool
    func getVerificationRequests(status: AuthorVerificationStatus?) -> [VerificationRequest]
    func getVerificationRequest(by id: UUID) -> VerificationRequest?
    func updateVerificationRequestStatus(requestId: UUID, status: AuthorVerificationStatus) -> Bool
    
    // AI Analysis
    func addAIAnalysisResult(requestId: UUID, analysisResult: AIAnalysisResult) -> Bool
    
    // Admin Review
    func addAdminReview(requestId: UUID, adminReview: AdminReview) -> Bool
    
    // Admin Management
    func saveAdmin(_ admin: Admin) -> Bool
    func getAdmin(by id: UUID) -> Admin?
    func validateAdmin(email: String, password: String) -> Admin?
}

// MARK: - Local Verification Repository
// Uses JSON file storage (current implementation)
// TODO: Replace with SupabaseVerificationRepository when migrating to cloud

class LocalVerificationRepository: VerificationRepository {
    
    // Uses AdminDataModel for local JSON storage
    private let adminDataModel = AdminDataModel.shared
    
    func saveVerificationRequest(_ request: VerificationRequest) -> Bool {
        // AdminDataModel.shared.createVerificationRequest already saves to JSON
        return true
    }
    
    func getVerificationRequests(status: AuthorVerificationStatus?) -> [VerificationRequest] {
        return adminDataModel.getVerificationRequests(status: status)
    }
    
    func getVerificationRequest(by id: UUID) -> VerificationRequest? {
        return adminDataModel.getVerificationRequest(by: id)
    }
    
    func updateVerificationRequestStatus(requestId: UUID, status: AuthorVerificationStatus) -> Bool {
        adminDataModel.updateVerificationRequestStatus(requestId: requestId, status: status)
        return true
    }
    
    func addAIAnalysisResult(requestId: UUID, analysisResult: AIAnalysisResult) -> Bool {
        adminDataModel.addAIAnalysisResult(requestId: requestId, analysisResult: analysisResult)
        return true
    }
    
    func addAdminReview(requestId: UUID, adminReview: AdminReview) -> Bool {
        adminDataModel.addAdminReview(requestId: requestId, adminReview: adminReview)
        return true
    }
    
    func saveAdmin(_ admin: Admin) -> Bool {
        adminDataModel.createAdmin(admin)
        return true
    }
    
    func getAdmin(by id: UUID) -> Admin? {
        return adminDataModel.getAdmin(by: id)
    }
    
    func validateAdmin(email: String, password: String) -> Admin? {
        return adminDataModel.validateAdmin(email: email, password: password)
    }
}

// MARK: - Supabase Verification Repository (Active Implementation)

class SupabaseVerificationRepository: VerificationRepository {
    
    /// AdminDataModel is now Supabase-backed, so all calls go through it.
    private let model = AdminDataModel.shared
    
    func saveVerificationRequest(_ request: VerificationRequest) -> Bool {
        // AdminDataModel.createVerificationRequest handles Supabase persistence
        let _ = model.createVerificationRequest(
            authorId: request.authorId,
            authorName: request.authorName,
            email: request.email,
            documents: request.documents
        )
        return true
    }
    
    func getVerificationRequests(status: AuthorVerificationStatus?) -> [VerificationRequest] {
        return model.getVerificationRequests(status: status)
    }
    
    func getVerificationRequest(by id: UUID) -> VerificationRequest? {
        return model.getVerificationRequest(by: id)
    }
    
    func updateVerificationRequestStatus(requestId: UUID, status: AuthorVerificationStatus) -> Bool {
        model.updateVerificationRequestStatus(requestId: requestId, status: status)
        return true
    }
    
    func addAIAnalysisResult(requestId: UUID, analysisResult: AIAnalysisResult) -> Bool {
        model.addAIAnalysisResult(requestId: requestId, analysisResult: analysisResult)
        return true
    }
    
    func addAdminReview(requestId: UUID, adminReview: AdminReview) -> Bool {
        model.addAdminReview(requestId: requestId, adminReview: adminReview)
        return true
    }
    
    func saveAdmin(_ admin: Admin) -> Bool {
        model.createAdmin(admin)
        return true
    }
    
    func getAdmin(by id: UUID) -> Admin? {
        return model.getAdmin(by: id)
    }
    
    func validateAdmin(email: String, password: String) -> Admin? {
        return model.validateAdmin(email: email, password: password)
    }
    
    /// Async variant for callers that can await
    func validateAdminAsync(email: String, password: String) async throws -> Admin? {
        return try await model.validateAdminAsync(email: email, password: password)
    }
    
    /// Async: fetch fresh verification requests from Supabase
    func getVerificationRequestsAsync(status: AuthorVerificationStatus? = nil) async throws -> [VerificationRequest] {
        return try await model.getVerificationRequestsAsync(status: status)
    }
}
