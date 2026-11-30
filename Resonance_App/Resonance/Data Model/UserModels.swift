//
//  UserRole.swift
//  Resonance-App
//
//  Created by srishti  on 11/11/25.
//

import Foundation


// MARK: - User Role - Author,Listener

enum UserRole: String, Codable, CaseIterable {
    case author = "Author"
    case listener = "Listener"
    case admin = "Admin"

    var databaseValue: String {
        switch self {
        case .author:
            return "author"
        case .listener:
            return "listener"
        case .admin:
            return "admin"
        }
    }

    static func fromDatabaseValue(_ value: String) -> UserRole? {
        let normalized = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch normalized {
        case "author":
            return .author
        case "listener":
            return .listener
        case "admin":
            return .admin
        default:
            return nil
        }
    }
}

// MARK: - Sign Up Form

struct SignUpForm {
    var fullName: String
    var email: String
    var password: String
    var confirmPassword: String
    
    init(fullName: String = "", email: String = "", password: String = "", confirmPassword: String = "") {
        self.fullName = fullName
        self.email = email
        self.password = password
        self.confirmPassword = confirmPassword
    }
}

// MARK: - Login Form

struct LoginForm {
    var email: String
    var password: String
    
    init(email: String = "", password: String = "") {
        self.email = email
        self.password = password
    }
}

struct User: Equatable, Codable {
    let id: UUID
    var email: String
    var fullName: String
    var role: UserRole
    var createdAt: Date
    var profileImageURL: String?
    /// Tracks whether this user has already completed one-time identity verification.
    /// Once true, author login should not show the identity gate again.
    var hasCompletedAuthorVerification: Bool
    /// Indicates whether this is a guest user (temporary, not persisted to Supabase).
    /// Guest users have limited access and can only listen to 6 audiobooks.
    var isGuest: Bool

    // Maps Swift camelCase property names to the snake_case column names used in Supabase/PostgreSQL
    enum CodingKeys: String, CodingKey {
        case id
        case email
        case fullName                       = "full_name"
        case role
        case createdAt                      = "created_at"
        case profileImageURL                = "profile_image_url"
        case hasCompletedAuthorVerification = "has_completed_author_verification"
        case isGuest                        = "is_guest"
    }

    // Custom decoder: handles missing DB columns (e.g. has_completed_author_verification)
    // and case variations in the role value (DB stores lowercase or capitalized).
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id            = try container.decode(UUID.self,   forKey: .id)
        email         = try container.decode(String.self, forKey: .email)
        fullName      = try container.decode(String.self, forKey: .fullName)
        createdAt     = try container.decode(Date.self,   forKey: .createdAt)
        profileImageURL = try container.decodeIfPresent(String.self, forKey: .profileImageURL)
        // Default false: column may not exist on older DB schemas
        hasCompletedAuthorVerification = try container.decodeIfPresent(Bool.self, forKey: .hasCompletedAuthorVerification) ?? false
        // Default false: regular users are not guests
        isGuest = try container.decodeIfPresent(Bool.self, forKey: .isGuest) ?? false

        // Handle lowercase DB values and legacy capitalized values.
        let rawRole = try container.decode(String.self, forKey: .role)
        role = UserRole.fromDatabaseValue(rawRole)
            ?? UserRole(rawValue: rawRole)
            ?? UserRole(rawValue: rawRole.capitalized)
            ?? .listener
    }

    init(email: String, fullName: String, role: UserRole, profileImageURL: String? = nil) {
        self.id = UUID()
        self.email = email
        self.fullName = fullName
        self.role = role
        self.createdAt = Date()
        self.profileImageURL = profileImageURL
        self.hasCompletedAuthorVerification = false
        self.isGuest = false
    }
    
    // Factory method for creating guest users
    static func createGuestUser() -> User {
        return User(
            id: UUID(),
            email: "guest@resonance.app",
            fullName: "Guest User",
            role: .listener,
            createdAt: Date(),
            profileImageURL: nil,
            hasCompletedAuthorVerification: false,
            isGuest: true
        )
    }
    
    // Private initializer for full control (used by createGuestUser)
    private init(id: UUID, email: String, fullName: String, role: UserRole, createdAt: Date, profileImageURL: String?, hasCompletedAuthorVerification: Bool, isGuest: Bool) {
        self.id = id
        self.email = email
        self.fullName = fullName
        self.role = role
        self.createdAt = createdAt
        self.profileImageURL = profileImageURL
        self.hasCompletedAuthorVerification = hasCompletedAuthorVerification
        self.isGuest = isGuest
    }

    static func ==(lhs: User, rhs: User) -> Bool {
        return lhs.id == rhs.id
    }
}

// MARK: - User Data

class UserDataModel {
    
    static let shared = UserDataModel()  
    
    private let documentsDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
    private let archiveURL: URL
    
    private var users: [User] = []
    private var currentUserId: UUID?
    
    private init() {
        archiveURL = documentsDirectory.appendingPathComponent("users").appendingPathExtension("json")
        loadUsers()
    }
    
    // MARK: - Public Methods
    
    func getCurrentUser() -> User? {
        if let supabaseUser = UserDataModelSupabase.shared.cachedCurrentUser {
            upsertLocalUser(supabaseUser)
            currentUserId = supabaseUser.id
            migrateAuthorPenNameIfNeeded(to: supabaseUser)
            AuthorDataModel.shared.reconcileLocalCache(for: supabaseUser)
            saveUsers()
            return supabaseUser
        }

        guard let currentUserId = currentUserId else { return nil }
        guard let user = users.first(where: { $0.id == currentUserId }) else { return nil }
        migrateAuthorPenNameIfNeeded(to: user)
        AuthorDataModel.shared.reconcileLocalCache(for: user)
        return user
    }
    
    func setCurrentUser(_ user: User) {
        upsertLocalUser(user)
        currentUserId = user.id
        migrateAuthorPenNameIfNeeded(to: user)
        AuthorDataModel.shared.reconcileLocalCache(for: user)
        saveUsers()
    }
    
    func createUser(email: String, fullName: String, role: UserRole) -> User {
        let user = User(email: email, fullName: fullName, role: role)
        users.append(user)
        currentUserId = user.id
        saveUsers()
        return user
    }
    
    func updateUser(_ user: User) {
        if let index = users.firstIndex(where: { $0.id == user.id }) {
            users[index] = user
            saveUsers()
            // Sync to Supabase
            Task {
                try? await UserDataModelSupabase.shared.updateUserInSupabase(user)
            }
        } 
    }
    
    func getUserByEmail(_ email: String) -> User? {
        return users.first { $0.email.lowercased() == email.lowercased() }
    }
    
    func getUser(by id: UUID) -> User? {
        if let supabaseUser = UserDataModelSupabase.shared.cachedCurrentUser,
           supabaseUser.id == id {
            upsertLocalUser(supabaseUser)
            currentUserId = supabaseUser.id
            saveUsers()
            return supabaseUser
        }
        return users.first { $0.id == id }
    }
    
    func isEmailRegistered(_ email: String) -> Bool {
        return users.contains { $0.email.lowercased() == email.lowercased() }
    }
    
    func signOut() {
        currentUserId = nil
        AuthorDataModel.shared.clearInMemoryCache()
        saveUsers()
        // Sign out from Supabase
        Task {
            try? await SupabaseAuthService.shared.signOut()
        }
    }

    func clearCurrentUser() {
        currentUserId = nil
        AuthorDataModel.shared.clearInMemoryCache()
        saveUsers()
    }
    
    func switchUserRole(newRole: UserRole) -> Bool {
        guard let currentUserId = currentUserId,
              let index = users.firstIndex(where: { $0.id == currentUserId }) else { return false }
        
        users[index].role = newRole
        saveUsers()
        return true
    }
    
    func createUserWithNewRole(email: String, fullName: String, role: UserRole) -> User? {
        if isEmailRegistered(email) {
            return nil
        } 
        
        let user = User(email: email, fullName: fullName, role: role)
        users.append(user)
        currentUserId = user.id
        saveUsers()
        return user
    }
    
    // MARK: - Private Methods
    
    private func loadUsers() {
        if let savedUsers = loadUsersFromDisk() {
            users = savedUsers.users
            currentUserId = savedUsers.currentUserId
        } else {
            // DISABLED: Don't create sample "Sarah Johnson" user
            // loadSampleUsers()
            
            // Start with empty user list - user will be created on signup
            users = []
            currentUserId = nil
        }
    }
    
    private func saveUsers() {
        let container = UserDataContainer(users: users, currentUserId: currentUserId)
        let jsonEncoder = JSONEncoder()
        jsonEncoder.outputFormatting = .prettyPrinted
        let codedUsers = try? jsonEncoder.encode(container)
        try? codedUsers?.write(to: archiveURL, options: .noFileProtection)
    }

    private func upsertLocalUser(_ user: User) {
        users.removeAll {
            $0.email.lowercased() == user.email.lowercased() && $0.id != user.id
        }

        if let index = users.firstIndex(where: { $0.id == user.id }) {
            users[index] = user
        } else {
            users.append(user)
        }
    }

    private func migrateAuthorPenNameIfNeeded(to user: User) {
        let defaults = UserDefaults.standard
        let currentKey = "author_pen_name_\(user.id.uuidString)"

        if let existingPenName = defaults.string(forKey: currentKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !existingPenName.isEmpty {
            return
        }

        let legacyPenNames = defaults.dictionaryRepresentation()
            .filter { $0.key.hasPrefix("author_pen_name_") && $0.key != currentKey }
            .compactMap { _, value -> String? in
                guard let stringValue = value as? String else { return nil }
                let trimmed = stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
                return trimmed.isEmpty ? nil : trimmed
            }

        let uniquePenNames = Array(Set(legacyPenNames))
        guard uniquePenNames.count == 1, let migratedPenName = uniquePenNames.first else { return }

        defaults.set(migratedPenName, forKey: currentKey)
    }
    
    private func loadUsersFromDisk() -> UserDataContainer? {
        guard let codedUsers = try? Data(contentsOf: archiveURL) else { return nil }
        let jsonDecoder = JSONDecoder()
        return try? jsonDecoder.decode(UserDataContainer.self, from: codedUsers)
    }
    

    private func loadSampleUsers() {
        // Intentionally disabled: do not seed dummy/demo users.
        users = []
        currentUserId = nil
    }
}

// Helper container for saving user data
struct UserDataContainer: Codable {
    var users: [User]
    var currentUserId: UUID?
}
