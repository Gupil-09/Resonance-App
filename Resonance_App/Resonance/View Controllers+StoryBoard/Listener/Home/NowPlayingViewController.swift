//
//  NowPlayingViewController.swift
//  Resonance_player
//
//  Created by Ramanjot Singh on 19/11/25.
//

import UIKit
import AVFoundation

protocol ChaptersSelectionDelegate: AnyObject {
    func didSelectChapter(_ chapter: ListenerChapter)
}

class NowPlayingViewController: UIViewController, ChaptersSelectionDelegate {
    
    // MARK: - Outlets
    @IBOutlet weak var coverImageView: UIImageView!
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var authorLabel: UILabel!
    @IBOutlet weak var modeLabel: UILabel!
    
    @IBOutlet weak var currentTimeLabel: UILabel!
    @IBOutlet weak var totalTimeLabel: UILabel!
    @IBOutlet weak var progressSlider: UISlider!
    
    @IBOutlet weak var playPauseButton: UIButton!
    @IBOutlet weak var speedButton: UIButton!
    @IBOutlet weak var bookmarkButton: UIButton!
    @IBOutlet weak var chaptersButton: UIButton!
    
    @IBOutlet weak var rewind15Button: UIButton!
    @IBOutlet weak var forward15Button: UIButton!
    @IBOutlet weak var backButton: UIButton!
    
    // Programmatically created navigation buttons
    private var previousChapterButton: UIButton!
    private var nextChapterButton: UIButton!
    
    // MARK: - Properties
    var audiobook: ListenerAudiobook!
    var experienceMode: ListenerExperienceMode = .pureNarration
    var initialChapterIndex: Int?
    var initialStartTime: TimeInterval?
    var navigationQueue: [ListenerAudiobook] = []
    var restrictNavigationToQueue: Bool = false
    var forceReloadPlayback: Bool = false
    
    let model = ListenerDataModel.shared
    
    // Audio observers
    private var audioObservers: [NSObjectProtocol] = []
    
    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupNowPlaying()
        setupAudioObservers()
        loadAudioFromManager()

        // Note: Guest book access is already recorded in BookDetailViewController
        // when "Start Listening" is tapped, so we don't need to record it again here
        
        // Track play analytics
        Task {
            await AnalyticsService.shared.trackBookPlay(
                publishedBookId: audiobook.bookId,
                authorId: audiobook.authorId
            )
        }
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        // Don't stop audio - AudioPlayerManager keeps it running
        // Mini player will appear automatically in ListenerTabBarController
    }
    
    // MARK: - Setup
    private func setupUI() {
        updateDisplayedAudiobook(audiobook, mode: experienceMode)
        currentTimeLabel?.text = "00:00:00"
        
        // Set initial button text
        updateSpeedButton()
        
        // Setup chapter navigation buttons
        setupChapterNavigationButtons()
        setupBookSwipeGestures()
        updateAdjacentNavigationButtons()
    }

    private func updateDisplayedAudiobook(_ audiobook: ListenerAudiobook, mode: ListenerExperienceMode?) {
        titleLabel?.text = audiobook.title
        authorLabel?.text = audiobook.authorName
        
        // Make author name bold, green, and clickable
        if let authorLabel = authorLabel {
            authorLabel.textColor = UIColor(red: 0.0, green: 0.8, blue: 0.6, alpha: 1.0)
            authorLabel.font = UIFont.boldSystemFont(ofSize: authorLabel.font.pointSize)
            authorLabel.isUserInteractionEnabled = true
            
            
            // Remove existing tap gestures to avoid duplicates
            authorLabel.gestureRecognizers?.forEach { authorLabel.removeGestureRecognizer($0) }
            
            let tapGesture = UITapGestureRecognizer(target: self, action: #selector(authorLabelTapped))
            authorLabel.addGestureRecognizer(tapGesture)
        }
        
        modeLabel?.text = (mode ?? experienceMode).rawValue
        totalTimeLabel?.text = formatTime(audiobook.duration)
        progressSlider?.maximumValue = Float(audiobook.duration)
        applyCoverImage(for: audiobook)
    }

    private func applyCoverImage(for audiobook: ListenerAudiobook) {
        coverImageView?.clipsToBounds = true
        coverImageView?.backgroundColor = .clear
        coverImageView?.setListenerCoverImage(
            fromCandidates: audiobook.coverImageCandidates,
            placeholder: nil,
            contentMode: .scaleAspectFit
        )

        if coverImageView?.image != nil {
            return
        }
        
        // Fallback when no cover is found
        setPlaceholderCoverImage()
    }
    
    private func setupChapterNavigationButtons() {
        // Create Previous Book Button (Left Arrow)
        previousChapterButton = UIButton(type: .system)
        previousChapterButton.setImage(UIImage(systemName: "chevron.left"), for: .normal)
        previousChapterButton.tintColor = .white
        previousChapterButton.backgroundColor = UIColor(white: 1.0, alpha: 0.2)
        previousChapterButton.layer.cornerRadius = 20
        previousChapterButton.translatesAutoresizingMaskIntoConstraints = false
        previousChapterButton.addTarget(self, action: #selector(previousChapterTapped), for: .touchUpInside)
        view.addSubview(previousChapterButton)
        
        // Create Next Book Button (Right Arrow)
        nextChapterButton = UIButton(type: .system)
        nextChapterButton.setImage(UIImage(systemName: "chevron.right"), for: .normal)
        nextChapterButton.tintColor = .white
        nextChapterButton.backgroundColor = UIColor(white: 1.0, alpha: 0.2)
        nextChapterButton.layer.cornerRadius = 20
        nextChapterButton.translatesAutoresizingMaskIntoConstraints = false
        nextChapterButton.addTarget(self, action: #selector(nextChapterTapped), for: .touchUpInside)
        view.addSubview(nextChapterButton)
        
        // Position buttons on left and right of cover image
        NSLayoutConstraint.activate([
            // Previous button (left side)
            previousChapterButton.centerYAnchor.constraint(equalTo: coverImageView.centerYAnchor),
            previousChapterButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            previousChapterButton.widthAnchor.constraint(equalToConstant: 40),
            previousChapterButton.heightAnchor.constraint(equalToConstant: 40),
            
            // Next button (right side)
            nextChapterButton.centerYAnchor.constraint(equalTo: coverImageView.centerYAnchor),
            nextChapterButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            nextChapterButton.widthAnchor.constraint(equalToConstant: 40),
            nextChapterButton.heightAnchor.constraint(equalToConstant: 40)
        ])
    }

    private func setupBookSwipeGestures() {
        let swipeLeft = UISwipeGestureRecognizer(target: self, action: #selector(handleSwipeLeft))
        swipeLeft.direction = .left
        view.addGestureRecognizer(swipeLeft)

        let swipeRight = UISwipeGestureRecognizer(target: self, action: #selector(handleSwipeRight))
        swipeRight.direction = .right
        view.addGestureRecognizer(swipeRight)
    }
    
    private func setPlaceholderCoverImage() {
        coverImageView?.image = nil
        coverImageView?.tintColor = nil
        coverImageView?.contentMode = .scaleAspectFit
        coverImageView?.backgroundColor = .clear
    }
    
    private func setupAudio() {
        // Load audiobook into AudioPlayerManager
        let startPosition: TimeInterval
        let startChapter: Int
        
        if let forcedChapter = initialChapterIndex,
           forcedChapter >= 0,
           forcedChapter < audiobook.chapters.count {
            startChapter = forcedChapter
            if let forcedTime = initialStartTime, forcedTime.isFinite {
                startPosition = max(0, forcedTime)
            } else {
                startPosition = max(0, audiobook.chapters[forcedChapter].startTime)
            }
        } else if let libraryItem = model.getLibraryItem(audiobookId: audiobook.id) {
            startPosition = libraryItem.currentPosition
            startChapter = libraryItem.currentChapter
        } else {
            startPosition = 0
            startChapter = 0
        }
        
        AudioPlayerManager.shared.loadAudiobook(
            audiobook,
            experienceMode: experienceMode,
            startPosition: startPosition,
            currentChapter: startChapter
        )
        
        // Start playing
        AudioPlayerManager.shared.play()
    }
    
    private func setupNowPlaying() {
        let nowPlaying = NowPlaying(audiobookId: audiobook.id)
        model.setNowPlaying(nowPlaying)
    }
    
    private func setupAudioObservers() {
        // Observe playback state changes
        let stateObserver = NotificationCenter.default.addObserver(
            forName: .audioPlaybackStateChanged,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            self?.handlePlaybackStateChange(notification)
        }
        audioObservers.append(stateObserver)
        
        // Observe progress updates
        let progressObserver = NotificationCenter.default.addObserver(
            forName: .audioProgressUpdated,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            self?.handleProgressUpdate(notification)
        }
        audioObservers.append(progressObserver)
        
        // Observe chapter changes
        let chapterObserver = NotificationCenter.default.addObserver(
            forName: .audioChapterChanged,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            self?.handleChapterChange(notification)
        }
        audioObservers.append(chapterObserver)
    }
    
    private func loadAudioFromManager() {
        // If AudioPlayerManager already has this audiobook loaded, sync UI
        if !forceReloadPlayback,
           let currentAudiobook = AudioPlayerManager.shared.getCurrentAudiobook(),
           currentAudiobook.id == audiobook.id,
           isSamePlaybackSource(currentAudiobook, audiobook) {
            if let forcedChapter = initialChapterIndex,
               forcedChapter >= 0,
               forcedChapter < audiobook.chapters.count {
                AudioPlayerManager.shared.jumpToChapter(forcedChapter)
                if let forcedTime = initialStartTime, forcedTime.isFinite {
                    AudioPlayerManager.shared.seek(to: max(0, forcedTime))
                }
                initialChapterIndex = nil
                initialStartTime = nil
            }

            // Sync UI with current state
            let currentTime = AudioPlayerManager.shared.getCurrentTime()
            let duration = AudioPlayerManager.shared.getDuration()
            let isPlaying = AudioPlayerManager.shared.isCurrentlyPlaying()
            
            updateProgressUI(currentTime: currentTime, duration: duration)
            updatePlayPauseButton(isPlaying: isPlaying)
            updateChapterUI()
        } else {
            // Load new audiobook
            setupAudio()
        }
        forceReloadPlayback = false
    }
    
    private func handlePlaybackStateChange(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let isPlaying = userInfo["isPlaying"] as? Bool else {
            return
        }
        
        let modeFromNotification = userInfo["experienceMode"] as? ListenerExperienceMode
        let audiobookFromNotification = userInfo["audiobook"] as? ListenerAudiobook
        
        if let updatedAudiobook = audiobookFromNotification {
            let didChangeBook = updatedAudiobook.id != audiobook.id
            audiobook = updatedAudiobook
            if let modeFromNotification = modeFromNotification {
                experienceMode = modeFromNotification
            }
            
            if didChangeBook {
                updateDisplayedAudiobook(updatedAudiobook, mode: modeFromNotification)
                let currentTime = userInfo["currentTime"] as? TimeInterval ?? 0
                updateProgressUI(currentTime: currentTime, duration: updatedAudiobook.duration)
                updateChapterUI()
                updateAdjacentNavigationButtons()
            }
        } else if let modeFromNotification = modeFromNotification {
            // Mode can change without audiobook change
            experienceMode = modeFromNotification
            modeLabel?.text = modeFromNotification.rawValue
        }
        
        updatePlayPauseButton(isPlaying: isPlaying)
    }
    
    private func handleProgressUpdate(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let currentTime = userInfo["currentTime"] as? TimeInterval,
              let duration = userInfo["duration"] as? TimeInterval else {
            return
        }
        
        updateProgressUI(currentTime: currentTime, duration: duration)
    }
    
    private func handleChapterChange(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              userInfo["chapterIndex"] as? Int != nil else {
            return
        }
        
        updateChapterUI()
    }
    
    private func localURLForAudiobook(_ audiobook: ListenerAudiobook) -> URL? {
        // Try Documents directory first
        let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let audioURL = documentsPath.appendingPathComponent("\(audiobook.id.uuidString).m4a")
        
        if FileManager.default.fileExists(atPath: audioURL.path) {
            return audioURL
        }

        return nil
    }
    
    // MARK: - Actions
    @IBAction func playPauseTapped(_ sender: UIButton) {
        AudioPlayerManager.shared.togglePlayPause()
    }
    
    @IBAction func sliderChanged(_ sender: UISlider) {
        let seekTime = TimeInterval(sender.value)
        AudioPlayerManager.shared.seek(to: seekTime)
    }
    
    @IBAction func rewind15Tapped(_ sender: UIButton) {
        AudioPlayerManager.shared.skipBackward(15)
    }
    
    @IBAction func forward15Tapped(_ sender: UIButton) {
        AudioPlayerManager.shared.skipForward(15)
    }
    
    @objc private func previousChapterTapped() {
        playPreviousAudiobook()
    }

    @objc private func nextChapterTapped() {
        playNextAudiobook()
    }

    @objc private func handleSwipeLeft() {
        playNextAudiobook()
    }

    @objc private func handleSwipeRight() {
        playPreviousAudiobook()
    }
    
    private func playNextAudiobook() {
        if restrictNavigationToQueue {
            guard let nextBook = playAdjacentFromNavigationQueue(.next) else { return }
            audiobook = nextBook
            experienceMode = AudioPlayerManager.shared.getCurrentExperienceMode() ?? experienceMode
            updateDisplayedAudiobook(nextBook, mode: experienceMode)
            updateProgressUI(currentTime: 0, duration: nextBook.duration)
            updateAdjacentNavigationButtons()
            return
        }

        guard let nextBook = AudioPlayerManager.shared.playAdjacentAudiobook(
            .next,
            preferredExperienceMode: experienceMode
        ) else { return }

        audiobook = nextBook
        experienceMode = AudioPlayerManager.shared.getCurrentExperienceMode() ?? experienceMode
        updateDisplayedAudiobook(nextBook, mode: experienceMode)
        updateProgressUI(currentTime: 0, duration: nextBook.duration)
        updateAdjacentNavigationButtons()
    }
    
    private func playPreviousAudiobook() {
        if restrictNavigationToQueue {
            guard let previousBook = playAdjacentFromNavigationQueue(.previous) else { return }
            audiobook = previousBook
            experienceMode = AudioPlayerManager.shared.getCurrentExperienceMode() ?? experienceMode
            updateDisplayedAudiobook(previousBook, mode: experienceMode)
            updateProgressUI(currentTime: 0, duration: previousBook.duration)
            updateAdjacentNavigationButtons()
            return
        }

        guard let previousBook = AudioPlayerManager.shared.playAdjacentAudiobook(
            .previous,
            preferredExperienceMode: experienceMode
        ) else { return }

        audiobook = previousBook
        experienceMode = AudioPlayerManager.shared.getCurrentExperienceMode() ?? experienceMode
        updateDisplayedAudiobook(previousBook, mode: experienceMode)
        updateProgressUI(currentTime: 0, duration: previousBook.duration)
        updateAdjacentNavigationButtons()
    }

    @IBAction func speedTapped(_ sender: UIButton) {
        showSpeedPicker()
    }
    
    private func showSpeedPicker() {
        let alert = UIAlertController(title: "Playback Speed", message: nil, preferredStyle: .actionSheet)
        alert.overrideUserInterfaceStyle = .dark
        
        let speeds: [Float] = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0]
        let currentSpeed = AudioPlayerManager.shared.getCurrentPlaybackSpeed()
        
        for speed in speeds {
            let speedText = String(format: "%.2gx", speed)
            let title = (currentSpeed == speed) ? " \(speedText)" : speedText
            
            alert.addAction(UIAlertAction(title: title, style: .default) { [weak self] _ in
                self?.setPlaybackSpeed(speed)
            })
        }
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        if let popover = alert.popoverPresentationController {
            popover.sourceView = speedButton
            popover.sourceRect = speedButton?.bounds ?? .zero
        }
        
        present(alert, animated: true)
    }
    
    private func setPlaybackSpeed(_ speed: Float) {
        AudioPlayerManager.shared.setPlaybackSpeed(speed)
        updateSpeedButton()
    }
    
    @IBAction func bookmarkTapped(_ sender: UIButton) {
        addBookmarkAtCurrentTime()
    }
    

    
    @IBAction func chaptersTapped(_ sender: UIButton) {
        // Show chapter list with durations
        if audiobook.chapters.isEmpty {
            showAlert(title: "No Chapters", message: "This audiobook has no chapters yet.")
            return
        }
        
        
        // Show chapters menu (chapters automatically come from audiobook loaded from backend)
        showChaptersMenu()
    }
    
    private func showChaptersMenu() {
        
        // Show chapters in action sheet (chapters come from audiobook loaded from backend)
        let alert = UIAlertController(title: "Chapters", message: "Select a chapter to jump to", preferredStyle: .actionSheet)
        alert.overrideUserInterfaceStyle = .dark
        
        for (index, chapter) in audiobook.chapters.enumerated() {
            let chapterNumber = index + 1
            let duration = formatTime(chapter.duration)
            let title = "\(chapterNumber). \(chapter.title) (\(duration))"
            
            
            alert.addAction(UIAlertAction(title: title, style: .default) { [weak self] _ in
                self?.jumpToChapter(chapter)
            })
        }
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        if let popover = alert.popoverPresentationController {
            popover.sourceView = chaptersButton
            popover.sourceRect = chaptersButton?.bounds ?? .zero
        }
        
        present(alert, animated: true)
    }
    
    private func jumpToChapter(_ chapter: ListenerChapter) {
        if let chapterIndex = audiobook.chapters.firstIndex(where: { $0.id == chapter.id }) {
            AudioPlayerManager.shared.jumpToChapter(chapterIndex)
        }
    }
    
    @IBAction func backButtonTapped(_ sender: UIButton) {
        dismiss(animated: true) {
            // Mini player will show automatically via ListenerTabBarController observers
        }
    }
    
    private func updateSpeedButton() {
        let currentSpeed = AudioPlayerManager.shared.getCurrentPlaybackSpeed()
        speedButton?.setTitle(String(format: "%.2gx", currentSpeed), for: .normal)
    }
    
    private func addBookmarkAtCurrentTime() {
        let currentTime = AudioPlayerManager.shared.getCurrentTime()
        let chapterIndex = getCurrentChapterIndexForTime(currentTime)
        
        let alert = UIAlertController(title: "Add Bookmark", message: "At \(formatTime(currentTime))", preferredStyle: .alert)
        alert.overrideUserInterfaceStyle = .dark
        
        alert.addTextField { textField in
            textField.placeholder = "Note (optional)"
        }
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Save", style: .default) { [weak self] _ in
            guard let self = self else { return }
            
            let note = alert.textFields?.first?.text
            let bookmark = Bookmark(
                audiobookId: self.audiobook.id,
                chapterIndex: chapterIndex,
                timestamp: currentTime,
                note: note,
                audiobookTitle: self.audiobook.title
            )
            
            self.model.addBookmark(bookmark)
        })
        
        present(alert, animated: true)
    }
    
    // MARK: - UI Updates
    private func updateProgressUI(currentTime: TimeInterval, duration: TimeInterval) {
        progressSlider?.value = Float(currentTime)
        progressSlider?.maximumValue = Float(duration)
        
        currentTimeLabel?.text = formatTime(currentTime)
        totalTimeLabel?.text = formatTime(duration)
    }
    
    private func updatePlayPauseButton(isPlaying: Bool) {
        let imageName = isPlaying ? "pause.fill" : "play.fill"
        playPauseButton?.setImage(UIImage(systemName: imageName), for: .normal)
    }
    
    private func updateChapterUI() {
        let chapterIndex = AudioPlayerManager.shared.getCurrentChapterIndex()
        guard !audiobook.chapters.isEmpty,
              chapterIndex < audiobook.chapters.count else {
            return
        }
        // Update chapter UI if needed (e.g., chapter title label)
    }
    
    private func getCurrentChapterIndexForTime(_ currentTime: TimeInterval) -> Int {
        // Find which chapter we're in based on current time
        for (index, chapter) in audiobook.chapters.enumerated() {
            let chapterEnd = chapter.startTime + chapter.duration
            if currentTime >= chapter.startTime && currentTime < chapterEnd {
                return index
            }
        }
        
        return 0
    }

    private func isSamePlaybackSource(_ lhs: ListenerAudiobook, _ rhs: ListenerAudiobook) -> Bool {
        if lhs.chapters.count != rhs.chapters.count {
            return false
        }

        for idx in lhs.chapters.indices {
            let lhsURL = lhs.chapters[idx].audioUrl?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let rhsURL = rhs.chapters[idx].audioUrl?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if lhsURL != rhsURL {
                return false
            }
        }

        let lhsAudioFile = lhs.audioFileURL?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let rhsAudioFile = rhs.audioFileURL?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return lhsAudioFile == rhsAudioFile
    }

    private func normalizedNavigationQueue() -> [ListenerAudiobook] {
        var seen = Set<UUID>()
        var deduped: [ListenerAudiobook] = []

        for candidate in navigationQueue {
            let normalized = candidate.normalizedForBookId()
            guard !seen.contains(normalized.bookId) else { continue }
            seen.insert(normalized.bookId)
            deduped.append(normalized)
        }

        let current = audiobook.normalizedForBookId()
        if !deduped.contains(where: { $0.bookId == current.bookId }) {
            deduped.insert(current, at: 0)
        }

        return deduped
    }

    private func playAdjacentFromNavigationQueue(_ direction: AudiobookNavigationDirection) -> ListenerAudiobook? {
        let queue = normalizedNavigationQueue()
        guard queue.count > 1 else { return nil }
        guard let currentIndex = queue.firstIndex(where: { $0.bookId == audiobook.bookId || $0.id == audiobook.id }) else {
            return nil
        }

        let targetIndex: Int
        switch direction {
        case .next:
            targetIndex = (currentIndex + 1) % queue.count
        case .previous:
            targetIndex = (currentIndex == 0) ? queue.count - 1 : currentIndex - 1
        }

        let target = queue[targetIndex]
        AudioPlayerManager.shared.loadAudiobook(target, experienceMode: experienceMode)
        AudioPlayerManager.shared.play()
        return target
    }

    private func updateAdjacentNavigationButtons() {
        guard let previousChapterButton, let nextChapterButton else { return }

        let canNavigate: Bool
        if restrictNavigationToQueue {
            canNavigate = normalizedNavigationQueue().count > 1
        } else {
            canNavigate = true
        }

        previousChapterButton.isEnabled = canNavigate
        nextChapterButton.isEnabled = canNavigate
        previousChapterButton.alpha = canNavigate ? 1.0 : 0.35
        nextChapterButton.alpha = canNavigate ? 1.0 : 0.35
    }
    
    // MARK: - ChaptersSelectionDelegate
    func didSelectChapter(_ chapter: ListenerChapter) {
        if let chapterIndex = audiobook.chapters.firstIndex(where: { $0.id == chapter.id }) {
            AudioPlayerManager.shared.jumpToChapter(chapterIndex)
        }
        dismiss(animated: true)
    }
    
    // MARK: - Navigation
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        if segue.identifier == "showChapters" {
            let dest: ChaptersViewController
            
            if let nav = segue.destination as? UINavigationController,
               let chaptersVC = nav.topViewController as? ChaptersViewController {
                dest = chaptersVC
            } else if let chaptersVC = segue.destination as? ChaptersViewController {
                dest = chaptersVC
            } else {
                return
            }
            
            dest.audiobook = audiobook
            dest.delegate = self
            // Pass current chapter index to highlight it
            dest.currentChapterIndex = AudioPlayerManager.shared.getCurrentChapterIndex()
        }
    }
    
    // MARK: - Helpers
    private func formatTime(_ t: TimeInterval) -> String {
        let totalSeconds = Int(t)
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let seconds = totalSeconds % 60
        return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
    }
    
    private func showAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
    
    @objc private func authorLabelTapped() {
        
        // Navigate to author profile
        let authorFollowVC = AuthorFollowViewController()
        authorFollowVC.authorId = audiobook.authorId
        
        // Since NowPlayingVC is presented modally, wrap in nav controller
        let navController = UINavigationController(rootViewController: authorFollowVC)
        navController.modalPresentationStyle = .fullScreen
        present(navController, animated: true)
    }
    
    // MARK: - Deinit
    deinit {
        audioObservers.forEach { NotificationCenter.default.removeObserver($0) }
    }
}
