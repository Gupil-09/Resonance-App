//
//  FileStorageManager.swift
//  Resonance
//
//  Created by Ramanjot Singh on 10/12/25.
//

import UIKit

class FileStorageManager {
    
    static let shared = FileStorageManager()
    
    private init() {}
    
    // MARK: - Directories
    
    private func getDocumentsDirectory() -> URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    
    private func getBooksDirectory() -> URL {
        let booksDir = getDocumentsDirectory().appendingPathComponent("Books", isDirectory: true)
        createDirectoryIfNeeded(at: booksDir)
        return booksDir
    }
    
    private func getImagesDirectory() -> URL {
        let imagesDir = getDocumentsDirectory().appendingPathComponent("Images", isDirectory: true)
        createDirectoryIfNeeded(at: imagesDir)
        return imagesDir
    }
    
    private func getAudioDirectory() -> URL {
        let audioDir = getDocumentsDirectory().appendingPathComponent("Audio", isDirectory: true)
        createDirectoryIfNeeded(at: audioDir)
        return audioDir
    }
    
    private func createDirectoryIfNeeded(at url: URL) {
        if !FileManager.default.fileExists(atPath: url.path) {
            try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        }
    }
    
    // MARK: - Image Storage
    
    // Save image to disk and return the relative file path
    func saveImage(_ image: UIImage, withName name: String? = nil) -> String? {
        guard let data = image.jpegData(compressionQuality: 0.8) else { return nil }
        
        let baseName = name ?? UUID().uuidString
        let filename: String
        if baseName.lowercased().hasSuffix(".jpg") || baseName.lowercased().hasSuffix(".jpeg") || baseName.lowercased().hasSuffix(".png") {
            filename = baseName
        } else {
            filename = "\(baseName).jpg"
        }
        let fileURL = getImagesDirectory().appendingPathComponent(filename)
        
        do {
            try data.write(to: fileURL, options: [.atomic])
            return "Images/\(filename)" // Return relative path
        } catch {
            return nil
        }
    }
    
    // Load image from disk using relative file path
    func loadImage(fromPath path: String) -> UIImage? {
        let fileURL = getDocumentsDirectory().appendingPathComponent(path)
        
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return nil
        }
        
        return UIImage(contentsOfFile: fileURL.path)
    }
    
    // MARK: - Audio Storage
    
    // Copy audio file to managed directory and return relative file path
    func saveAudioFile(from sourceURL: URL, withName name: String? = nil) -> String? {
        let filename = name ?? "\(UUID().uuidString).wav"
        let destinationURL = getAudioDirectory().appendingPathComponent(filename)
        
        do {
            // If file already exists at destination, remove it
            if FileManager.default.fileExists(atPath: destinationURL.path) {
                try FileManager.default.removeItem(at: destinationURL)
            }
            
            try FileManager.default.copyItem(at: sourceURL, to: destinationURL)
            return "Audio/\(filename)" // Return relative path
        } catch {
            return nil
        }
    }
    
    // Get full URL for audio file from relative path
    func getAudioFileURL(fromPath path: String) -> URL? {
        let candidateURLs = resolveCandidateFileURLs(forPath: path, preferredDirectory: getAudioDirectory())

        for fileURL in candidateURLs where FileManager.default.fileExists(atPath: fileURL.path) {
            return fileURL
        }

        return nil
    }
    
    // MARK: - Document Storage (PDFs, etc.)
    
    // Copy document file to managed directory and return relative file path
    func saveDocument(from sourceURL: URL, withName name: String? = nil) -> String? {
        let filename = name ?? "\(UUID().uuidString).\(sourceURL.pathExtension)"
        let destinationURL = getBooksDirectory().appendingPathComponent(filename)
        
        do {
            // If file already exists at destination, remove it
            if FileManager.default.fileExists(atPath: destinationURL.path) {
                try FileManager.default.removeItem(at: destinationURL)
            }
            
            try FileManager.default.copyItem(at: sourceURL, to: destinationURL)
            return "Books/\(filename)" // Return relative path
        } catch {
            return nil
        }
    }
    
    // Get full URL for document from relative path
    func getDocumentURL(fromPath path: String) -> URL? {
        let candidateURLs = resolveCandidateFileURLs(forPath: path, preferredDirectory: getBooksDirectory())

        for fileURL in candidateURLs where FileManager.default.fileExists(atPath: fileURL.path) {
            return fileURL
        }

        return nil
    }
    
    // Alias for getDocumentURL for better API consistency
    func getDocumentFileURL(fromPath path: String) -> URL? {
        return getDocumentURL(fromPath: path)
    }

    private func resolveCandidateFileURLs(forPath path: String, preferredDirectory: URL) -> [URL] {
        let trimmedPath = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedPath.isEmpty else { return [] }

        let normalizedPath = trimmedPath.hasPrefix("/") ? String(trimmedPath.dropFirst()) : trimmedPath
        let documentsDirectory = getDocumentsDirectory()
        let fileName = URL(fileURLWithPath: normalizedPath).lastPathComponent

        var candidates: [URL] = [
            documentsDirectory.appendingPathComponent(normalizedPath),
            preferredDirectory.appendingPathComponent(normalizedPath),
            preferredDirectory.appendingPathComponent(fileName),
            documentsDirectory.appendingPathComponent(fileName)
        ]

        // If path already includes a folder prefix like "Books/" or "Audio/", also try without it.
        if normalizedPath.contains("/") {
            let stripped = normalizedPath.split(separator: "/").dropFirst().joined(separator: "/")
            if !stripped.isEmpty {
                candidates.append(documentsDirectory.appendingPathComponent(stripped))
                candidates.append(preferredDirectory.appendingPathComponent(stripped))
            }
        }

        // Keep order while removing duplicates.
        var unique: [URL] = []
        var seen = Set<String>()
        for url in candidates {
            if seen.insert(url.path).inserted {
                unique.append(url)
            }
        }

        return unique
    }
    
    // MARK: - File Deletion
    
    // Delete file at relative path
    func deleteFile(atPath path: String) -> Bool {
        let fileURL = getDocumentsDirectory().appendingPathComponent(path)
        
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return false
        }
        
        do {
            try FileManager.default.removeItem(at: fileURL)
            return true
        } catch {

            return false
        }
    }
    
    // Delete multiple files
    func deleteFiles(atPaths paths: [String]) {
        for path in paths {
            _ = deleteFile(atPath: path)
        }
    }
    
    // MARK: - File Info
    
    // Check if file exists at relative path
    func fileExists(atPath path: String) -> Bool {
        let fileURL = getDocumentsDirectory().appendingPathComponent(path)
        return FileManager.default.fileExists(atPath: fileURL.path)
    }
    
    // Get file size in bytes
    func getFileSize(atPath path: String) -> Int64? {
        let fileURL = getDocumentsDirectory().appendingPathComponent(path)
        
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: fileURL.path),
              let fileSize = attributes[.size] as? Int64 else {
            return nil
        }
        
        return fileSize
    }
    
    // MARK: - JSON Debugging
    
    // Get the full path to the Documents directory for debugging
    func getDocumentsPath() -> String {
        return getDocumentsDirectory().path
    }
    
    // Read JSON file as string for debugging
    func readJSONFile(named filename: String) -> String? {
        let fileURL = getDocumentsDirectory().appendingPathComponent(filename)
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return nil
        }
        
        do {
            let jsonString = try String(contentsOf: fileURL, encoding: .utf8)
            return jsonString
        } catch {
            return nil
        }
    }
}

private let listenerCoverImageCache = NSCache<NSString, UIImage>()
private var listenerCoverFailureCache: [String: Date] = [:]
private let listenerCoverFailureLock = NSLock()
private let listenerCoverFailureCooldown: TimeInterval = 30
private var listenerCoverFailureLogCache: [String: Date] = [:]
private let listenerCoverFailureLogLock = NSLock()
private let listenerCoverFailureLogCooldown: TimeInterval = 15

extension UIImageView {
    func setListenerCoverImage(from source: String?, placeholder: UIImage? = UIImage(systemName: "book.closed.fill"), contentMode: UIView.ContentMode = .scaleAspectFill) {
        setListenerCoverImage(fromCandidates: [source], placeholder: placeholder, contentMode: contentMode)
    }

    func setListenerCoverImage(fromCandidates sources: [String?], placeholder: UIImage? = UIImage(systemName: "book.closed.fill"), contentMode: UIView.ContentMode = .scaleAspectFill) {
        let normalizedCandidates = Self.normalizedCoverCandidates(from: sources)
        let requestKey = normalizedCandidates.joined(separator: "|")

        accessibilityIdentifier = requestKey
        image = placeholder
        self.contentMode = contentMode

        guard !normalizedCandidates.isEmpty else { return }

        // Prefer local/bundled assets first for instant rendering when available.
        for candidate in normalizedCandidates {
            if let localImage = FileStorageManager.shared.loadImage(fromPath: candidate) {
                image = localImage
                return
            }

            if let bundledImage = UIImage(named: candidate) {
                image = bundledImage
                return
            }
        }

        attemptRemoteCoverLoad(
            candidates: normalizedCandidates,
            requestKey: requestKey,
            index: 0
        )
    }

    private func attemptRemoteCoverLoad(candidates: [String], requestKey: String, index: Int) {
        guard index < candidates.count else {
            if Self.shouldLogCoverFailure(for: requestKey) {
                listenerCoverDebug("cover load failed for all candidates requestKey=\(requestKey)")
            }
            return
        }

        let candidate = candidates[index]
        let normalizedCandidate = Self.normalizedCoverSource(candidate)
        let resolvedRemoteSource = Self.resolvedSupabaseCoverURL(from: normalizedCandidate) ?? normalizedCandidate

        guard let remoteURL = Self.normalizedHTTPURL(from: resolvedRemoteSource) else {
            attemptRemoteCoverLoad(candidates: candidates, requestKey: requestKey, index: index + 1)
            return
        }

        if Self.shouldSkipFailedRemoteSource(resolvedRemoteSource) {
            attemptRemoteCoverLoad(candidates: candidates, requestKey: requestKey, index: index + 1)
            return
        }

        let cacheKey = resolvedRemoteSource as NSString
        if let cachedImage = listenerCoverImageCache.object(forKey: cacheKey) {
            if accessibilityIdentifier == requestKey {
                image = cachedImage
            }
            return
        }

        var request = URLRequest(url: remoteURL)
        request.timeoutInterval = 20
        request.cachePolicy = .returnCacheDataElseLoad

        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            let httpStatusCode = (response as? HTTPURLResponse)?.statusCode
            let httpStatusIsOK: Bool
            if let httpResponse = response as? HTTPURLResponse {
                httpStatusIsOK = (200...299).contains(httpResponse.statusCode)
            } else {
                httpStatusIsOK = true
            }

            guard error == nil,
                  httpStatusIsOK,
                  let data,
                  let downloadedImage = UIImage(data: data) else {
                Self.markFailedRemoteSource(resolvedRemoteSource)
                DispatchQueue.main.async {
                    guard let self, self.accessibilityIdentifier == requestKey else { return }
                    if index == candidates.count - 1 {
                        if Self.shouldLogCoverFailure(for: requestKey) {
                            self.listenerCoverDebug(
                                "cover load failed candidate=\(resolvedRemoteSource) status=\(httpStatusCode?.description ?? "none") error=\(error?.localizedDescription ?? "unknown")"
                            )
                        }
                    }
                    self.attemptRemoteCoverLoad(candidates: candidates, requestKey: requestKey, index: index + 1)
                }
                return
            }

            listenerCoverImageCache.setObject(downloadedImage, forKey: cacheKey)
            Self.clearFailedRemoteSource(resolvedRemoteSource)

            DispatchQueue.main.async {
                guard let self, self.accessibilityIdentifier == requestKey else { return }
                self.image = downloadedImage
            }
        }.resume()
    }

    private func listenerCoverDebug(_ message: String) {
#if DEBUG
        print("[CoverImageDebug] \(message)")
#endif
    }

    private static func normalizedCoverCandidates(from sources: [String?]) -> [String] {
        var ordered: [String] = []
        var seen: Set<String> = []

        for raw in sources {
            guard let raw, !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                continue
            }

            let rawTrimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            let normalizedTrimmed = normalizedCoverSource(rawTrimmed)
            let extractionSources = [rawTrimmed, normalizedTrimmed]
            var variants: [String] = [rawTrimmed]
            if normalizedTrimmed != rawTrimmed {
                variants.append(normalizedTrimmed)
            }

            for extractionSource in extractionSources {
                if let storagePath = supabaseStoragePath(from: extractionSource, bucket: "covers") {
                    variants.append(storagePath)
                    if !storagePath.hasPrefix("covers/") {
                        variants.append("covers/\(storagePath)")
                    }
                }

                if extractionSource.hasPrefix("Images/") || extractionSource.hasPrefix("/Images/") {
                    let filename = URL(fileURLWithPath: extractionSource).lastPathComponent
                    if !filename.isEmpty {
                        variants.append(filename)
                        variants.append("covers/\(filename)")
                    }
                }
            }

            if let extractedBookId = extractedUUID(from: rawTrimmed) ?? extractedUUID(from: normalizedTrimmed) {
                let uuid = extractedBookId.uuidString
                variants.append("\(uuid).jpg")
                variants.append("covers/\(uuid).jpg")
                variants.append("Book_Cover_\(uuid).jpg")
                variants.append("covers/Book_Cover_\(uuid).jpg")
                if rawTrimmed.hasPrefix("Images/") || normalizedTrimmed.hasPrefix("Images/") {
                    variants.append("\(extractedBookId.uuidString).jpg")
                    variants.append("covers/\(extractedBookId.uuidString).jpg")
                }
            }

            for variant in variants {
                let normalized = variant.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !normalized.isEmpty else { continue }
                if seen.insert(normalized).inserted {
                    ordered.append(normalized)
                }
            }
        }

        return ordered
    }

    private static func normalizedHTTPURL(from source: String) -> URL? {
        let trimmed = source.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if let url = URL(string: trimmed),
           let scheme = url.scheme?.lowercased(),
           scheme == "http" || scheme == "https" {
            return url
        }

        let encoded = trimmed.replacingOccurrences(of: " ", with: "%20")
        if encoded != trimmed,
           let url = URL(string: encoded),
           let scheme = url.scheme?.lowercased(),
           scheme == "http" || scheme == "https" {
            return url
        }

        if trimmed.hasPrefix("www."),
           let url = URL(string: "https://\(trimmed)") {
            return url
        }

        return nil
    }

    private static func resolvedSupabaseCoverURL(from source: String) -> String? {
        let trimmed = source.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if let storagePath = supabaseStoragePath(from: trimmed, bucket: "covers") {
            for candidatePath in storagePathVariantsForBucket(storagePath, bucket: "covers") {
                if let publicURL = try? SupabaseManager.shared.getPublicURL(bucket: "covers", path: candidatePath) {
                    return publicURL
                }
            }
        }

        if let normalizedURL = normalizedHTTPURL(from: trimmed) {
            return normalizedURL.absoluteString
        }

        let normalized = trimmed.hasPrefix("/") ? String(trimmed.dropFirst()) : trimmed
        let pathsToTry: [String]
        if normalized.hasPrefix("covers/") {
            pathsToTry = [normalized]
        } else if !normalized.contains("/") {
            // Most cover uploads are stored under "covers/...". Try that variant first
            // for bare filenames/UUIDs to avoid an extra failed request before success.
            pathsToTry = ["covers/\(normalized)", normalized]
        } else {
            pathsToTry = [normalized, "covers/\(normalized)"]
        }

        for path in pathsToTry {
            for candidatePath in storagePathVariantsForBucket(path, bucket: "covers") {
                if let publicURL = try? SupabaseManager.shared.getPublicURL(bucket: "covers", path: candidatePath) {
                    return publicURL
                }
            }
        }

        return nil
    }

    private static func supabaseStoragePath(from source: String, bucket: String) -> String? {
        let trimmed = source.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let canonicalMarker = "/storage/v1/object/public/\(bucket)/"
        let fallbackMarker = "storage/v1/object/public/\(bucket)/"

        var pathCandidate = trimmed

        if let markerRange = trimmed.range(of: canonicalMarker) {
            pathCandidate = String(trimmed[markerRange.upperBound...])
        } else if let markerRange = trimmed.range(of: fallbackMarker) {
            pathCandidate = String(trimmed[markerRange.upperBound...])
        } else if trimmed.hasPrefix("\(bucket)/") {
            pathCandidate = trimmed
        } else {
            return nil
        }

        if let queryIndex = pathCandidate.firstIndex(of: "?") {
            pathCandidate = String(pathCandidate[..<queryIndex])
        }

        if let fragmentIndex = pathCandidate.firstIndex(of: "#") {
            pathCandidate = String(pathCandidate[..<fragmentIndex])
        }

        if let decodedPath = pathCandidate.removingPercentEncoding {
            pathCandidate = decodedPath
        }

        while pathCandidate.hasPrefix("/") {
            pathCandidate.removeFirst()
        }

        let normalized = pathCandidate.trimmingCharacters(in: .whitespacesAndNewlines)
        return normalized.isEmpty ? nil : normalized
    }

    private static func normalizedStoragePathForBucket(_ rawPath: String, bucket: String) -> String? {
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

    private static func storagePathVariantsForBucket(_ rawPath: String, bucket: String) -> [String] {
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

    private static func extractedUUID(from source: String) -> UUID? {
        let pattern = "[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let nsSource = source as NSString
        let range = NSRange(location: 0, length: nsSource.length)
        guard let match = regex.firstMatch(in: source, options: [], range: range) else { return nil }
        let uuidString = nsSource.substring(with: match.range)
        return UUID(uuidString: uuidString)
    }

    private static func normalizedCoverSource(_ source: String) -> String {
        var normalized = source.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { return normalized }

        normalized = normalized.replacingOccurrences(
            of: "/storage/v1/object/public/covers/covers/",
            with: "/storage/v1/object/public/covers/"
        )
        normalized = normalized.replacingOccurrences(
            of: "storage/v1/object/public/covers/covers/",
            with: "storage/v1/object/public/covers/"
        )

        if normalized.hasPrefix("covers/covers/") {
            normalized = "covers/" + String(normalized.dropFirst("covers/covers/".count))
        }

        return normalized
    }

    private static func shouldSkipFailedRemoteSource(_ source: String) -> Bool {
        listenerCoverFailureLock.lock()
        defer { listenerCoverFailureLock.unlock() }

        guard let lastFailure = listenerCoverFailureCache[source] else { return false }
        return Date().timeIntervalSince(lastFailure) < listenerCoverFailureCooldown
    }

    private static func markFailedRemoteSource(_ source: String) {
        listenerCoverFailureLock.lock()
        listenerCoverFailureCache[source] = Date()
        listenerCoverFailureLock.unlock()
    }

    private static func clearFailedRemoteSource(_ source: String) {
        listenerCoverFailureLock.lock()
        listenerCoverFailureCache.removeValue(forKey: source)
        listenerCoverFailureLock.unlock()
    }

    private static func shouldLogCoverFailure(for requestKey: String) -> Bool {
        listenerCoverFailureLogLock.lock()
        defer { listenerCoverFailureLogLock.unlock() }

        let now = Date()
        if let previous = listenerCoverFailureLogCache[requestKey],
           now.timeIntervalSince(previous) < listenerCoverFailureLogCooldown {
            return false
        }
        listenerCoverFailureLogCache[requestKey] = now
        return true
    }
}
