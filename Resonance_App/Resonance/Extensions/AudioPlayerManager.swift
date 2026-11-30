//
//  AudioPlayerManager.swift
//  Resonance
//
//  Created by Ramanjot Singh on 4/12/25.
//

import Foundation
import AVFoundation
import UIKit

// MARK: - Notification Names
extension Notification.Name {
    static let audioPlaybackStateChanged = Notification.Name("AudioPlaybackStateChanged")
    static let audioProgressUpdated = Notification.Name("AudioProgressUpdated")
    static let audioChapterChanged = Notification.Name("AudioChapterChanged")
    static let audiobookUnavailable = Notification.Name("AudiobookUnavailable")
}

enum AudiobookNavigationDirection {
    case next
    case previous
}

// MARK: - Audio Player Manager
class AudioPlayerManager: NSObject {

    // MARK: - Singleton
    static let shared = AudioPlayerManager()
    static let draftPreviewTag = "__draft_preview_only__"

    // MARK: - Properties
    private var avPlayer: AVPlayer?
    private var timeObserverToken: Any?
    private var observedPlayerItem: AVPlayerItem?

    private var currentAudiobook: ListenerAudiobook?
    private var currentExperienceMode: ListenerExperienceMode?
    private var currentChapterIndex: Int = 0
    private var playbackSpeed: Float = 1.0
    private var isPlaying: Bool = false
    private var shouldAutoPlayWhenReady: Bool = false

    private var lastSaveTime: Date = Date()
    private let saveInterval: TimeInterval = 5.0
    private var analyticsSessionStartPosition: TimeInterval?
    
    // MARK: - Initialization
    private override init() {
        super.init()
        setupAudioSession()
        setupNotificationObservers()
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
        detachPlayerItemObserver()
        if let token = timeObserverToken {
            avPlayer?.removeTimeObserver(token)
        }
    }
    
    // MARK: - Audio Session Setup
    private func setupAudioSession() {
        do {
            let audioSession = AVAudioSession.sharedInstance()
            try audioSession.setCategory(.playback, mode: .spokenAudio, options: [])
            try audioSession.setActive(true)
        } catch {
            // Audio session setup failed
        }
    }
    
    // MARK: - Notification Observers
    private func setupNotificationObservers() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAudioInterruption),
            name: AVAudioSession.interruptionNotification,
            object: nil
        )
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleRouteChange),
            name: AVAudioSession.routeChangeNotification,
            object: nil
        )
    }
    
    @objc private func handleAudioInterruption(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let typeValue = userInfo[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: typeValue) else {
            return
        }
        
        switch type {
        case .began:
            // Interruption began - pause playback
            if isPlaying {
                pause()
            }
        case .ended:
            // Interruption ended
            guard let optionsValue = userInfo[AVAudioSessionInterruptionOptionKey] as? UInt else {
                return
            }
            let options = AVAudioSession.InterruptionOptions(rawValue: optionsValue)
            if options.contains(.shouldResume) {
                // Resume playback if appropriate
                play()
            }
        @unknown default:
            break
        }
    }
    
    @objc private func handleRouteChange(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let reasonValue = userInfo[AVAudioSessionRouteChangeReasonKey] as? UInt,
              let reason = AVAudioSession.RouteChangeReason(rawValue: reasonValue) else {
            return
        }

        if case .oldDeviceUnavailable = reason, isPlaying {
            if shouldPauseForOldDeviceUnavailable(userInfo: userInfo) {
                pause()
            }
        }
    }

    // MARK: - Load Audiobook
    func loadAudiobook(_ audiobook: ListenerAudiobook, experienceMode: ListenerExperienceMode, startPosition: TimeInterval = 0, currentChapter: Int = 0) {
        stopPlayback()
        analyticsSessionStartPosition = nil

        // Check if audiobook has chapters
        guard !audiobook.chapters.isEmpty else {
            currentAudiobook = nil
            return
        }
        
        // Determine starting chapter from startPosition or supplied index
        let startChapterIdx: Int
        if startPosition > 0 {
            startChapterIdx = chapterIndex(forAbsoluteTime: startPosition, in: audiobook)
        } else {
            startChapterIdx = max(0, min(currentChapter, audiobook.chapters.count - 1))
        }

        currentAudiobook = audiobook
        currentExperienceMode = experienceMode
        currentChapterIndex = startChapterIdx
        isPlaying = false

        loadChapterAtIndex(startChapterIdx, seekToAbsoluteTime: startPosition)

        // Save to data model
        let nowPlaying = NowPlaying(
            audiobookId: audiobook.id,
            currentPosition: startPosition,
            currentChapter: startChapterIdx,
            experienceMode: experienceMode,
            playbackSpeed: Double(playbackSpeed),
            isPlaying: false,
            lastUpdated: Date()
        )
        ListenerDataModel.shared.setNowPlaying(nowPlaying)

        // Add to library if not already there
        // For guest users, only add if they can access this book
        if ListenerDataModel.shared.getLibraryItem(audiobookId: audiobook.id) == nil {
            // Check guest access before adding to library
            if let currentUser = UserDataModelSupabase.shared.cachedCurrentUser,
               currentUser.isGuest {
                // Guest user - validate they can access this book
                if !GuestAccessManager.shared.canAccessBook(bookId: audiobook.id) {
                    // Don't add to library or load the book
                    return
                }
            }
            ListenerDataModel.shared.addToLibrary(audiobook)
        }

        postPlaybackStateNotification()
        postProgressNotification()
    }

    // MARK: - Private Chapter Loading

    private func loadChapterAtIndex(_ index: Int, seekToAbsoluteTime: TimeInterval = 0) {
        guard let book = currentAudiobook,
              index >= 0, index < book.chapters.count else {
            return
        }

        let chapter = book.chapters[index]

        // Remove old time observer
        if let token = timeObserverToken {
            avPlayer?.removeTimeObserver(token)
            timeObserverToken = nil
        }
        detachPlayerItemObserver()
        // Stop watching old item end
        NotificationCenter.default.removeObserver(self, name: .AVPlayerItemDidPlayToEndTime, object: nil)

        // Build player item
        let playerItem = resolvePlayerItem(for: chapter, in: book)

        if avPlayer == nil {
            avPlayer = AVPlayer(playerItem: playerItem)
            avPlayer?.automaticallyWaitsToMinimizeStalling = false
        } else {
            avPlayer?.replaceCurrentItem(with: playerItem)
        }
        playerItem.preferredForwardBufferDuration = 0.2
        
        // Add KVO observer for player item status
        playerItem.addObserver(self, forKeyPath: "status", options: [.new], context: nil)
        observedPlayerItem = playerItem

        // Seek within the chapter if needed
        let localTime = max(0, seekToAbsoluteTime - chapter.startTime)
        if localTime > 0.5 {
            let cmTime = CMTime(seconds: localTime, preferredTimescale: 1000)
            avPlayer?.seek(to: cmTime, toleranceBefore: .zero, toleranceAfter: .zero)
        }

        // Periodic time observer (fires every 1 second on main queue)
        let interval = CMTime(seconds: 1.0, preferredTimescale: 1)
        timeObserverToken = avPlayer?.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] _ in
            self?.periodicTimerFired()
        }

        // Watch for chapter end
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(chapterFinished),
            name: .AVPlayerItemDidPlayToEndTime,
            object: playerItem
        )

        if isPlaying {
            startPlaybackIfPossible()
        }
    }

    private func resolvePlayerItem(for chapter: ListenerChapter, in book: ListenerAudiobook) -> AVPlayerItem {
        let hasAnyChapterStream = book.chapters.contains { !($0.audioUrl ?? "").isEmpty }
        let isDraftPreview = book.tags.contains(Self.draftPreviewTag)

        // 1. Offline per-chapter file (downloaded for offline use)
        if !isDraftPreview,
           let offlineURL = localChapterURL(bookId: book.bookId, chapterOrder: chapter.order),
           isPlayableLocalFile(offlineURL) {
            return AVPlayerItem(url: offlineURL)
        }
        
        // 2. Stream from Supabase
        if let urlString = chapter.audioUrl, !urlString.isEmpty {
            if let url = URL(string: urlString) {
                let playerItem = AVPlayerItem(url: url)
                
                // Add observer for player item status
                NotificationCenter.default.addObserver(
                    forName: .AVPlayerItemNewErrorLogEntry,
                    object: playerItem,
                    queue: .main
                ) { notification in
                    // Error logging removed
                }
                
                return playerItem
            }
        }
        
        // 3. Legacy: single local audio file (backward compatibility).
        // Only use this when chapter streams are not available at all.
        if !isDraftPreview,
           !hasAnyChapterStream,
           let audioFilePath = book.audioFileURL,
           !audioFilePath.isEmpty {
            if let remoteURL = URL(string: audioFilePath),
               let scheme = remoteURL.scheme?.lowercased(),
               scheme == "http" || scheme == "https" {
                return AVPlayerItem(url: remoteURL)
            }

            let docsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            let fileURL = docsPath.appendingPathComponent(audioFilePath)
            if isPlayableLocalFile(fileURL) {
                return AVPlayerItem(url: fileURL)
            }
        }
        
        // 4. UUID-based lookup for downloaded audiobooks
        if !isDraftPreview {
            let docsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            let uuidURL = docsPath.appendingPathComponent("\(book.id.uuidString).m4a")
            if isPlayableLocalFile(uuidURL) {
                return AVPlayerItem(url: uuidURL)
            }
        }
        
        // 5. Bundle fallback (sample audio) – accept either m4a or wav
        if let bundleURL = Bundle.main.url(forResource: "sample_audio", withExtension: "m4a") ??
            Bundle.main.url(forResource: "sample_audio", withExtension: "wav") {
            return AVPlayerItem(url: bundleURL)
        }
        
        // 6. On-device generated silent clip (keeps player stable when no audio exists)
        if let generatedURL = ensureSampleAudioURL() {
            return AVPlayerItem(url: generatedURL)
        }
        
        // Empty item as last resort
        return AVPlayerItem(url: URL(string: "about:blank")!)
    }

    /// Ensures a tiny silent audio file exists in the app's Documents directory so playback
    /// never fails when sample data lacks real audio. Returns the file URL if available.
    private func ensureSampleAudioURL() -> URL? {
        let fm = FileManager.default
        let docs = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let url = docs.appendingPathComponent("sample_audio.wav")
        if fm.fileExists(atPath: url.path) {
            return url
        }
        // Generate 1 second of silence (44.1 kHz, mono)
        let sampleRate: Double = 44_100
        let durationSeconds: Double = 1.0
        let frameCount = AVAudioFrameCount(sampleRate * durationSeconds)

        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else {
            return nil
        }
        buffer.frameLength = frameCount // buffer is zeroed by default => silence

        do {
            let file = try AVAudioFile(forWriting: url, settings: format.settings)
            try file.write(from: buffer)
            return url
        } catch {

            return nil
        }
    }

    /// Quick validity check for local audio files: must exist and be at least ~2KB.
    private func isPlayableLocalFile(_ url: URL) -> Bool {
        let fm = FileManager.default
        guard fm.fileExists(atPath: url.path) else { return false }
        if let attrs = try? fm.attributesOfItem(atPath: url.path),
           let size = attrs[.size] as? NSNumber {
            if size.intValue < 2_048 {
                return false
            }
        }
        return true
    }

    @objc private func chapterFinished() {
        guard let book = currentAudiobook,
              !book.chapters.isEmpty else { return }

        // Track play completion before moving to next chapter
        trackPlayEvent(completionPercentage: 100.0)

        if currentChapterIndex < book.chapters.count - 1 {
            let nextIndex = currentChapterIndex + 1
            currentChapterIndex = nextIndex
            loadChapterAtIndex(nextIndex)
            if isPlaying {
                startPlaybackIfPossible()
            }
            postChapterChangeNotification()
        } else {
            handleAudiobookCompletion()
        }
    }

    private func stopPlayback() {
        flushListeningSessionAnalyticsIfNeeded()
        avPlayer?.pause()
        shouldAutoPlayWhenReady = false
        if let token = timeObserverToken {
            avPlayer?.removeTimeObserver(token)
            timeObserverToken = nil
        }
        detachPlayerItemObserver()
        NotificationCenter.default.removeObserver(self, name: .AVPlayerItemDidPlayToEndTime, object: nil)
        avPlayer?.replaceCurrentItem(with: nil)
        analyticsSessionStartPosition = nil
    }
    
    // MARK: - Playback Controls
    func play() {
        guard let audiobook = currentAudiobook else {
            return
        }
        
        guard !audiobook.chapters.isEmpty else {
            return
        }

        isPlaying = true
        startPlaybackIfPossible()
        markListeningSessionStartIfNeeded()

        ListenerDataModel.shared.updateNowPlaying(
            currentPosition: getCurrentTime(),
            currentChapter: currentChapterIndex,
            isPlaying: true
        )

        postPlaybackStateNotification()
    }

    func pause() {
        guard currentAudiobook != nil else { return }

        flushListeningSessionAnalyticsIfNeeded()
        avPlayer?.pause()
        isPlaying = false
        shouldAutoPlayWhenReady = false
        saveCurrentState()

        ListenerDataModel.shared.updateNowPlaying(
            currentPosition: getCurrentTime(),
            currentChapter: currentChapterIndex,
            isPlaying: false
        )

        postPlaybackStateNotification()
    }

    func togglePlayPause() {
        if isPlaying { pause() } else { play() }
    }

    func seek(to absoluteTime: TimeInterval) {
        guard let book = currentAudiobook,
              !book.chapters.isEmpty else { return }

        if isPlaying {
            flushListeningSessionAnalyticsIfNeeded()
        }

        let clampedTime = max(0, min(absoluteTime, book.duration))
        let targetChapterIdx = chapterIndex(forAbsoluteTime: clampedTime, in: book)
        guard targetChapterIdx < book.chapters.count else { return }
        let targetChapter = book.chapters[targetChapterIdx]
        let localTime = max(0, clampedTime - targetChapter.startTime)

        if targetChapterIdx != currentChapterIndex {
            let wasPlaying = isPlaying
            currentChapterIndex = targetChapterIdx
            loadChapterAtIndex(targetChapterIdx, seekToAbsoluteTime: clampedTime)
            if wasPlaying {
                startPlaybackIfPossible()
            }
            postChapterChangeNotification()
        } else {
            let cmTime = CMTime(seconds: localTime, preferredTimescale: 1000)
            avPlayer?.seek(to: cmTime, toleranceBefore: .zero, toleranceAfter: .zero)
        }

        saveCurrentState()
        postProgressNotification()
        if isPlaying {
            analyticsSessionStartPosition = clampedTime
        }
    }

    func setPlaybackSpeed(_ speed: Float) {
        playbackSpeed = max(0.5, min(speed, 2.0))
        if isPlaying {
            avPlayer?.rate = playbackSpeed
        }

        ListenerDataModel.shared.updateNowPlaying(
            currentPosition: getCurrentTime(),
            currentChapter: currentChapterIndex,
            isPlaying: isPlaying
        )

        postPlaybackStateNotification()
    }

    func skipForward(_ seconds: TimeInterval = 15) {
        seek(to: getCurrentTime() + seconds)
    }

    func skipBackward(_ seconds: TimeInterval = 15) {
        seek(to: max(0, getCurrentTime() - seconds))
    }
    
    // MARK: - Chapter Navigation
    func nextChapter() {
        guard let audiobook = currentAudiobook,
              !audiobook.chapters.isEmpty,
              currentChapterIndex < audiobook.chapters.count - 1 else {
            return
        }
        jumpToChapter(currentChapterIndex + 1)
    }

    func previousChapter() {
        guard currentAudiobook != nil else { return }

        // If more than 3 seconds into this chapter, restart it
        let localTime = avPlayer?.currentItem?.currentTime().seconds ?? 0
        let validLocal = (localTime.isNaN || localTime.isInfinite) ? 0 : localTime
        if validLocal > 3.0 {
            avPlayer?.seek(to: .zero)
            return
        }

        guard currentChapterIndex > 0 else {
            avPlayer?.seek(to: .zero)
            return
        }

        jumpToChapter(currentChapterIndex - 1)
    }

    func jumpToChapter(_ chapterIndex: Int) {
        guard let audiobook = currentAudiobook,
              !audiobook.chapters.isEmpty,
              chapterIndex >= 0,
              chapterIndex < audiobook.chapters.count else {
            return
        }

        let wasPlaying = isPlaying
        currentChapterIndex = chapterIndex
        loadChapterAtIndex(chapterIndex)

        if wasPlaying {
            startPlaybackIfPossible()
        }

        postChapterChangeNotification()
    }

    // MARK: - Book Navigation
    func playAdjacentAudiobook(
        _ direction: AudiobookNavigationDirection,
        preferredExperienceMode: ListenerExperienceMode? = nil
    ) -> ListenerAudiobook? {
        guard let current = currentAudiobook else { return nil }

        let queue = buildNavigableAudiobookQueue(currentAudiobook: current)
        guard !queue.isEmpty else { return nil }

        let mode = preferredExperienceMode ?? currentExperienceMode ?? .pureNarration

        guard let currentIndex = queue.firstIndex(where: { $0.bookId == current.bookId || $0.id == current.id }) else {
            let fallback = (direction == .next) ? queue.first! : queue.last!
            loadAudiobook(fallback, experienceMode: mode)
            play()
            return fallback
        }

        // Nothing to navigate when only one book is available.
        guard queue.count > 1 else { return nil }

        let targetIndex: Int
        switch direction {
        case .next:
            targetIndex = (currentIndex + 1) % queue.count
        case .previous:
            targetIndex = (currentIndex == 0) ? queue.count - 1 : currentIndex - 1
        }

        let target = queue[targetIndex]
        loadAudiobook(target, experienceMode: mode)
        play()
        return target
    }
    
    // MARK: - Getters
    func getCurrentAudiobook() -> ListenerAudiobook? {
        return currentAudiobook
    }

    func getCurrentExperienceMode() -> ListenerExperienceMode? {
        return currentExperienceMode
    }

    func getCurrentTime() -> TimeInterval {
        guard let book = currentAudiobook,
              !book.chapters.isEmpty,
              book.chapters.indices.contains(currentChapterIndex) else { return 0 }
        let chapter = book.chapters[currentChapterIndex]
        let localSecs = avPlayer?.currentItem?.currentTime().seconds ?? 0
        let validLocal = (localSecs.isNaN || localSecs.isInfinite) ? 0 : localSecs
        return chapter.startTime + validLocal
    }

    func getDuration() -> TimeInterval {
        return currentAudiobook?.duration ?? 0
    }

    func isCurrentlyPlaying() -> Bool {
        return isPlaying
    }

    func getCurrentChapterIndex() -> Int {
        return currentChapterIndex
    }

    func getCurrentProgress() -> Float {
        let dur = getDuration()
        guard dur > 0 && dur.isFinite else { return 0 }
        return Float(getCurrentTime() / dur)
    }

    func getCurrentPlaybackSpeed() -> Float {
        return playbackSpeed
    }
    
    // MARK: - State Management
    func saveCurrentState() {
        guard let audiobook = currentAudiobook else { return }

        let currentTime = getCurrentTime()
        let duration = audiobook.duration
        let progress = (duration > 0 && duration.isFinite) ? Double(currentTime / duration) : 0

        ListenerDataModel.shared.updateLibraryItemProgress(
            audiobookId: audiobook.id,
            progress: progress,
            currentChapter: currentChapterIndex,
            currentPosition: currentTime
        )

        ListenerDataModel.shared.updateNowPlaying(
            currentPosition: currentTime,
            currentChapter: currentChapterIndex,
            isPlaying: isPlaying
        )

        lastSaveTime = Date()
    }

    func restoreLastSession() {
        guard let nowPlaying = ListenerDataModel.shared.getNowPlaying(),
              let audiobook = ListenerDataModel.shared.getAudiobook(by: nowPlaying.audiobookId) else {
            return
        }

        loadAudiobook(
            audiobook,
            experienceMode: nowPlaying.experienceMode,
            startPosition: nowPlaying.currentPosition,
            currentChapter: nowPlaying.currentChapter
        )

        setPlaybackSpeed(Float(nowPlaying.playbackSpeed))
    }

    func clearPlayback() {
        stopPlayback()
        avPlayer = nil

        currentAudiobook = nil
        currentExperienceMode = nil
        currentChapterIndex = 0
        isPlaying = false

        ListenerDataModel.shared.clearNowPlaying()
    }

    @discardableResult
    func handleRemovedAudiobook(bookId: UUID) -> Bool {
        guard let currentAudiobook else { return false }
        guard currentAudiobook.id == bookId || currentAudiobook.bookId == bookId else {
            return false
        }

        let removedTitle = currentAudiobook.title
        clearPlayback()

        DispatchQueue.main.async {
            NotificationCenter.default.post(
                name: .audiobookUnavailable,
                object: nil,
                userInfo: [
                    "bookId": bookId,
                    "title": removedTitle
                ]
            )
        }

        return true
    }
    
    // MARK: - Periodic Timer (called by AVPlayer's time observer)
    @objc private func periodicTimerFired() {
        guard let audiobook = currentAudiobook,
              !audiobook.chapters.isEmpty else { return }

        postProgressNotification()

        if Date().timeIntervalSince(lastSaveTime) >= saveInterval {
            saveCurrentState()
        }
    }

    // MARK: - Audiobook Completion
    private func handleAudiobookCompletion() {
        guard let audiobook = currentAudiobook else { return }

        let duration = audiobook.duration
        guard duration > 0 && duration.isFinite else {
            return
        }

        flushListeningSessionAnalyticsIfNeeded()

        // Track final play event
        trackPlayEvent(completionPercentage: 100.0)
        Task {
            await AnalyticsService.shared.trackBookCompleted(
                publishedBookId: audiobook.bookId,
                authorId: audiobook.authorId
            )
        }

        pause()

        ListenerDataModel.shared.updateLibraryItemProgress(
            audiobookId: audiobook.id,
            progress: 1.0,
            currentChapter: max(0, audiobook.chapters.count - 1),
            currentPosition: duration
        )

        var listener = ListenerDataModel.shared.currentListener
        listener?.stats.booksCompleted += 1
        if let updatedListener = listener {
            ListenerDataModel.shared.updateListener(updatedListener)
        }

        DispatchQueue.main.async {
            NotificationCenter.default.post(
                name: Notification.Name("AudiobookCompleted"),
                object: nil,
                userInfo: ["audiobook": audiobook]
            )
        }
    }

    // MARK: - Audio File Management
    func hasAudioFile(for audiobook: ListenerAudiobook) -> Bool {
        // Streamable: any chapter has a Supabase audioUrl
        if audiobook.chapters.contains(where: { !($0.audioUrl ?? "").isEmpty }) {
            return true
        }

        // Streamable legacy/single-file URL
        if let audioFilePath = audiobook.audioFileURL,
           !audioFilePath.isEmpty,
           let remoteURL = URL(string: audioFilePath),
           let scheme = remoteURL.scheme?.lowercased(),
           scheme == "http" || scheme == "https" {
            return true
        }

        // Legacy: single local file
        let docsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        if let audioFilePath = audiobook.audioFileURL, !audioFilePath.isEmpty {
            return FileManager.default.fileExists(atPath: docsPath.appendingPathComponent(audioFilePath).path)
        }
        let uuidURL = docsPath.appendingPathComponent("\(audiobook.id.uuidString).m4a")
        return FileManager.default.fileExists(atPath: uuidURL.path)
    }

    // MARK: - Helpers
    private func buildNavigableAudiobookQueue(currentAudiobook: ListenerAudiobook) -> [ListenerAudiobook] {
        var candidates: [ListenerAudiobook] = []
        candidates.append(contentsOf: ListenerDataModel.shared.getAllAudiobooks())
        candidates.append(contentsOf: supabaseCatalogAudiobooks())

        let currentUser = UserDataModelSupabase.shared.cachedCurrentUser ?? UserDataModel.shared.getCurrentUser()
        candidates.append(contentsOf: authoredPublishedAudiobooks(for: currentUser))
        candidates.append(currentAudiobook)

        if let currentUser, currentUser.isGuest {
            let accessedBookIds = GuestAccessManager.shared.getAccessedBookIds()
            candidates = candidates.filter { candidate in
                // Keep currently playing book even if it is not in the access cache yet.
                if candidate.bookId == currentAudiobook.bookId { return true }
                return accessedBookIds.contains(candidate.id) || accessedBookIds.contains(candidate.bookId)
            }
        }

        var seenBookIds = Set<UUID>()
        var deduped: [ListenerAudiobook] = []
        for var candidate in candidates {
            candidate = candidate.normalizedForBookId()
            guard !seenBookIds.contains(candidate.bookId) else { continue }
            seenBookIds.insert(candidate.bookId)
            deduped.append(candidate)
        }

        let playable = deduped.filter { hasAudioFile(for: $0) || $0.bookId == currentAudiobook.bookId }
        return playable.isEmpty ? [currentAudiobook.normalizedForBookId()] : playable
    }

    private func supabaseCatalogAudiobooks() -> [ListenerAudiobook] {
        return ListenerDataModelSupabase.shared
            .getVisiblePublishedBooksFromCache()
            .map { convertSupabaseBookToListenerAudiobook($0) }
    }

    private func convertSupabaseBookToListenerAudiobook(_ book: SupabasePublishedBook) -> ListenerAudiobook {
        let sortedChapters = book.chapters.sorted { lhs, rhs in
            if lhs.order == rhs.order {
                return lhs.startTime < rhs.startTime
            }
            return lhs.order < rhs.order
        }

        var normalizedChapters: [ListenerChapter] = []
        normalizedChapters.reserveCapacity(sortedChapters.count)
        var runningStartTime: TimeInterval = 0
        for (index, chapter) in sortedChapters.enumerated() {
            var normalized = chapter
            normalized.order = index
            normalized.duration = max(0, chapter.duration)
            normalized.startTime = runningStartTime
            runningStartTime += normalized.duration
            normalizedChapters.append(normalized)
        }

        let chapterDuration = normalizedChapters.reduce(0) { $0 + max(0, $1.duration) }
        let resolvedDuration = chapterDuration > 0 ? chapterDuration : max(0, book.totalDuration)

        var audiobook = ListenerAudiobook(
            id: book.bookId,
            bookId: book.bookId,
            title: book.title,
            authorName: book.authorName,
            authorId: book.authorId,
            genre: listenerGenre(fromRawValue: book.genre),
            duration: resolvedDuration,
            description: book.bookDescription
        )

        audiobook.coverImageURL = book.coverImageURL
        audiobook.audioFileURL = book.audioFileURL
        audiobook.rating = book.averageRating
        audiobook.reviewCount = book.totalRatings
        audiobook.releaseDate = book.publishedDate
        audiobook.isFeatured = book.totalPlays > 1000
        audiobook.isNewRelease = Date().timeIntervalSince(book.publishedDate) < 30 * 24 * 3600
        audiobook.chapters = normalizedChapters

        // Legacy one-file books: create a synthetic stream chapter when chapter rows are absent.
        if audiobook.chapters.isEmpty, let audioURL = book.audioFileURL, !audioURL.isEmpty {
            let fallbackDuration = resolvedDuration > 0 ? resolvedDuration : 1800
            let remoteAudioURL = URL(string: audioURL)
            let remoteScheme = remoteAudioURL?.scheme?.lowercased()
            let streamURL = (remoteScheme == "http" || remoteScheme == "https") ? audioURL : nil

            audiobook.chapters = [
                ListenerChapter(
                    title: "Full Audiobook",
                    duration: fallbackDuration,
                    order: 0,
                    startTime: 0,
                    audioUrl: streamURL
                )
            ]
        }

        return audiobook
    }

    private func authoredPublishedAudiobooks(for user: User?) -> [ListenerAudiobook] {
        guard let user,
              let author = AuthorDataModel.shared.getAuthor(for: user.id) else {
            return []
        }

        return author.books
            .filter { $0.status == .published }
            .map { convertAuthorBookToListenerAudiobook($0, author: author) }
    }

    private func convertAuthorBookToListenerAudiobook(_ book: Book, author: Author) -> ListenerAudiobook {
        let chapters = buildListenerChapters(from: book.chapters)
        let chapterDuration = chapters.reduce(0) { $0 + max(0, $1.duration) }
        let resolvedDuration = chapterDuration > 0
            ? chapterDuration
            : max(book.audiobook?.totalDuration ?? 0, book.chapters.reduce(0) { $0 + max(0, $1.duration) })

        var audiobook = ListenerAudiobook(
            id: book.id,
            bookId: book.id,
            title: book.title,
            authorName: author.listenerDisplayName,
            authorId: author.id,
            genre: listenerGenre(from: book.genre),
            duration: resolvedDuration,
            description: book.description
        )

        audiobook.coverImageURL = book.coverImageURL ?? book.coverImagePath
        audiobook.audioFileURL = book.audiobookPath ?? book.audiobook?.audioFileURL
        audiobook.rating = book.averageRating
        audiobook.chapters = chapters

        // Legacy one-file books: create a synthetic chapter if chapter list is empty.
        if audiobook.chapters.isEmpty, let path = audiobook.audioFileURL, !path.isEmpty {
            let fallbackDuration = audiobook.duration > 0 ? audiobook.duration : 1800
            audiobook.chapters = [
                ListenerChapter(
                    title: "Full Audiobook",
                    duration: fallbackDuration,
                    order: 0,
                    startTime: 0,
                    audioUrl: nil
                )
            ]
        }

        return audiobook
    }

    private func buildListenerChapters(from chapters: [AuthorChapter]) -> [ListenerChapter] {
        var startTime: TimeInterval = 0
        return chapters.enumerated().map { index, chapter in
            let duration = max(0, chapter.duration)
            let listenerChapter = ListenerChapter(
                title: chapter.title,
                duration: duration,
                order: index,
                startTime: startTime,
                audioUrl: chapter.audioFileURL
            )
            startTime += duration
            return listenerChapter
        }
    }

    private func listenerGenre(from genre: AuthorGenre) -> ListenerGenre {
        switch genre {
        case .fiction: return .fiction
        case .nonFiction: return .nonFiction
        case .mystery: return .mystery
        case .romance: return .romance
        case .sciFi: return .sciFi
        case .fantasy: return .fantasy
        case .thriller: return .thriller
        case .biography: return .biography
        case .selfHelp: return .selfHelp
        case .philosophy: return .philosophy
        case .crime: return .crime
        case .memoir: return .memoir
        case .adventure: return .adventure
        }
    }

    private func listenerGenre(fromRawValue raw: String) -> ListenerGenre {
        if let direct = ListenerGenre(rawValue: raw) {
            return direct
        }

        switch raw.lowercased() {
        case "fiction":
            return .fiction
        case "non-fiction", "nonfiction":
            return .nonFiction
        case "mystery":
            return .mystery
        case "romance":
            return .romance
        case "sci-fi", "scifi", "science fiction":
            return .sciFi
        case "biography":
            return .biography
        case "self-help", "self help":
            return .selfHelp
        case "thriller":
            return .thriller
        case "fantasy":
            return .fantasy
        case "philosophy":
            return .philosophy
        case "crime":
            return .crime
        case "memoir":
            return .memoir
        case "adventure":
            return .adventure
        default:
            return .fiction
        }
    }

    private func chapterIndex(forAbsoluteTime time: TimeInterval, in book: ListenerAudiobook) -> Int {
        guard !book.chapters.isEmpty else { return 0 }
        var result = 0
        for (i, ch) in book.chapters.enumerated() {
            if time >= ch.startTime { result = i } else { break }
        }
        return result
    }

    private func localChapterURL(bookId: UUID, chapterOrder: Int) -> URL? {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let url = docs.appendingPathComponent("Audio/\(bookId.uuidString)/ch-\(chapterOrder).m4a")
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    private func startPlaybackIfPossible() {
        guard let player = avPlayer else { return }
        guard let item = player.currentItem else {
            shouldAutoPlayWhenReady = true
            return
        }

        switch item.status {
        case .readyToPlay:
            shouldAutoPlayWhenReady = false
            player.playImmediately(atRate: playbackSpeed)
        case .unknown:
            shouldAutoPlayWhenReady = true
            player.play()
            player.rate = playbackSpeed
        case .failed:
            shouldAutoPlayWhenReady = false
        @unknown default:
            shouldAutoPlayWhenReady = true
            player.play()
            player.rate = playbackSpeed
        }
    }

    private func detachPlayerItemObserver() {
        guard let item = observedPlayerItem else { return }
        item.removeObserver(self, forKeyPath: "status")
        observedPlayerItem = nil
    }

    private func shouldPauseForOldDeviceUnavailable(userInfo: [AnyHashable: Any]) -> Bool {
        guard let previousRoute = userInfo[AVAudioSessionRouteChangePreviousRouteKey] as? AVAudioSessionRouteDescription else {
            return false
        }

        return previousRoute.outputs.contains {
            $0.portType == .headphones ||
            $0.portType == .bluetoothA2DP ||
            $0.portType == .bluetoothHFP ||
            $0.portType == .bluetoothLE
        }
    }
    
    // MARK: - Notifications
    private func postPlaybackStateNotification() {
        guard let audiobook = currentAudiobook,
              let experienceMode = currentExperienceMode else { return }

        DispatchQueue.main.async {
            NotificationCenter.default.post(
                name: .audioPlaybackStateChanged,
                object: nil,
                userInfo: [
                    "isPlaying": self.isPlaying,
                    "audiobook": audiobook,
                    "currentTime": self.getCurrentTime(),
                    "experienceMode": experienceMode
                ]
            )
        }
    }

    private func postProgressNotification() {
        let absTime = getCurrentTime()
        let totalDur = getDuration()
        let progress = (totalDur > 0 && totalDur.isFinite) ? Float(absTime / totalDur) : 0

        DispatchQueue.main.async {
            NotificationCenter.default.post(
                name: .audioProgressUpdated,
                object: nil,
                userInfo: [
                    "currentTime": absTime,
                    "duration": totalDur,
                    "progress": progress,
                    "chapterIndex": self.currentChapterIndex
                ]
            )
        }
    }

    private func postChapterChangeNotification() {
        guard let audiobook = currentAudiobook,
              !audiobook.chapters.isEmpty,
              currentChapterIndex < audiobook.chapters.count else { return }

        let chapter = audiobook.chapters[currentChapterIndex]

        DispatchQueue.main.async {
            NotificationCenter.default.post(
                name: .audioChapterChanged,
                object: nil,
                userInfo: [
                    "chapterIndex": self.currentChapterIndex,
                    "chapter": chapter,
                    "audiobook": audiobook
                ]
            )
        }
    }
    
    // MARK: - Helper Methods
    private func formatTime(_ time: TimeInterval) -> String {
        let hours = Int(time) / 3600
        let minutes = (Int(time) % 3600) / 60
        let seconds = Int(time) % 60
        
        if hours > 0 {
            return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%02d:%02d", minutes, seconds)
        }
    }
    
    // MARK: - KVO Observer
    override func observeValue(forKeyPath keyPath: String?, of object: Any?, change: [NSKeyValueChangeKey : Any]?, context: UnsafeMutableRawPointer?) {
        if keyPath == "status" {
            if let playerItem = object as? AVPlayerItem {
                switch playerItem.status {
                case .unknown:
                    break
                case .readyToPlay:
                    if isPlaying || shouldAutoPlayWhenReady {
                        startPlaybackIfPossible()
                    }
                case .failed:
                    break
                @unknown default:
                    break
                }
            }
        }
    }
    
    // MARK: - Analytics Tracking
    
    /// Track play event to database for real-time analytics
    private func trackPlayEvent(completionPercentage: Double) {
        guard let audiobook = currentAudiobook,
              let currentUser = UserDataModel.shared.getCurrentUser() else {
            return
        }
        
        // Get chapter info
        let chapterId: UUID? = currentChapterIndex < audiobook.chapters.count ? 
            UUID() : nil //章节没有 ID，这里可以用章节索引或其他标识
        
        // Calculate duration from current time
        let currentTime = getCurrentTime()
        let durationSeconds = Int(currentTime)
        
        // Get listener demographics from onboarding (age only; country tracking disabled)
        let uid = currentUser.id.uuidString
        let age = UserDefaults.standard.integer(forKey: "listener_onboarding_age_\(uid)")
        let ageValue = age > 0 ? age : nil
        
        // Record async without blocking playback
        Task {
            do {
                try await AuthorDataModelSupabase.shared.recordPlayEvent(
                    userId: currentUser.id,
                    bookId: audiobook.bookId,
                    chapterId: chapterId,
                    authorId: audiobook.authorId,
                    durationSeconds: durationSeconds,
                    completionPercentage: completionPercentage,
                    country: nil,
                    age: ageValue
                )
            } catch {
            }
        }
    }

    private func markListeningSessionStartIfNeeded() {
        guard analyticsSessionStartPosition == nil else { return }
        analyticsSessionStartPosition = getCurrentTime()
    }

    private func flushListeningSessionAnalyticsIfNeeded() {
        guard let audiobook = currentAudiobook,
              let startPosition = analyticsSessionStartPosition else {
            return
        }

        analyticsSessionStartPosition = nil
        let listenedSeconds = max(0, getCurrentTime() - startPosition)
        guard listenedSeconds >= 5 else { return }

        Task {
            await AnalyticsService.shared.trackListeningSession(
                publishedBookId: audiobook.bookId,
                authorId: audiobook.authorId,
                durationSeconds: listenedSeconds
            )
        }
    }
}

// MARK: - NowPlaying Extension
extension NowPlaying {
    init(audiobookId: UUID, currentPosition: TimeInterval, currentChapter: Int, experienceMode: ListenerExperienceMode, playbackSpeed: Double, isPlaying: Bool, lastUpdated: Date) {
        self.audiobookId = audiobookId
        self.currentPosition = currentPosition
        self.currentChapter = currentChapter
        self.experienceMode = experienceMode
        self.playbackSpeed = playbackSpeed
        self.isPlaying = isPlaying
        self.lastUpdated = lastUpdated
    }
}
