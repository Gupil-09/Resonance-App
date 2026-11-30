import Foundation

struct UserCredentials: Codable {
    let fullName: String
    let email: String
    let password: String
}

/// Legacy local credentials manager – kept for backward compatibility.
/// All new authentication flows go through `SupabaseAuthService`.
class CredentialsManager {
    static let shared = CredentialsManager()
    private let jsonURL: URL

    private init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        jsonURL = docs.appendingPathComponent("UserCredentials").appendingPathExtension("json")
        // NOTE: Default admin is now created via Supabase Auth – no local seeding.
    }

    // MARK: - Legacy Local Methods (kept for migration period)

    func save(_ credentials: UserCredentials) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .prettyPrinted
        if let data = try? encoder.encode(credentials) {
            try? data.write(to: jsonURL)
        }
    }

    func load() -> UserCredentials? {
        guard let data = try? Data(contentsOf: jsonURL) else { return nil }
        let decoder = JSONDecoder()
        return try? decoder.decode(UserCredentials.self, from: data)
    }

    /// Deprecated – use `SupabaseAuthService.shared.signIn()` instead.
    func validate(email: String, password: String) -> Bool {
        guard let creds = load() else { return false }
        return creds.email == email && creds.password == password
    }

    // MARK: - Supabase Auth Wrappers

    /// Sign in via Supabase Auth. Returns the User on success.
    func signInWithSupabase(email: String, password: String) async throws -> User {
        return try await SupabaseAuthService.shared.signIn(email: email, password: password)
    }

    /// Sign up via Supabase Auth. Returns the new User on success.
    func signUpWithSupabase(email: String, password: String, fullName: String, role: UserRole) async throws -> User {
        return try await SupabaseAuthService.shared.signUp(email: email, password: password, fullName: fullName, role: role)
    }
}
