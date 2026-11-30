//
//  AudiobookDownloadManager.swift
//  Resonance
//
//  Created on 3/10/26.
//

import Foundation
import UIKit
import SystemConfiguration

// MARK: - Notification Names
extension Notification.Name {
    static let downloadProgressUpdated = Notification.Name("AudiobookDownloadProgressUpdated")
    static let downloadCompleted = Notification.Name("AudiobookDownloadCompleted")
    static let downloadFailed = Notification.Name("AudiobookDownloadFailed")
    static let downloadPaused = Notification.Name("AudiobookDownloadPaused")
    static let downloadResumed = Notification.Name("AudiobookDownloadResumed")
}

// MARK: - Download Task Info
private struct DownloadTaskInfo {
    let bookId: UUID
    let chapterOrder: Int
    let audioUrl: String
    var retryCount: Int = 0
    var resumeData: Data?
}

// MARK: - Audiobook Download Manager
class AudiobookDownloadManager: NSObject {
    
    // MARK: - Singleton
    static let shared = AudiobookDownloadManager()
    
    // MARK: - Properties
    private var urlSession: URLSession!
    private var downloadTasks: [Int: DownloadTaskInfo] = [:] // taskIdentifier -> info
    private var activeDownloads: Set<UUID> = [] // bookIds currently downloading
    private let maxConcurrentDownloads = 3
    private var downloadQueue: [(bookId: UUID, chapters: [ListenerChapter])] = []
    
    private let fileManager = FileManager.default
    private let dataModel = ListenerDataModel.shared
    
    // Network monitoring
    private var isOnWiFi: Bool {
        var zeroAddress = sockaddr_in()
        zeroAddress.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        zeroAddress.sin_family = sa_family_t(AF_INET)
        
        guard let defaultRouteReachability = withUnsafePointer(to: &zeroAddress, {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                SCNetworkReachabilityCreateWithAddress(nil, $0)
            }
        }) else {
            return false
        }
        
        var flags: SCNetworkReachabilityFlags = []
        if !SCNetworkReachabilityGetFlags(defaultRouteReachability, &flags) {
            return false
        }
        
        let isReachable = flags.contains(.reachable)
        let needsConnection = flags.contains(.connectionRequired)
        let isWWAN = flags.contains(.isWWAN)
        
        return isReachable && !needsConnection && !isWWAN
    }
    
    // MARK: - Initialization
    private override init() {
        super.init()
        
        let configuration = URLSessionConfiguration.background(withIdentifier: "com.resonance.audiobook.download")
        configuration.isDiscretionary = false
        configuration.sessionSendsLaunchEvents = true
        urlSession = URLSession(configuration: configuration, delegate: self, delegateQueue: nil)
        
        // Observe network changes
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(networkStatusChanged),
            name: .init("kNetworkReachabilityChangedNotification"),
            object: nil
        )
    }
    
    // MARK: - Public API
    
    /// Start downloading an audiobook
    func startDownload(for audiobook: ListenerAudiobook) {
        guard !audiobook.chapters.isEmpty else {
            notifyDownloadFailed(bookId: audiobook.bookId, error: "No chapters found")
            return
        }
        
        // Check if already downloaded
        if let libraryItem = dataModel.getLibraryItem(audiobookId: audiobook.id),
           libraryItem.isDownloaded {
            return
        }
        
        // Check if already downloading
        if activeDownloads.contains(audiobook.bookId) {
            return
        }
        
        // Check WiFi-only preference
        if let userId = getCurrentUserId(),
           let listener = dataModel.getListener(for: userId),
           listener.preferences.wifiOnlyDownloads && !isOnWiFi {
            notifyDownloadFailed(bookId: audiobook.bookId, error: "WiFi connection required")
            return
        }
        
        // Check available storage
        guard hasEnoughStorage(for: audiobook) else {
            notifyDownloadFailed(bookId: audiobook.bookId, error: "Insufficient storage space")
            return
        }
        
        // Create download record
        let download = Download(audiobookId: audiobook.bookId, quality: getCurrentQuality())
        dataModel.addDownload(download)
        
        // Create directory structure
        createDownloadDirectories(for: audiobook.bookId)
        
        // Add to queue
        downloadQueue.append((bookId: audiobook.bookId, chapters: audiobook.chapters))
        activeDownloads.insert(audiobook.bookId)
        
        
        // Also download cover image
        if let coverURL = audiobook.coverImageURL {
            downloadCoverImage(coverURL: coverURL, bookId: audiobook.bookId)
        }
        
        // Start downloading chapters
        processDownloadQueue()
    }
    
    /// Pause a download
    func pauseDownload(for bookId: UUID) {
        guard activeDownloads.contains(bookId) else { return }
        
        // Cancel all tasks for this book
        urlSession.getAllTasks { tasks in
            for task in tasks {
                if let info = self.downloadTasks[task.taskIdentifier],
                   info.bookId == bookId {
                    task.cancel()
                }
            }
        }
        
        activeDownloads.remove(bookId)
        if let download = dataModel.getDownload(for: bookId) {
            dataModel.pauseDownload(download.id)
        }
        
        NotificationCenter.default.post(
            name: .downloadPaused,
            object: nil,
            userInfo: ["bookId": bookId]
        )
        
    }
    
    /// Resume a paused download
    func resumeDownload(for bookId: UUID) {
        guard let audiobook = getAudiobook(for: bookId) else { return }
        
        // Check WiFi if required
        if let userId = getCurrentUserId(),
           let listener = dataModel.getListener(for: userId),
           listener.preferences.wifiOnlyDownloads && !isOnWiFi {
            notifyDownloadFailed(bookId: bookId, error: "WiFi connection required")
            return
        }
        
        activeDownloads.insert(bookId)
        downloadQueue.append((bookId: bookId, chapters: audiobook.chapters))
        if let download = dataModel.getDownload(for: bookId) {
            dataModel.resumeDownload(download.id)
        }
        
        NotificationCenter.default.post(
            name: .downloadResumed,
            object: nil,
            userInfo: ["bookId": bookId]
        )
        
        processDownloadQueue()
    }
    
    /// Cancel a download and delete partial files
    func cancelDownload(for bookId: UUID) {
        // Cancel all tasks
        urlSession.getAllTasks { tasks in
            for task in tasks {
                if let info = self.downloadTasks[task.taskIdentifier],
                   info.bookId == bookId {
                    task.cancel()
                    self.downloadTasks.removeValue(forKey: task.taskIdentifier)
                }
            }
        }
        
        activeDownloads.remove(bookId)
        downloadQueue.removeAll { $0.bookId == bookId }
        
        // Delete partial files
        deleteDownloadedFiles(for: bookId)
        
        // Remove download record
        dataModel.deleteDownload(bookId)
        
    }
    
    /// Delete downloaded files for a book
    func deleteDownloadedFiles(for bookId: UUID) {
        let bookDirectory = getBookDirectory(for: bookId)
        
        do {
            if fileManager.fileExists(atPath: bookDirectory.path) {
                try fileManager.removeItem(at: bookDirectory)
            }
            
            // Update library item
        if let libraryItem = dataModel.getLibraryItemByBookId(bookId: bookId) {
            var updatedItem = libraryItem
            updatedItem.isDownloaded = false
            dataModel.updateLibraryItem(updatedItem)
        }
        
        // Remove download record
        if let download = dataModel.getDownload(for: bookId) {
            dataModel.deleteDownload(download.id)
        }
        } catch {
        }
    }
    
    /// Check if an audiobook is downloaded
    func isDownloaded(bookId: UUID) -> Bool {
        guard let audiobook = getAudiobook(for: bookId) else { return false }
        
        let bookDirectory = getBookDirectory(for: bookId)
        guard fileManager.fileExists(atPath: bookDirectory.path) else { return false }
        
        // Check if all chapters exist
        for chapter in audiobook.chapters {
            let chapterURL = getChapterURL(bookId: bookId, chapterOrder: chapter.order)
            if !fileManager.fileExists(atPath: chapterURL.path) {
                return false
            }
        }
        
        return true
    }
    
    /// Get download progress for a book
    func getDownloadProgress(for bookId: UUID) -> Double {
        if let download = dataModel.getDownload(for: bookId) {
            return download.progress
        }
        return 0.0
    }
    
    // MARK: - Private Methods
    
    private func processDownloadQueue() {
        guard !downloadQueue.isEmpty else { return }
        
        // Count active download tasks
        urlSession.getAllTasks { [weak self] tasks in
            guard let self = self else { return }
            
            let activeTaskCount = tasks.filter { $0.state == .running }.count
            let slotsAvailable = self.maxConcurrentDownloads - activeTaskCount
            
            guard slotsAvailable > 0 else { return }
            
            // Process next in queue
            if let nextDownload = self.downloadQueue.first {
                self.downloadQueue.removeFirst()
                self.downloadChapters(bookId: nextDownload.bookId, chapters: nextDownload.chapters)
            }
        }
    }
    
    private func downloadChapters(bookId: UUID, chapters: [ListenerChapter]) {
        var totalSize: Int64 = 0
        var downloadedSize: Int64 = 0
        let chapterCount = chapters.count
        var completedChapters = 0
        
        // Estimate total size (5MB per chapter as estimate)
        totalSize = Int64(chapterCount * 5 * 1024 * 1024)
        
        for chapter in chapters {
            guard let audioUrl = chapter.audioUrl, !audioUrl.isEmpty else {
                continue
            }
            
            // Check if already downloaded
            let chapterURL = getChapterURL(bookId: bookId, chapterOrder: chapter.order)
            if fileManager.fileExists(atPath: chapterURL.path) {
                completedChapters += 1
                downloadedSize += Int64(5 * 1024 * 1024) // Estimate
                updateDownloadProgress(bookId: bookId, progress: Double(completedChapters) / Double(chapterCount))
                continue
            }
            
            guard let url = URL(string: audioUrl) else {
                continue
            }
            
            let task = urlSession.downloadTask(with: url)
            downloadTasks[task.taskIdentifier] = DownloadTaskInfo(
                bookId: bookId,
                chapterOrder: chapter.order,
                audioUrl: audioUrl
            )
            
            task.resume()
        }
        
        // Update initial download record
        if var download = dataModel.getDownload(for: bookId) {
            download.status = .downloading
            download.fileSize = totalSize
            download.downloadedSize = downloadedSize
            dataModel.updateDownload(download)
        }
    }
    
    private func downloadCoverImage(coverURL: String, bookId: UUID) {
        guard let url = URL(string: coverURL) else { return }
        
        URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
            guard let self = self,
                  let data = data,
                  error == nil else {
                return
            }
            
            // Save to Images directory
            let imageURL = self.getCoverImageURL(for: bookId)
            do {
                try data.write(to: imageURL)
            } catch {
            }
        }.resume()
    }
    
    private func updateDownloadProgress(bookId: UUID, progress: Double) {
        guard var download = dataModel.getDownload(for: bookId) else { return }
        
        download.progress = progress
        download.downloadedSize = Int64(Double(download.fileSize) * progress)
        dataModel.updateDownload(download)
        
        NotificationCenter.default.post(
            name: .downloadProgressUpdated,
            object: nil,
            userInfo: [
                "bookId": bookId,
                "progress": progress
            ]
        )
    }
    
    private func completeDownload(bookId: UUID) {
        
        guard var download = dataModel.getDownload(for: bookId) else {
            return
        }
        
        download.status = .completed
        download.progress = 1.0
        download.downloadedAt = Date()
        dataModel.updateDownload(download)
        
        // Update library item
        if let libraryItem = dataModel.getLibraryItemByBookId(bookId: bookId) {
            var updatedItem = libraryItem
            updatedItem.isDownloaded = true
            dataModel.updateLibraryItem(updatedItem)
        } else {
        }
        
        activeDownloads.remove(bookId)
        
        NotificationCenter.default.post(
            name: .downloadCompleted,
            object: nil,
            userInfo: ["bookId": bookId]
        )
        
        
        // Process next in queue
        processDownloadQueue()
    }
    
    private func notifyDownloadFailed(bookId: UUID, error: String) {
        if var download = dataModel.getDownload(for: bookId) {
            download.status = .failed
            dataModel.updateDownload(download)
        }
        
        activeDownloads.remove(bookId)
        
        NotificationCenter.default.post(
            name: .downloadFailed,
            object: nil,
            userInfo: [
                "bookId": bookId,
                "error": error
            ]
        )
        
        
        // Process next in queue
        processDownloadQueue()
    }
    
    // MARK: - File Management
    
    private func createDownloadDirectories(for bookId: UUID) {
        let bookDirectory = getBookDirectory(for: bookId)
        let imagesDirectory = getImagesDirectory()
        
        do {
            try fileManager.createDirectory(at: bookDirectory, withIntermediateDirectories: true)
            try fileManager.createDirectory(at: imagesDirectory, withIntermediateDirectories: true)
        } catch {
        }
    }
    
    private func getBookDirectory(for bookId: UUID) -> URL {
        let documentsPath = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return documentsPath.appendingPathComponent("Audio/\(bookId.uuidString)")
    }
    
    private func getChapterURL(bookId: UUID, chapterOrder: Int) -> URL {
        let bookDirectory = getBookDirectory(for: bookId)
        return bookDirectory.appendingPathComponent("ch-\(chapterOrder).m4a")
    }
    
    private func getImagesDirectory() -> URL {
        let documentsPath = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return documentsPath.appendingPathComponent("Images")
    }
    
    private func getCoverImageURL(for bookId: UUID) -> URL {
        let imagesDirectory = getImagesDirectory()
        return imagesDirectory.appendingPathComponent("\(bookId.uuidString).jpg")
    }
    
    // MARK: - Helper Methods
    
    private func hasEnoughStorage(for audiobook: ListenerAudiobook) -> Bool {
        guard let systemAttributes = try? fileManager.attributesOfFileSystem(forPath: NSHomeDirectory()),
              let freeSize = systemAttributes[.systemFreeSize] as? NSNumber else {
            return true // Can't determine, allow download
        }
        
        let minimumRequired: Int64 = 500 * 1024 * 1024 // 500MB
        let estimatedSize: Int64 = Int64(audiobook.chapters.count * 5 * 1024 * 1024) // 5MB per chapter
        
        return freeSize.int64Value > (minimumRequired + estimatedSize)
    }
    
    private func getCurrentUserId() -> UUID? {
        return UserDataModel.shared.getCurrentUser()?.id
    }
    
    private func getCurrentQuality() -> ListenerDownloadQuality {
        guard let userId = getCurrentUserId(),
              let listener = dataModel.getListener(for: userId) else {
            return .high
        }
        return listener.preferences.downloadQuality
    }
    
    private func getAudiobook(for bookId: UUID) -> ListenerAudiobook? {
        // Try to get from library first (by bookId)
        if let libraryItem = dataModel.getLibraryItemByBookId(bookId: bookId) {
            return libraryItem.audiobook
        }
        
        // Try SharedBookModel
        return SharedBookModel.shared.getAudiobook(by: bookId)
    }
    
    @objc private func networkStatusChanged() {
        // Check if WiFi-only preference is enabled
        guard let userId = getCurrentUserId(),
              let listener = dataModel.getListener(for: userId),
              listener.preferences.wifiOnlyDownloads else {
            return
        }
        
        // Pause downloads if not on WiFi
        if !isOnWiFi {
            for bookId in activeDownloads {
                pauseDownload(for: bookId)
            }
        }
    }
}

// MARK: - URLSessionDownloadDelegate
extension AudiobookDownloadManager: URLSessionDownloadDelegate {
    
    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        guard let taskInfo = downloadTasks[downloadTask.taskIdentifier] else { return }
        
        let destinationURL = getChapterURL(bookId: taskInfo.bookId, chapterOrder: taskInfo.chapterOrder)
        
        do {
            // Remove existing file if present
            if fileManager.fileExists(atPath: destinationURL.path) {
                try fileManager.removeItem(at: destinationURL)
            }
            
            // Move downloaded file to destination
            try fileManager.moveItem(at: location, to: destinationURL)
            
            
            // Update progress
            updateChapterProgress(bookId: taskInfo.bookId)
            
        } catch {
            retryDownload(taskInfo: taskInfo, taskIdentifier: downloadTask.taskIdentifier)
        }
        
        downloadTasks.removeValue(forKey: downloadTask.taskIdentifier)
    }
    
    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        guard let taskInfo = downloadTasks[downloadTask.taskIdentifier] else { return }
        
        // Update overall progress (approximate)
        if let audiobook = getAudiobook(for: taskInfo.bookId) {
            let chapterProgress = Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)
            let overallProgress = (Double(taskInfo.chapterOrder) + chapterProgress) / Double(audiobook.chapters.count)
            
            DispatchQueue.main.async {
                self.updateDownloadProgress(bookId: taskInfo.bookId, progress: overallProgress)
            }
        }
    }
    
    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let error = error else { return }
        guard let taskInfo = downloadTasks[task.taskIdentifier] else { return }
        
        
        // Check if resumable
        let nsError = error as NSError
        if let resumeData = nsError.userInfo[NSURLSessionDownloadTaskResumeData] as? Data {
            var updatedInfo = taskInfo
            updatedInfo.resumeData = resumeData
            downloadTasks[task.taskIdentifier] = updatedInfo
        }
        
        retryDownload(taskInfo: taskInfo, taskIdentifier: task.taskIdentifier)
    }
    
    private func updateChapterProgress(bookId: UUID) {
        guard let audiobook = getAudiobook(for: bookId) else {
            return
        }
        
        
        var completedChapters = 0
        for chapter in audiobook.chapters {
            let chapterURL = getChapterURL(bookId: bookId, chapterOrder: chapter.order)
            let exists = fileManager.fileExists(atPath: chapterURL.path)
            if exists {
                completedChapters += 1
            }
        }
        
        let progress = Double(completedChapters) / Double(audiobook.chapters.count)
        updateDownloadProgress(bookId: bookId, progress: progress)
        
        // Check if all chapters completed
        if completedChapters == audiobook.chapters.count {
            completeDownload(bookId: bookId)
        } else {
        }
    }
    
    private func retryDownload(taskInfo: DownloadTaskInfo, taskIdentifier: Int) {
        var updatedInfo = taskInfo
        updatedInfo.retryCount += 1
        
        guard updatedInfo.retryCount <= 3 else {
            notifyDownloadFailed(bookId: taskInfo.bookId, error: "Maximum retry attempts reached")
            downloadTasks.removeValue(forKey: taskIdentifier)
            return
        }
        
        
        // Retry with resume data if available
        let newTask: URLSessionDownloadTask
        if let resumeData = updatedInfo.resumeData {
            newTask = urlSession.downloadTask(withResumeData: resumeData)
        } else if let url = URL(string: taskInfo.audioUrl) {
            newTask = urlSession.downloadTask(with: url)
        } else {
            notifyDownloadFailed(bookId: taskInfo.bookId, error: "Invalid URL")
            downloadTasks.removeValue(forKey: taskIdentifier)
            return
        }
        
        downloadTasks.removeValue(forKey: taskIdentifier)
        downloadTasks[newTask.taskIdentifier] = updatedInfo
        newTask.resume()
    }
}
