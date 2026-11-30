import Foundation
import UIKit

/// Centralized background poller that keeps audiobook generation moving
/// even if the user closes the review screen. It watches all books in
/// `.processing`, polls the backend for status, downloads audio when ready,
/// updates the data model (Supabase-backed), and posts notifications for the UI to refresh.
/// Generation jobs are also tracked in the Supabase `generation_jobs` table.
final class GenerationStatusTracker {

    static let shared = GenerationStatusTracker()
    private init() {}

    // MARK: - Properties
    private let backendBaseURL = BookReviewDetailViewController.backendBaseURL
    private var authHeader: String? { BookReviewDetailViewController.runpodAuthorizationHeader }
    private let dataService = SupabaseDataService.shared

    private var pollingTimer: Timer?
    private let queue = DispatchQueue(label: "com.resonance.generationtracker", qos: .utility)
    private var jobs: [String: (bookId: UUID, authorId: UUID)] = [:]

    // MARK: - Public API
    
    /// Bootstrap pending jobs from Supabase generation_jobs table
    func bootstrapPendingJobs() {
        Task {
            do {
                let pendingJobs = try await dataService.getPendingGenerationJobs()
                for job in pendingJobs {
                    self.queue.async {
                        self.jobs[job.backendJobId] = (job.bookId, job.authorId)
                    }
                }
                await MainActor.run { self.startTimerIfNeeded() }
            } catch {
                // Fallback: scan local AuthorDataModel cache
                self.bootstrapFromLocalCache()
            }
        }
    }
    
    /// Fallback: scan the local AuthorDataModelSupabase cache for processing books
    private func bootstrapFromLocalCache() {
        queue.async {
            let authors = AuthorDataModel.shared.getAllAuthors()
            authors.forEach { author in
                author.books
                    .filter { $0.status == .processing }
                    .forEach { book in
                        if let jobId = book.processingJobId {
                            self.jobs[jobId] = (book.id, author.id)
                        }
                    }
            }
            DispatchQueue.main.async { self.startTimerIfNeeded() }
        }
    }

    func startMonitoring(jobId: String, bookId: UUID, authorId: UUID) {
        guard !jobId.isEmpty else { return }
        queue.async {
            self.jobs[jobId] = (bookId, authorId)
        }
        // Also create the generation job record in Supabase
        Task {
            try? await dataService.createGenerationJob(bookId: bookId, authorId: authorId, backendJobId: jobId)
        }
        DispatchQueue.main.async { self.startTimerIfNeeded() }
    }

    // MARK: - Polling
    private func startTimerIfNeeded() {
        guard pollingTimer == nil else { return }
        pollingTimer = Timer.scheduledTimer(withTimeInterval: 30.0, repeats: true) { [weak self] _ in
            self?.pollAllJobs()
        }
        if let pollingTimer = pollingTimer {
            RunLoop.main.add(pollingTimer, forMode: .common)
        }
        pollAllJobs() // immediate first tick
    }

    private func stopTimerIfNoJobs() {
        let hasJobs = queue.sync { !jobs.isEmpty }
        if !hasJobs {
            DispatchQueue.main.async {
                self.pollingTimer?.invalidate()
                self.pollingTimer = nil
            }
        }
    }

    private func pollAllJobs() {
        let snapshot = queue.sync { jobs }
        guard !snapshot.isEmpty else {
            stopTimerIfNoJobs()
            return
        }

        for (jobId, ids) in snapshot {
            checkGenerationStatus(jobId: jobId, bookId: ids.bookId, authorId: ids.authorId)
        }
    }

    // MARK: - Network
    private func checkGenerationStatus(jobId: String, bookId: UUID, authorId: UUID) {
        guard let url = URL(string: "\(backendBaseURL)/status/\(jobId)") else { return }
        guard let authHeader = authHeader else { return }

        var request = URLRequest(url: url)
        request.setValue(authHeader, forHTTPHeaderField: "Authorization")

        URLSession.shared.dataTask(with: request) { [weak self] data, _, error in
            guard let self = self else { return }

            if error != nil {
                return
            }

            guard
                let data = data,
                let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                let status = (json["status"] as? String)?.uppercased()
            else { return }

            let progressValue = json["progress"] as? Double ?? 0.0

            switch status {
            case "IN_QUEUE", "IN_PROGRESS":
                DispatchQueue.main.async {
                    self.updateBookProgress(bookId: bookId, authorId: authorId, progress: progressValue)
                }
                // Update progress in Supabase generation_jobs table
                Task {
                    try? await self.dataService.updateGenerationJobProgress(backendJobId: jobId, progress: progressValue)
                }
            case "COMPLETED":
                let output = json["output"] as? [String: Any]
                let success = output?["success"] as? Bool ?? true
                if !success {
                    let message = output?["error"] as? String ?? "Generation failed"
                    self.markFailed(jobId: jobId, bookId: bookId, authorId: authorId, error: message)
                    return
                }

                let chapters = output?["chapters"] as? [[String: Any]] ?? []
                let totalDuration = output?["totalDuration"] as? Double ?? 0.0
                _ = totalDuration
                if chapters.isEmpty {
                    self.markFailed(jobId: jobId, bookId: bookId, authorId: authorId, error: "No chapters returned")
                } else {
                    self.saveChaptersAndMarkReady(jobId: jobId, chapters: chapters, bookId: bookId, authorId: authorId)
                }
            case "FAILED", "CANCELLED", "TIMED_OUT":
                let message = (json["error"] as? String)
                    ?? ((json["output"] as? [String: Any])?["error"] as? String)
                    ?? "Generation failed"
                self.markFailed(jobId: jobId, bookId: bookId, authorId: authorId, error: message)
            default:
                break
            }
        }.resume()
    }
    
    private func updateBookProgress(bookId: UUID, authorId: UUID, progress: Double) {
        guard var author = AuthorDataModel.shared.getAuthorById(authorId),
              let bookIndex = author.books.firstIndex(where: { $0.id == bookId }) else {
            return
        }
        
        author.books[bookIndex].progress = progress
        AuthorDataModel.shared.updateAuthor(author)
        
        NotificationCenter.default.post(name: .bookProgressUpdated, object: nil, userInfo: ["bookId": bookId])
    }

    private func saveChaptersAndMarkReady(jobId: String, chapters: [[String: Any]], bookId: UUID, authorId: UUID) {
        
        DispatchQueue.main.async {
            guard let author = AuthorDataModel.shared.getAuthorById(authorId),
                  let bookIndex = author.books.firstIndex(where: { $0.id == bookId }) else {
                return
            }

            var updatedBook = author.books[bookIndex]

            // Map backend chapter objects onto AuthorChapter records by order
            // If chapters don't exist locally, create them from backend response
            for chapterData in chapters {
                guard let order = chapterData["order"] as? Int,
                      let title = chapterData["title"] as? String,
                      let audioUrl = chapterData["audioUrl"] as? String else { 
                    continue 
                }
                
                let duration = chapterData["duration"] as? Double ?? 0.0
                
                if let idx = updatedBook.chapters.firstIndex(where: { $0.order == order }) {
                    // Update existing chapter
                    updatedBook.chapters[idx].audioFileURL = audioUrl
                    updatedBook.chapters[idx].duration = duration
                } else {
                    // Create new chapter from backend response
                    var newChapter = AuthorChapter(bookId: bookId, title: title, order: order)
                    newChapter.audioFileURL = audioUrl
                    newChapter.duration = duration
                    updatedBook.chapters.append(newChapter)
                }
            }
            
            // Sort chapters by order to ensure correct sequence
            updatedBook.chapters.sort { $0.order < $1.order }

            updatedBook.status = .ready
            updatedBook.processingJobId = nil
            updatedBook.updatedAt = Date()

            let _ = AuthorDataModel.shared.updateBook(updatedBook, for: authorId)
            self.finishJob(jobId: jobId)

            Task {
                try? await self.dataService.completeGenerationJob(backendJobId: jobId, audioUrl: "")
                try? await AuthorDataModelSupabase.shared.updateBookStatus(bookId: bookId, status: "ready")
            }

            NotificationCenter.default.post(name: .bookStatusChanged, object: nil)
            NotificationCenter.default.post(name: NSNotification.Name("BookStatusChanged"), object: nil)
        }
    }

    private func markFailed(jobId: String, bookId: UUID, authorId: UUID, error: String) {
        // Mark as failed in Supabase
        Task {
            try? await dataService.failGenerationJob(backendJobId: jobId, errorMessage: error)
        }
        
        DispatchQueue.main.async {
            guard let author = AuthorDataModel.shared.getAuthorById(authorId),
                  let index = author.books.firstIndex(where: { $0.id == bookId }) else {
                return
            }

            var updatedBook = author.books[index]
            updatedBook.status = .draft
            updatedBook.processingJobId = nil
            updatedBook.updatedAt = Date()

            let _ = AuthorDataModel.shared.updateBook(updatedBook, for: authorId)
            self.finishJob(jobId: jobId)

            // Update book status in Supabase
            Task {
                try? await AuthorDataModelSupabase.shared.updateBookStatus(bookId: bookId, status: "draft")
            }

            NotificationCenter.default.post(name: .bookStatusChanged, object: nil)
            NotificationCenter.default.post(name: NSNotification.Name("BookStatusChanged"), object: nil)

        }
    }

    private func finishJob(jobId: String) {
        queue.async {
            self.jobs.removeValue(forKey: jobId)
        }
        stopTimerIfNoJobs()
    }
}
