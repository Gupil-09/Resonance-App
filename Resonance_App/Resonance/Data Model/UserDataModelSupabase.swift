//
//  UserDataModelSupabase.swift
//  Resonance
//
//  Supabase-backed user data model.
//  Drop-in replacement for UserDataModel: same public API but all
//  persistence goes through SupabaseDataService + Supabase Auth.
//

import Foundation

final class UserDataModelSupabase {

    static let shared = UserDataModelSupabase()
    private let supabase = SupabaseDataService.shared
    private let auth = SupabaseAuthService.shared

    /// In-memory cache so callers do not need `await` for every read.
    private(set) var cachedCurrentUser: User?

    private init() {}

    // MARK: - Session Bootstrap

    /// Call once at app launch (e.g. `SceneDelegate`) to restore the
    /// Supabase Auth session and load the user row.
    func restoreSession() async -> User? {
        do {
            if let user = try await auth.restoreSession() {
                setCurrentUser(user)
                return user
            }
        } catch {
        }
        return nil
    }

    // MARK: - Current User

    func getCurrentUser() async throws -> User? {
        if let cached = cachedCurrentUser { return cached }

        if let authUserId = await auth.getCurrentAuthUserId(),
           let sessionUser = try await supabase.getUser(byAuthId: authUserId) {
            setCurrentUser(sessionUser)
            return sessionUser
        }

        if let email = UserDefaults.standard.string(forKey: "currentUserEmail") {
            let user = try await supabase.getUser(byEmail: email)
            if let user {
                setCurrentUser(user)
            }
            return user
        }

        return nil
    }

    func setCurrentUser(_ user: User) {
        cachedCurrentUser = user
        UserDefaults.standard.set(user.email, forKey: "currentUserEmail")
        UserDefaults.standard.set(user.isGuest, forKey: "isGuestUser")
        UserDataModel.shared.setCurrentUser(user)
    }
    
    // MARK: - Guest User Management
    
    /// Sets a guest user as the current user. Stores guest flag in UserDefaults.
    func setGuestUser(_ guestUser: User) {
        guard guestUser.isGuest else {
            return
        }
        cachedCurrentUser = guestUser
        UserDefaults.standard.set(guestUser.email, forKey: "currentUserEmail")
        UserDefaults.standard.set(true, forKey: "isGuestUser")
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: "guestSessionStartTime")
        UserDataModel.shared.setCurrentUser(guestUser)
    }
    
    /// Checks if the current user is a guest.
    func isCurrentUserGuest() -> Bool {
        // Check cached user first
        if let user = cachedCurrentUser {
            return user.isGuest
        }
        // Fallback to UserDefaults
        return UserDefaults.standard.bool(forKey: "isGuestUser")
    }
    
    /// Clears guest session data from UserDefaults.
    func clearGuestSession() {
        UserDefaults.standard.removeObject(forKey: "isGuestUser")
        UserDefaults.standard.removeObject(forKey: "guestSessionStartTime")
    }
    
    /// Checks if guest session is stale (older than 30 days).
    func isGuestSessionStale() -> Bool {
        guard isCurrentUserGuest() else { return false }
        guard let startTime = UserDefaults.standard.object(forKey: "guestSessionStartTime") as? TimeInterval else {
            return true // No start time = stale
        }
        let daysSinceStart = (Date().timeIntervalSince1970 - startTime) / 86400
        return daysSinceStart > 30
    }

    // MARK: - CRUD

    func createUser(email: String, fullName: String, role: UserRole) async throws -> User {
        // The actual row creation happens inside SupabaseAuthService.signUp
        // so this method covers the non-auth code path (e.g. migration).
        guard let authId = await auth.getCurrentAuthUserId() else {
            throw NSError(domain: "UserDataModelSupabase", code: -1,
                          userInfo: [NSLocalizedDescriptionKey: "No auth session found"])
        }
        let user = try await supabase.createUser(authId: authId, email: email, fullName: fullName, role: role)
        setCurrentUser(user)
        return user
    }

    func updateUser(_ user: User) async throws {
        try await supabase.updateUser(user)
        if user.id == cachedCurrentUser?.id {
            cachedCurrentUser = user
        }
    }

    /// Convenience for fire-and-forget sync from UserDataModel
    func updateUserInSupabase(_ user: User) async throws {
        try await updateUser(user)
    }

    func getUserByEmail(_ email: String) async throws -> User? {
        return try await supabase.getUser(byEmail: email)
    }

    func getUser(by id: UUID) async throws -> User? {
        return try await supabase.getUser(byId: id)
    }

    func isEmailRegistered(_ email: String) async throws -> Bool {
        let user = try await supabase.getUser(byEmail: email)
        return user != nil
    }

    // MARK: - Role Switching

    func switchUserRole(newRole: UserRole) async throws -> Bool {
        guard var current = cachedCurrentUser else { return false }
        current.role = newRole
        try await supabase.updateUser(current)
        cachedCurrentUser = current
        return true
    }

    // MARK: - Sign Out

    func signOut() async {
        // Clear guest session if applicable
        if isCurrentUserGuest() {
            clearGuestSession()
            GuestAccessManager.shared.clearGuestAccess()
        }
        
        cachedCurrentUser = nil
        UserDefaults.standard.removeObject(forKey: "currentUserEmail")
        UserDefaults.standard.removeObject(forKey: "isGuestUser")
        AuthorDataModel.shared.clearInMemoryCache()
        UserDataModel.shared.clearCurrentUser()
        try? await auth.signOut()
    }
}
