//
//  AdminDataModel.swift
//  Resonance-App
//
//  Created by Your Name on 11/11/25.
//

import Foundation

// MARK: - Admin Data Models

struct Admin: Equatable, Codable {
    let id: UUID
    var userId: UUID
    var email: String
    var fullName: String
    var role: UserRole
    var createdAt: Date
    var lastLoginDate: Date?
    var profileImageURL: String?
    
    init(id: UUID = UUID(), userId: UUID, email: String, fullName: String, profileImageURL: String? = nil) {
        self.id = id
        self.userId = userId
        self.email = email
        self.fullName = fullName
        self.role = .admin
        self.createdAt = Date()
        self.lastLoginDate = Date()
        self.profileImageURL = profileImageURL
    }
    
    static func ==(lhs: Admin, rhs: Admin) -> Bool {
        return lhs.id == rhs.id
    }
}

struct VerificationRequest: Equatable, Codable {
    let id: UUID
    var authorId: UUID
    var relatedBookId: UUID?
    var bookTitle: String?
    var authorName: String
    var email: String
    var submissionDate: Date
    var verificationStatus: AuthorVerificationStatus
    var documents: [VerificationDocument]
    var aiAnalysisResult: AIAnalysisResult?
    var adminReview: AdminReview?
    
    init(authorId: UUID, authorName: String, email: String, documents: [VerificationDocument]) {
        self.id = UUID()
        self.authorId = authorId
        self.relatedBookId = nil
        self.bookTitle = nil
        self.authorName = authorName
        self.email = email
        self.submissionDate = Date()
        self.verificationStatus = .documentsSubmitted
        self.documents = documents
        self.aiAnalysisResult = nil
        self.adminReview = nil
    }

    init(
        id: UUID,
        authorId: UUID,
        relatedBookId: UUID? = nil,
        bookTitle: String? = nil,
        authorName: String,
        email: String,
        submissionDate: Date,
        verificationStatus: AuthorVerificationStatus,
        documents: [VerificationDocument] = [],
        aiAnalysisResult: AIAnalysisResult? = nil,
        adminReview: AdminReview? = nil
    ) {
        self.id = id
        self.authorId = authorId
        self.relatedBookId = relatedBookId
        self.bookTitle = bookTitle
        self.authorName = authorName
        self.email = email
        self.submissionDate = submissionDate
        self.verificationStatus = verificationStatus
        self.documents = documents
        self.aiAnalysisResult = aiAnalysisResult
        self.adminReview = adminReview
    }
    
    static func ==(lhs: VerificationRequest, rhs: VerificationRequest) -> Bool {
        return lhs.id == rhs.id
    }
}

struct VerificationDocument: Equatable, Codable {
    let id: UUID
    var documentType: VerificationDocumentType
    var documentPath: String
    var documentURL: URL?
    var description: String?
    
    init(documentType: VerificationDocumentType, documentPath: String, description: String? = nil) {
        self.id = UUID()
        self.documentType = documentType
        self.documentPath = documentPath
        self.description = description
    }
}

enum VerificationDocumentType: String, Codable {
    case identityCard
    case passport
    case driverLicense
    case addressProof
    case ownershipDocument
    case bookCover
    case copyrightPage
    case other
    
    var displayName: String {
        switch self {
        case .identityCard:
            return "Identity Card"
        case .passport:
            return "Passport"
        case .driverLicense:
            return "Driver License"
        case .addressProof:
            return "Address Proof"
        case .ownershipDocument:
            return "Ownership Document"
        case .bookCover:
            return "Book Cover"
        case .copyrightPage:
            return "Copyright Page"
        case .other:
            return "Other"
        }
    }
}

struct AIAnalysisResult: Equatable, Codable {
    let id: UUID
    var analysisDate: Date
    var documentQualityScore: Double
    var faceMatchScore: Double
    var documentAuthenticityScore: Double
    var overallScore: Double
    var findings: [String]
    var recommendations: [String]
    var confidenceLevel: AIAnalysisConfidence
    
    init(
        documentQualityScore: Double,
        faceMatchScore: Double,
        documentAuthenticityScore: Double,
        findings: [String],
        recommendations: [String]
    ) {
        self.id = UUID()
        self.analysisDate = Date()
        self.documentQualityScore = documentQualityScore
        self.faceMatchScore = faceMatchScore
        self.documentAuthenticityScore = documentAuthenticityScore
        self.overallScore = (documentQualityScore + faceMatchScore + documentAuthenticityScore) / 3
        self.findings = findings
        self.recommendations = recommendations
        self.confidenceLevel = AIAnalysisResult.calculateConfidence(from: self.overallScore)
    }
    
    private static func calculateConfidence(from score: Double) -> AIAnalysisConfidence {
        switch score {
        case 0...30:
            return .low
        case 31...70:
            return .medium
        case 71...100:
            return .high
        default:
            return .medium
        }
    }
    
    static func ==(lhs: AIAnalysisResult, rhs: AIAnalysisResult) -> Bool {
        return lhs.id == rhs.id
    }
}

enum AIAnalysisConfidence: String, Codable {
    case low
    case medium
    case high
    
    var displayName: String {
        switch self {
        case .low:
            return "Low"
        case .medium:
            return "Medium"
        case .high:
            return "High"
        }
    }
    
    var color: String {
        switch self {
        case .low:
            return "#FF6B6B" // Red
        case .medium:
            return "#FFD166" // Yellow
        case .high:
            return "#06D6A0" // Green
        }
    }
}

struct AdminReview: Equatable, Codable {
    let id: UUID
    var adminId: UUID
    var reviewDate: Date
    var decision: AdminDecision
    var notes: String?
    var adminName: String
    
    init(adminId: UUID, decision: AdminDecision, notes: String? = nil, adminName: String) {
        self.id = UUID()
        self.adminId = adminId
        self.reviewDate = Date()
        self.decision = decision
        self.notes = notes
        self.adminName = adminName
    }
    
    static func ==(lhs: AdminReview, rhs: AdminReview) -> Bool {
        return lhs.id == rhs.id
    }
}

enum AdminDecision: String, Codable {
    case approve
    case reject
    case requestMoreInformation
    
    var displayName: String {
        switch self {
        case .approve:
            return "Approve"
        case .reject:
            return "Reject"
        case .requestMoreInformation:
            return "Request More Information"
        }
    }
    
    var color: String {
        switch self {
        case .approve:
            return "#06D6A0" // Green
        case .reject:
            return "#FF6B6B" // Red
        case .requestMoreInformation:
            return "#118AB2" // Blue
        }
    }
}

// MARK: - Admin Data Management (Supabase-backed)

class AdminDataModel {
    
    static let shared = AdminDataModel()
    
    // In-memory cache – synced with Supabase asynchronously
    private var admins: [Admin] = []
    private var currentAdminId: UUID?
    private var verificationRequests: [VerificationRequest] = []
    
    private let service = SupabaseDataService.shared
    
    private init() {
        // Kick off async load from Supabase
        Task { await refreshFromSupabase() }
    }
    
    // MARK: - Supabase Sync
    
    /// Pulls latest verification requests from Supabase into the memory cache.
    func refreshFromSupabase() async {
        do {
            let supabaseRequests = try await service.getVerificationRequests()
            var mappedRequests: [VerificationRequest] = []
            for sr in supabaseRequests {
                let aiResult = try? await service.getAIAnalysisResult(requestId: sr.id)
            let request = VerificationRequest(
                id: sr.id,
                authorId: sr.authorId,
                relatedBookId: sr.bookId,
                bookTitle: sr.bookTitle,
                authorName: sr.authorName ?? "",
                email: sr.email ?? "",
                submissionDate: sr.submittedAt ?? Date(),
                verificationStatus: decodeVerificationStatus(sr.status),
                documents: [],
                aiAnalysisResult: mapAIAnalysisResult(aiResult)
            )
            mappedRequests.append(request)
        }
            self.verificationRequests = mappedRequests
        } catch {
        }
    }
    
    // MARK: - Admin Management
    
    func getCurrentAdmin() -> Admin? {
        guard let currentAdminId = currentAdminId else { return nil }
        return admins.first { $0.id == currentAdminId }
    }
    
    func setCurrentAdmin(_ admin: Admin) {
        currentAdminId = admin.id
    }

    private func cacheAdmin(_ admin: Admin) {
        if let index = admins.firstIndex(where: {
            $0.id == admin.id ||
            $0.userId == admin.userId ||
            $0.email.caseInsensitiveCompare(admin.email) == .orderedSame
        }) {
            admins[index] = admin
        } else {
            admins.append(admin)
        }
    }

    private func mapSupabaseAdmin(_ admin: SupabaseDataService.SupabaseAdmin) -> Admin {
        var mapped = Admin(
            id: admin.id,
            userId: admin.userId,
            email: admin.email,
            fullName: admin.fullName,
            profileImageURL: admin.profileImageURL
        )
        mapped.createdAt = admin.createdAt ?? mapped.createdAt
        mapped.lastLoginDate = admin.lastLoginDate
        mapped.role = .admin
        return mapped
    }

    /// Ensures there is a row in `public.admins` for the logged-in admin account.
    /// This is required by RLS to read verification queues.
    @discardableResult
    func ensureAdminRecordExists(for user: User) async -> Admin? {
        do {
            var candidateUserIds: [UUID] = []

            if let authUserId = await SupabaseAuthService.shared.getCurrentAuthUserId() {
                candidateUserIds.append(authUserId)
            }
            if !candidateUserIds.contains(user.id) {
                candidateUserIds.append(user.id)
            }

            for candidate in candidateUserIds {
                if let existing = try await service.getAdmin(byUserId: candidate) {
                    let mapped = mapSupabaseAdmin(existing)
                    cacheAdmin(mapped)
                    setCurrentAdmin(mapped)
                    return mapped
                }
            }

            for candidate in candidateUserIds {
                do {
                    try await service.createAdmin(userId: candidate, email: user.email, fullName: user.fullName)
                    break
                } catch {
                    continue
                }
            }

            for candidate in candidateUserIds {
                if let existing = try await service.getAdmin(byUserId: candidate) {
                    let mapped = mapSupabaseAdmin(existing)
                    cacheAdmin(mapped)
                    setCurrentAdmin(mapped)
                    return mapped
                }
            }
        } catch {
        }

        let fallback = Admin(userId: user.id, email: user.email, fullName: user.fullName)
        cacheAdmin(fallback)
        setCurrentAdmin(fallback)
        return fallback
    }
    
    /// Validate admin credentials via Supabase Auth + admins table
    func validateAdminAsync(email: String, password: String) async throws -> Admin? {
        let user = try await SupabaseAuthService.shared.adminSignIn(email: email, password: password)
        let admin = await ensureAdminRecordExists(for: user) ?? Admin(userId: user.id, email: user.email, fullName: user.fullName)
        cacheAdmin(admin)
        setCurrentAdmin(admin)
        return admin
    }
    
    /// Legacy synchronous stub – returns cached admin only (for backwards compat)
    func validateAdmin(email: String, password: String) -> Admin? {
        return admins.first(where: { $0.email == email })
    }
    
    func createAdmin(_ admin: Admin, password: String = "password") {
        admins.append(admin)
        Task {
            try? await service.createAdmin(userId: admin.userId, email: admin.email, fullName: admin.fullName)
        }
    }
    
    func getAdmin(by id: UUID) -> Admin? {
        return admins.first { $0.id == id }
    }
    
    func updateAdmin(_ admin: Admin) {
        if let index = admins.firstIndex(where: { $0.id == admin.id }) {
            admins[index] = admin
        }
    }
    
    /// Legacy synchronous login – returns cached admin. Use loginAsync for real auth.
    func login(email: String, password: String) -> Admin? {
        return admins.first(where: { $0.email == email })
    }
    
    /// Async login via Supabase Auth
    func loginAsync(email: String, password: String) async throws -> Admin {
        guard let admin = try await validateAdminAsync(email: email, password: password) else {
            throw NSError(domain: "AdminDataModel", code: 401, userInfo: [NSLocalizedDescriptionKey: "Invalid admin credentials"])
        }
        return admin
    }
    
    func addAdmin(email: String, fullName: String) -> Admin {
        let admin = Admin(userId: UUID(), email: email, fullName: fullName)
        admins.append(admin)
        Task {
            try? await service.createAdmin(userId: admin.userId, email: admin.email, fullName: admin.fullName)
        }
        return admin
    }
    
    func getAllAdmins() -> [Admin] {
        return admins
    }
    
    // MARK: - Verification Request Management
    
    func createVerificationRequest(authorId: UUID, authorName: String, email: String, documents: [VerificationDocument]) -> VerificationRequest {
        let request = VerificationRequest(authorId: authorId, authorName: authorName, email: email, documents: documents)
        verificationRequests.append(request)
        
        // Persist to Supabase
        Task {
            let requestId = try await service.createVerificationRequest(
                authorId: authorId,
                authorName: authorName,
                email: email,
                penName: nil
            )
            // Upload documents
            for doc in documents {
                try? await service.addVerificationDocument(
                    requestId: requestId,
                    documentType: doc.documentType.rawValue,
                    filePath: doc.documentPath,
                    fileURL: doc.documentURL?.absoluteString
                )
            }
        }
        
        return request
    }
    
    func getVerificationRequests(status: AuthorVerificationStatus? = nil) -> [VerificationRequest] {
        if let status = status {
            return verificationRequests.filter { $0.verificationStatus == status }
        }
        return verificationRequests
    }
    
    /// Async version that fetches fresh data from Supabase
    func getVerificationRequestsAsync(status: AuthorVerificationStatus? = nil) async throws -> [VerificationRequest] {
        var activeUser = UserDataModelSupabase.shared.cachedCurrentUser
        if activeUser == nil {
            activeUser = try? await UserDataModelSupabase.shared.getCurrentUser()
        }

        if let activeUser, activeUser.role == .admin {
            _ = await ensureAdminRecordExists(for: activeUser)
        }

        var supabaseRequests = try await service.getVerificationRequests(status: status?.databaseValue)
        if supabaseRequests.isEmpty, let activeUser, activeUser.role == .admin {
            // Retry once after ensuring admin row to recover from first-login race.
            _ = await ensureAdminRecordExists(for: activeUser)
            supabaseRequests = try await service.getVerificationRequests(status: status?.databaseValue)
        }

        var mapped: [VerificationRequest] = []
        for sr in supabaseRequests {
            let aiResult = try? await service.getAIAnalysisResult(requestId: sr.id)
            let request = VerificationRequest(
                id: sr.id,
                authorId: sr.authorId,
                relatedBookId: sr.bookId,
                bookTitle: sr.bookTitle,
                authorName: sr.authorName ?? "",
                email: sr.email ?? "",
                submissionDate: sr.submittedAt ?? Date(),
                verificationStatus: decodeVerificationStatus(sr.status),
                documents: [],
                aiAnalysisResult: mapAIAnalysisResult(aiResult)
            )
            mapped.append(request)
        }

        // Merge with cached local state to avoid reverting just-decided approvals/rejections
        // while Supabase updates propagate.
        let cached = verificationRequests
        var merged: [VerificationRequest] = mapped.map { remote in
            if let local = cached.first(where: { $0.id == remote.id }) {
                if local.verificationStatus.isFinal && !remote.verificationStatus.isFinal {
                    return local
                }
            }
            return remote
        }

        // Keep locally created requests that haven't synced yet.
        for local in cached where !merged.contains(where: { $0.id == local.id }) {
            merged.append(local)
        }

        self.verificationRequests = merged
        return merged
    }

    // MARK: - Housekeeping

    /// Force-refreshes verification requests from Supabase and clears local cache first.
    func forceReloadReviews() async {
        verificationRequests.removeAll()
        await refreshFromSupabase()
        NotificationCenter.default.post(name: .adminVerificationDecisionMade, object: nil)
    }
    
    func getVerificationRequest(for authorId: UUID) -> VerificationRequest? {
        return verificationRequests.first { $0.authorId == authorId }
    }
    
    func updateVerificationRequestStatus(requestId: UUID, status: AuthorVerificationStatus) {
        if let index = verificationRequests.firstIndex(where: { $0.id == requestId }) {
            verificationRequests[index].verificationStatus = status
        }
        Task {
            do {
                try await service.updateVerificationRequestStatus(requestId: requestId, status: status.databaseValue)
            } catch {
            }
        }
    }
    
    func addAIAnalysisResult(requestId: UUID, analysisResult: AIAnalysisResult) {
        if let index = verificationRequests.firstIndex(where: { $0.id == requestId }) {
            verificationRequests[index].aiAnalysisResult = analysisResult
            if analysisResult.overallScore >= 70 {
                verificationRequests[index].verificationStatus = .adminReviewPending
            } else {
                verificationRequests[index].verificationStatus = .rejected
            }
        }
        Task {
            do {
                try await service.addAIAnalysisResult(
                    requestId: requestId,
                    overallScore: analysisResult.overallScore,
                    confidenceLevel: analysisResult.confidenceLevel.rawValue,
                    faceMatchScore: analysisResult.faceMatchScore,
                    documentQualityScore: analysisResult.documentQualityScore,
                    documentAuthenticityScore: analysisResult.documentAuthenticityScore,
                    findings: analysisResult.findings
                )
                let newStatus = analysisResult.overallScore >= 70
                    ? AuthorVerificationStatus.adminReviewPending.databaseValue
                    : AuthorVerificationStatus.rejected.databaseValue
                try await service.updateVerificationRequestStatus(requestId: requestId, status: newStatus)
            } catch {
            }
        }
    }
    
    func addAdminReview(requestId: UUID, adminReview: AdminReview) {
        if let index = verificationRequests.firstIndex(where: { $0.id == requestId }) {
            verificationRequests[index].adminReview = adminReview
            
            switch adminReview.decision {
            case .approve:
                verificationRequests[index].verificationStatus = .verified
            case .reject:
                verificationRequests[index].verificationStatus = .rejected
            case .requestMoreInformation:
                verificationRequests[index].verificationStatus = .adminReviewPending
            }
        }
        Task {
            do {
                try await service.addAdminReview(
                    requestId: requestId,
                    adminId: adminReview.adminId,
                    decision: adminReview.decision.rawValue,
                    notes: adminReview.notes
                )
                let finalStatus: String
                switch adminReview.decision {
                case .approve: finalStatus = AuthorVerificationStatus.verified.databaseValue
                case .reject: finalStatus = AuthorVerificationStatus.rejected.databaseValue
                case .requestMoreInformation: finalStatus = AuthorVerificationStatus.adminReviewPending.databaseValue
                }
                try await service.updateVerificationRequestStatus(requestId: requestId, status: finalStatus)
            } catch {
            }
        }
    }
    
    func getVerificationRequest(by id: UUID) -> VerificationRequest? {
        return verificationRequests.first { $0.id == id }
    }

    private func decodeVerificationStatus(_ rawStatus: String) -> AuthorVerificationStatus {
        let escaped = rawStatus.replacingOccurrences(of: "\"", with: "\\\"")
        let wrapped = "\"\(escaped)\""
        guard let data = wrapped.data(using: .utf8),
              let decoded = try? JSONDecoder().decode(AuthorVerificationStatus.self, from: data) else {
            return .notStarted
        }
        return decoded
    }

    private func mapAIAnalysisResult(_ remote: SupabaseDataService.SupabaseAIAnalysisResult?) -> AIAnalysisResult? {
        guard let remote else { return nil }

        return AIAnalysisResult(
            documentQualityScore: remote.documentQualityScore,
            faceMatchScore: remote.faceMatchScore,
            documentAuthenticityScore: remote.documentAuthenticityScore,
            findings: remote.findings ?? [],
            recommendations: remote.recommendations ?? []
        )
    }
}
