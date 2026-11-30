//
//  SupabaseAuthService.swift
//  Resonance
//
//  Wraps Supabase Auth for sign-up, sign-in, sign-out and session management.
//  Replaces the local CredentialsManager for all authentication flows.
//

import Foundation
import Supabase

final class SupabaseAuthService {
    static let shared = SupabaseAuthService()

    private let client = SupabaseManager.shared.client
    private let dataService = SupabaseDataService.shared

    private init() {}

    // MARK: - Sign Up

    /// Creates a Supabase Auth user, then manually inserts the public.users row.
    /// This approach does NOT depend on any Postgres trigger — it's all client-side.
    func signUp(email: String, password: String, fullName: String, role: UserRole) async throws -> User {
        let normalizedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let effectiveRole: UserRole = normalizedEmail == "iamramanjot444@gmail.com" ? .admin : role

        // Pass full_name + role as user metadata
        let metadata: [String: AnyJSON] = [
            "full_name": .string(fullName),
            "role":      .string(effectiveRole.databaseValue)
        ]


        // Step 1: Create auth user
        let authResponse = try await client.auth.signUp(
            email: normalizedEmail,
            password: password,
            data: metadata
        )

        let authUserId: UUID
        switch authResponse {
        case .session(let session):
            authUserId = session.user.id
        case .user(let authUser):
            authUserId = authUser.id
        }

        // Step 2: Create public.users row directly (no trigger dependency)
        do {
            let userData: [String: String] = [
                "auth_id": authUserId.uuidString,
                "email": normalizedEmail,
                "full_name": fullName,
                "role": effectiveRole.databaseValue
            ]
            try await client
                .from("users")
                .insert(userData)
                .execute()
        } catch {
        }

        // Step 3: If admin, also insert into admins table
        if effectiveRole == .admin {
            do {
                let adminData: [String: String] = [
                    "user_id": authUserId.uuidString,
                    "email": normalizedEmail,
                    "full_name": fullName,
                    "role": "super_admin"
                ]
                try await client
                    .from("admins")
                    .insert(adminData)
                    .execute()
            } catch {
            }
        }

        return User(email: normalizedEmail, fullName: fullName, role: effectiveRole)
    }

    // MARK: - Sign In

    /// Signs in with email + password via Supabase Auth, then loads the
    /// corresponding `public.users` row.
    func signIn(email: String, password: String) async throws -> User {
        let session = try await client.auth.signIn(email: email, password: password)
        let authUser = session.user

        // Fetch profile row by auth_id (RLS-safe: matches auth.uid() after sign-in)
        if let user = try await dataService.getUser(byAuthId: authUser.id) {
            UserDefaults.standard.set(email, forKey: "currentUserEmail")
            return user
        }

        // Fallback: try by email in case auth_id column differs
        if let user = try await dataService.getUser(byEmail: email) {
            UserDefaults.standard.set(email, forKey: "currentUserEmail")
            return user
        }

        // Profile row missing (account predates trigger) — auto-create it now from auth metadata
        let fullName = authUser.userMetadata["full_name"]?.stringValue
                       ?? email.components(separatedBy: "@").first
                       ?? "User"
        let roleStr = authUser.userMetadata["role"]?.stringValue ?? "listener"
        let role = UserRole.fromDatabaseValue(roleStr)
            ?? UserRole(rawValue: roleStr)
            ?? UserRole(rawValue: roleStr.capitalized)
            ?? .listener

        do {
            let user = try await dataService.createUser(
                authId: authUser.id,
                email: email,
                fullName: fullName,
                role: role
            )
            UserDefaults.standard.set(email, forKey: "currentUserEmail")
            return user
        } catch {
            // Row may have been created by trigger between our SELECT and INSERT — retry fetch
            if let user = try await dataService.getUser(byAuthId: authUser.id) {
                UserDefaults.standard.set(email, forKey: "currentUserEmail")
                return user
            }
            throw error
        }
    }

    // MARK: - Admin Sign In

    /// Signs in and verifies the user has the `Admin` role.
    func adminSignIn(email: String, password: String) async throws -> User {
        let user = try await signIn(email: email, password: password)
        guard user.role == .admin else {
            throw SupabaseAuthError.notAdmin
        }
        return user
    }

    // MARK: - Sign Out

    func signOut() async throws {
        try await client.auth.signOut()
        UserDefaults.standard.removeObject(forKey: "currentUserEmail")
    }

    // MARK: - Delete Account

    private struct DeleteAccountFunctionResponse: Decodable {
        let success: Bool?
        let error: String?
        let warnings: [String]?
    }

    private struct PasswordResetDebugLookupResponse: Decodable {
        let normalizedEmail: String?
        let publicUsersCount: Int?
        let authUsersCount: Int?
        let publicUsersWithAuthCount: Int?
        let publicUserIds: [String]?
        let publicAuthIds: [String?]?

        enum CodingKeys: String, CodingKey {
            case normalizedEmail = "normalized_email"
            case publicUsersCount = "public_users_count"
            case authUsersCount = "auth_users_count"
            case publicUsersWithAuthCount = "public_users_with_auth_count"
            case publicUserIds = "public_user_ids"
            case publicAuthIds = "public_auth_ids"
        }
    }

    /// Deletes the currently authenticated account via Edge Function and clears local session/cache.
    func deleteCurrentAccount() async throws {
        guard let session = await getCurrentSession() else {
            throw SupabaseAuthError.noActiveSession
        }

        let endpoint = SupabaseManager.shared.supabaseURL
            .appendingPathComponent("functions")
            .appendingPathComponent("v1")
            .appendingPathComponent("delete-account")

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 45
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(session.accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue(SupabaseManager.shared.supabaseKey, forHTTPHeaderField: "apikey")
        request.httpBody = Data("{}".utf8)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse else {
            throw SupabaseAuthError.deleteAccountFailed("Invalid response from delete-account function.")
        }

        let payload = try? JSONDecoder().decode(DeleteAccountFunctionResponse.self, from: data)
        if !(200...299).contains(http.statusCode) || payload?.success == false {
            let message = payload?.error
                ?? String(data: data, encoding: .utf8)
                ?? "Delete account request failed with status \(http.statusCode)."
            throw SupabaseAuthError.deleteAccountFailed(message)
        }

        AuthorDataModelSupabase.shared.clearCache()
        ListenerDataModelSupabase.shared.clearCache()
        await UserDataModelSupabase.shared.signOut()
    }

    // MARK: - Forgot / Reset Password

    /// Returns true only when the email exists in app user records.
    /// Used to provide "No account found" validation before reset flow.
    func canResetPassword(for email: String) async throws -> Bool {
        let normalizedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalizedEmail.isEmpty else { return false }

#if DEBUG
        await logPasswordResetDebugLookup(for: normalizedEmail)
#endif

        let exists: Bool = try await client
            .rpc("email_exists_for_password_reset", params: ["p_email": normalizedEmail])
            .single()
            .execute()
            .value

#if DEBUG
        print("[ForgotPasswordDebug][AuthService] canResetPassword email=\(normalizedEmail) exists=\(exists)")
#endif

        return exists
    }

    // MARK: - Current Password Verification

    /// Re-authenticates the currently logged-in account using its session email + provided password.
    /// This is used by in-app Change Password.
    func verifyCurrentPassword(_ currentPassword: String) async throws {
        let password = currentPassword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !password.isEmpty else {
            throw SupabaseAuthError.currentPasswordRequired
        }

        guard let session = await getCurrentSession(),
              let sessionEmail = session.user.email?.trimmingCharacters(in: .whitespacesAndNewlines),
              !sessionEmail.isEmpty else {
            throw SupabaseAuthError.noActiveSession
        }

        let normalizedEmail = sessionEmail.lowercased()

#if DEBUG
        print("[ChangePasswordDebug][AuthService] reauth start email=\(normalizedEmail)")
#endif
        _ = try await client.auth.signIn(email: normalizedEmail, password: password)
#if DEBUG
        print("[ChangePasswordDebug][AuthService] reauth success email=\(normalizedEmail)")
#endif
    }

#if DEBUG
    private func logPasswordResetDebugLookup(for normalizedEmail: String) async {
        do {
            let debugInfo: PasswordResetDebugLookupResponse = try await client
                .rpc("password_reset_debug_lookup", params: ["p_email": normalizedEmail])
                .single()
                .execute()
                .value

            print(
                """
                [ForgotPasswordDebug][AuthService] lookup \
                email=\(debugInfo.normalizedEmail ?? normalizedEmail) \
                publicUsers=\(debugInfo.publicUsersCount ?? -1) \
                authUsers=\(debugInfo.authUsersCount ?? -1) \
                mappedUsers=\(debugInfo.publicUsersWithAuthCount ?? -1) \
                publicUserIds=\(debugInfo.publicUserIds ?? []) \
                publicAuthIds=\(debugInfo.publicAuthIds ?? [])
                """
            )
        } catch {
            print("[ForgotPasswordDebug][AuthService] lookup failed email=\(normalizedEmail) error=\(error.localizedDescription)")
        }
    }
#endif

    /// Sends a password-reset email via Supabase Auth.
    /// The user clicks the link in the email → redirected back to the app
    /// via the `resonance://auth-callback` deep link.
    func resetPassword(email: String) async throws {
        try await client.auth.resetPasswordForEmail(
            email,
            redirectTo: URL(string: "resonance://auth-callback")
        )
    }

    /// Called after the user taps the reset link and re-opens the app.
    /// Updates the password for the currently authenticated session.
    func updatePassword(newPassword: String) async throws {
        try await client.auth.update(user: UserAttributes(password: newPassword))
    }

    // MARK: - Session

    /// Returns the current Supabase Auth session, or `nil` if not logged in.
    func getCurrentSession() async -> Session? {
        try? await client.auth.session
    }

    /// Returns the current auth user's UUID, or `nil`.
    func getCurrentAuthUserId() async -> UUID? {
        try? await client.auth.session.user.id
    }

    // MARK: - Email OTP (Sign-Up Verification)

    /// Sends a 6-digit OTP code to the user's email address for sign-up verification.
    func sendEmailOTP(email: String) async throws {
        try await client.auth.signInWithOTP(email: email, shouldCreateUser: false)
    }

    /// Verifies the 6-digit OTP code entered by the user.
    /// On success, the Supabase session is fully authenticated.
    func verifyEmailOTP(email: String, token: String) async throws {
        try await client.auth.verifyOTP(email: email, token: token, type: .email)
    }

    /// Checks if there is an active session and loads the corresponding `User`.
    func restoreSession() async throws -> User? {
        guard let session = await getCurrentSession() else { return nil }
        let authId = session.user.id

        // Fetch user by auth_id
        if let existing = try await dataService.getUser(byAuthId: authId) {
            return existing
        }

        // Fallback by email (legacy rows)
        if let email = session.user.email,
           let byEmail = try await dataService.getUser(byEmail: email) {
            return byEmail
        }

        // Self-heal missing public.users row using auth metadata
        guard let email = session.user.email else { return nil }
        let fullName = session.user.userMetadata["full_name"]?.stringValue
            ?? email.components(separatedBy: "@").first
            ?? "User"
        let roleStr = session.user.userMetadata["role"]?.stringValue ?? "listener"
        let role = UserRole.fromDatabaseValue(roleStr)
            ?? UserRole(rawValue: roleStr.capitalized)
            ?? UserRole(rawValue: roleStr)
            ?? .listener

        do {
            return try await dataService.createUser(
                authId: authId,
                email: email,
                fullName: fullName,
                role: role
            )
        } catch {
            // Row may have been created concurrently (trigger/race) – retry fetch.
            return try await dataService.getUser(byAuthId: authId)
        }
    }
}

// MARK: - Error Types

enum SupabaseAuthError: LocalizedError {
    case signUpFailed(String)
    case userNotFound
    case notAdmin
    case resetPasswordFailed(String)
    case noActiveSession
    case deleteAccountFailed(String)
    case currentPasswordRequired

    var errorDescription: String? {
        switch self {
        case .signUpFailed(let reason): return "Sign-up failed: \(reason)"
        case .userNotFound: return "No user profile found for this account."
        case .notAdmin: return "This account does not have admin privileges."
        case .resetPasswordFailed(let reason): return "Password reset failed: \(reason)"
        case .noActiveSession: return "No active session found."
        case .deleteAccountFailed(let reason): return "Delete account failed: \(reason)"
        case .currentPasswordRequired: return "Current password is required."
        }
    }
}
