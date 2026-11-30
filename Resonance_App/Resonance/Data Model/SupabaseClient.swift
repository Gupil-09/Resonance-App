//
//  SupabaseClient.swift
//  Resonance
//
//  Supabase SDK wrapper – manages credentials and storage helpers.
//  Replace the placeholder URL and key with your own project values.
//

import Foundation
import Supabase
import Storage

/// Thin wrapper around the Supabase Swift SDK so the rest of the app
/// doesn't need to know about credentials or the underlying client type.
final class SupabaseManager {
    static let shared = SupabaseManager()

    /// The actual Supabase SDK client.
    let client: SupabaseClient
    let supabaseURL: URL
    let supabaseKey: String

    private init() {
        // ──────────────────────────────────────────────
        // TODO: Replace with YOUR Supabase project URL & anon key
        // Find them at:  Supabase Dashboard → Settings → API
        // ──────────────────────────────────────────────
        self.supabaseURL = URL(string: "https://wzlgaxejwruhhsmgymcg.supabase.co")!
        self.supabaseKey = "sb_publishable_yGsredziUWV5rp5aJiSrPg_vXZFmCFt"

        // Opt-in to Supabase Swift's newer auth behavior so the saved session
        // is emitted immediately (addresses the "Initial session emitted…" log).
        let clientOptions = SupabaseClientOptions(
            auth: .init(
                emitLocalSessionAsInitialSession: true
            )
        )

        self.client = SupabaseClient(
            supabaseURL: self.supabaseURL,
            supabaseKey: self.supabaseKey,
            options: clientOptions
        )
    }

    // MARK: - Storage Helpers

    /// Uploads a blob and returns the public URL string.
    func uploadFile(
        _ data: Data,
        bucket: String,
        path: String,
        contentType: String = "application/octet-stream"
    ) async throws -> String {
        try await client.storage
            .from(bucket)
            .upload(path, data: data, options: FileOptions(contentType: contentType, upsert: true))

        let publicURL = try client.storage
            .from(bucket)
            .getPublicURL(path: path)

        return publicURL.absoluteString
    }

    /// Downloads raw data from a storage bucket.
    func downloadFile(bucket: String, path: String) async throws -> Data {
        try await client.storage
            .from(bucket)
            .download(path: path)
    }
    
    /// Deletes a file from a storage bucket.
    func deleteFile(bucket: String, path: String) async throws {
        try await client.storage
            .from(bucket)
            .remove(paths: [path])
    }
    
    /// Deletes multiple files from a storage bucket (e.g., all chapter audio files).
    func deleteFiles(bucket: String, paths: [String]) async throws {
        try await client.storage
            .from(bucket)
            .remove(paths: paths)
    }

    /// Lists files under a folder path in a bucket.
    func listFiles(bucket: String, path: String? = nil) async throws -> [FileObject] {
        try await client.storage
            .from(bucket)
            .list(path: path)
    }

    /// Returns public URL string for a file path in a bucket.
    func getPublicURL(bucket: String, path: String) throws -> String {
        let url = try client.storage
            .from(bucket)
            .getPublicURL(path: path)
        return url.absoluteString
    }
}

// ─────────────────────────────────────────────────────────────
// MARK: - AnyEncodable
// Type-erasing wrapper so [String: AnyEncodable] can be used
// wherever Supabase SDK needs an Encodable dict.
// ─────────────────────────────────────────────────────────────
struct AnyEncodable: Encodable {
    private let _encode: (Encoder) throws -> Void

    init<T: Encodable>(_ value: T) {
        _encode = { encoder in try value.encode(to: encoder) }
    }

    /// Convenience for optional values — encodes nil correctly.
    init<T: Encodable>(_ value: T?) {
        _encode = { encoder in
            var c = encoder.singleValueContainer()
            if let v = value { try v.encode(to: encoder) }
            else             { try c.encodeNil() }
        }
    }

    func encode(to encoder: Encoder) throws { try _encode(encoder) }
}
