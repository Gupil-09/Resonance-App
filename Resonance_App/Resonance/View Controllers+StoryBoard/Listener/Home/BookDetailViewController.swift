//
//  BookDetailViewController.swift
//  Resonance_player
//
//  Created by Ramanjot Singh on 19/11/25.
//

import UIKit
import SystemConfiguration

class BookDetailViewController: UIViewController {
    private enum ReportSurface {
        case author
        case book

        var title: String {
            switch self {
            case .author:
                return "author"
            case .book:
                return "book"
            }
        }
    }
    
    // MARK: - Outlets (Optional to prevent crashes if not connected)
    @IBOutlet weak var coverImageView: UIImageView?
    @IBOutlet weak var titleLabel: UILabel?
    @IBOutlet weak var authorLabel: UILabel?
    @IBOutlet weak var genreLabel: UILabel?
    @IBOutlet weak var ratingLabel: UILabel?
    @IBOutlet weak var durationLabel: UILabel?
    @IBOutlet weak var descriptionLabel: UILabel?
    
    @IBOutlet weak var pureButton: UIButton?
    @IBOutlet weak var lightMusicButton: UIButton?
    @IBOutlet weak var startListeningButton: UIButton?
    
    @IBOutlet weak var chaptersTableView: UITableView?
    @IBOutlet weak var chaptersTableHeightConstraint: NSLayoutConstraint?
    
    @IBOutlet weak var downloadButton: UIButton?
    @IBOutlet weak var shareButton: UIButton?
    
    // MARK: - Properties
    var audiobook: ListenerAudiobook?
    private var selectedMode: ListenerExperienceMode = .pureNarration
    let model = ListenerDataModel.shared
    private var hasShownRemovalAlert = false
    private var pendingStartChapterIndex: Int?
    
    // Download tracking
    private var downloadObservers: [NSObjectProtocol] = []
    private var isDownloading: Bool = false
    private var downloadProgress: Double = 0.0
    
    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        
        // Set initial selection state
        selectedMode = .pureNarration
        
        setupTableView()
        setupUI()
        loadCoverImage()
        setupNavigationItems()

        // Track book view analytics
        if let audiobook = audiobook {
            Task {
                await AnalyticsService.shared.trackBookView(
                    publishedBookId: audiobook.bookId,
                    authorId: audiobook.authorId
                )
            }
        }

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleCatalogChanged),
            name: .listenerCatalogChanged,
            object: nil
        )

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleCatalogChanged),
            name: .moderationBlocksChanged,
            object: nil
        )

        Task {
            _ = try? await ModerationService.shared.refreshCurrentUserBlocks()
        }
        
        setupDownloadObservers()
        updateDownloadButtonState()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        
        chaptersTableView?.reloadData()
        updateTableHeight()
        exitIfUnavailable()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        for observer in downloadObservers {
            NotificationCenter.default.removeObserver(observer)
        }
    }
    
    // MARK: - Setup
    private func setupNavigationItems() {
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            image: UIImage(systemName: "ellipsis"),
            style: .plain,
            target: self,
            action: #selector(showSafetyActions)
        )
    }

    private func setupUI() {
        guard let audiobook = audiobook else {
            // Provide a sensible fallback so the screen doesn't crash if we
            // somehow load it without an audiobook assigned.
            displayPlaceholderContent()
            return
        }
        
        // Safely populate all UI elements
        titleLabel?.text = audiobook.title
        authorLabel?.text = audiobook.authorName
        
        // Make author label tappable with bold green styling
        if let authorLabel = authorLabel {
            authorLabel.isUserInteractionEnabled = true
            authorLabel.textColor = UIColor(red: 0.0, green: 0.8, blue: 0.6, alpha: 1.0)  // Green clickable color
            authorLabel.font = UIFont.boldSystemFont(ofSize: authorLabel.font.pointSize)
            let tapGesture = UITapGestureRecognizer(target: self, action: #selector(authorLabelTapped))
            authorLabel.addGestureRecognizer(tapGesture)
        }
        
        genreLabel?.text = audiobook.genre.rawValue.capitalized
        
        // Safe rating format with bounds checking
        let ratingValue = max(0, min(5, audiobook.rating))
        let reviewCountValue = max(0, audiobook.reviewCount)
        if reviewCountValue > 0 {
            let starsText = starOptionTitle(for: Int(round(ratingValue)))
            ratingLabel?.text = " \(starsText) (\(reviewCountValue))"
        } else {
            ratingLabel?.text = " New"
        }
        
        // Safe duration format
        durationLabel?.text = formatDuration(audiobook.duration)
        
        // Description with fallback
        if !audiobook.description.isEmpty {
            descriptionLabel?.text = audiobook.description
            descriptionLabel?.numberOfLines = 0
        } else {
            descriptionLabel?.text = "No description available."
        }
        
        // Update button states
        updateModeButtons()
        
        // Enable interactivity
        startListeningButton?.isEnabled = true
        pureButton?.isEnabled = true
        lightMusicButton?.isEnabled = true
    }

    @objc private func handleCatalogChanged() {
        exitIfUnavailable()
    }

    private func exitIfUnavailable() {
        guard !hasShownRemovalAlert, let audiobook = audiobook else { return }

        if ModerationService.shared.isAuthorBlocked(audiobook.authorId) {
            hasShownRemovalAlert = true
            let alert = UIAlertController(
                title: "Author Blocked",
                message: "This author's content is hidden because you blocked them.",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "OK", style: .default) { [weak self] _ in
                if let nav = self?.navigationController {
                    nav.popViewController(animated: true)
                } else {
                    self?.dismiss(animated: true)
                }
            })
            present(alert, animated: true)
            return
        }

        let localMatch = model.getAudiobook(by: audiobook.bookId)
        let sharedMatch = SharedBookModel.shared.getAudiobook(by: audiobook.bookId)
        let remoteMatch = ListenerDataModelSupabase.shared.cachedPublishedBooks.first {
            $0.bookId == audiobook.bookId || $0.id == audiobook.bookId
        }


        if localMatch != nil || sharedMatch != nil || remoteMatch != nil {
            return
        }

        if ListenerDataModelSupabase.shared.cachedPublishedBooks.isEmpty {
            return
        }

        guard viewIfLoaded?.window != nil else {
            return
        }

        hasShownRemovalAlert = true
        let alert = UIAlertController(
            title: "Book Removed",
            message: "This book has been deleted by the author and is no longer available.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "OK", style: .default) { [weak self] _ in
            if let nav = self?.navigationController {
                nav.popViewController(animated: true)
            } else {
                self?.dismiss(animated: true)
            }
        })
        present(alert, animated: true)
    }
    
    private func displayPlaceholderContent() {
        titleLabel?.text = "Audiobook Details"
        authorLabel?.text = "Loading..."
        genreLabel?.text = ""
        ratingLabel?.text = ""
        durationLabel?.text = ""
        descriptionLabel?.text = "Please select an audiobook to view details."
        
        // Disable interactive elements
        startListeningButton?.isEnabled = false
        pureButton?.isEnabled = false
        lightMusicButton?.isEnabled = false
        downloadButton?.isEnabled = false
        shareButton?.isEnabled = false
    }
    
    private func loadCoverImage() {
        guard let audiobook = audiobook else { return }

        // Production behavior: never inject demo/sample chapters.
        updateTableHeight()
        chaptersTableView?.reloadData()
        
        coverImageView?.setListenerCoverImage(fromCandidates: audiobook.coverImageCandidates, contentMode: .scaleAspectFit)
    }
    
    private func setupTableView() {
        guard let tableView = chaptersTableView else { return }
        
        tableView.delegate = self
        tableView.dataSource = self
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 80
        
        // Update table height based on number of chapters
        updateTableHeight()
    }
    
    private func updateTableHeight() {
        guard audiobook != nil,
              let tableView = chaptersTableView,
              let heightConstraint = chaptersTableHeightConstraint else { return }
        
        // Ensure layout is up to date before reading contentSize
        tableView.layoutIfNeeded()
        
        // Use the intrinsic content height so multi-line chapter titles fit
        let contentHeight = tableView.contentSize.height
        let constrainedHeight = max(200, min(contentHeight, 600))
        heightConstraint.constant = constrainedHeight
    }
    
    private func updateModeButtons() {
        let tealColor = UIColor(red: 0x09/255.0, green: 0xA9/255.0, blue: 0xA2/255.0, alpha: 1.0)
        let grayColor = UIColor.systemGray6
        
        let isPureSelected = (selectedMode == .pureNarration)
        pureButton?.isSelected = isPureSelected
        pureButton?.backgroundColor = isPureSelected ? tealColor : grayColor
        pureButton?.setTitleColor(isPureSelected ? .white : .label, for: .normal)
        
        let isLightSelected = (selectedMode == .lightMusic || selectedMode == .pureNarration)
        lightMusicButton?.isSelected = isLightSelected
        lightMusicButton?.backgroundColor = isLightSelected ? tealColor : grayColor
        lightMusicButton?.setTitleColor(isLightSelected ? .white : .label, for: .normal)
    }
    
    private func formatDuration(_ duration: TimeInterval) -> String {
        guard duration > 0 else { return "0m" }
        
        let safeDuration = duration.isFinite ? duration : 0
        let totalSeconds = Int(safeDuration)
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }
    
    // MARK: - Actions
    @IBAction func pureTapped(_ sender: UIButton) {
        guard audiobook != nil else { return }
        selectedMode = .pureNarration
        updateModeButtons()
        
        // Haptic feedback
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
    }
    
    @IBAction func lightMusicTapped(_ sender: UIButton) {
        guard audiobook != nil else { return }
        selectedMode = .lightMusic
        updateModeButtons()
        
        // Haptic feedback
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
    }
    
    @IBAction func startListeningTapped(_ sender: UIButton) {
        startPlayback(fromChapterAt: nil, sender: sender)
    }

    private func startPlayback(fromChapterAt chapterIndex: Int?, sender: UIButton?) {
        guard let audiobook = audiobook else {
            showAlert(message: "Unable to start playback. Please try again.")
            return
        }
        
        // Check if user is guest and validate access limit
        if let currentUser = UserDataModelSupabase.shared.cachedCurrentUser,
           currentUser.isGuest {
            let canAccess = GuestAccessManager.shared.canAccessBook(bookId: audiobook.id)
            if !canAccess {
                showGuestLimitReachedAlert()
                return
            }
            // Record this book access for guest
            GuestAccessManager.shared.recordBookAccess(bookId: audiobook.id)
        }
        
        // Disable button to prevent double-taps
        sender?.isEnabled = false
        
        // Haptic feedback
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()
        
        // Add to library if not already there
        if model.getLibraryItem(audiobookId: audiobook.id) == nil {
            model.addToLibrary(audiobook)
        }

        pendingStartChapterIndex = chapterIndex
        
        // Track play event analytics
        Task {
            await AnalyticsService.shared.trackBookPlay(
                publishedBookId: audiobook.bookId,
                authorId: audiobook.authorId
            )
        }
        
        // Perform segue to Now Playing screen
        performSegue(withIdentifier: "startListening", sender: self)
        
        // Re-enable button after delay
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            sender?.isEnabled = true
        }
    }

    private func playChapter(at index: Int) {
        guard let audiobook = audiobook,
              index >= 0,
              index < audiobook.chapters.count else {
            return
        }

        startPlayback(fromChapterAt: index, sender: nil)
    }
    
    private func showGuestLimitReachedAlert() {
        let accessed = GuestAccessManager.shared.getAccessedBookCount()
        
        let alert = UIAlertController(
            title: "Guest Limit Reached",
            message: "You've already listened to \(accessed)/6 books as a guest. Create a free account to enjoy unlimited audiobooks!",
            preferredStyle: .alert
        )
        alert.overrideUserInterfaceStyle = .dark
        
        alert.addAction(UIAlertAction(title: "Not Now", style: .cancel))
        alert.addAction(UIAlertAction(title: "Sign Up", style: .default) { [weak self] _ in
            self?.navigateToSignUp()
        })
        
        present(alert, animated: true)
    }
    
    private func navigateToSignUp() {
        // Navigate to login/signup screen using the storyboard initial controller.
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        guard let loginVC = storyboard.instantiateInitialViewController() else {
            return
        }

        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = windowScene.windows.first {
            window.rootViewController = loginVC
            UIView.transition(with: window, duration: 0.3, options: .transitionCrossDissolve, animations: nil)
        }
    }
    
    private func showGuestDownloadAlert() {
        let alert = UIAlertController(
            title: "Account Required",
            message: "Downloads are not available for guest users. Sign up for free to download audiobooks for offline listening!",
            preferredStyle: .alert
        )
        alert.overrideUserInterfaceStyle = .dark
        
        alert.addAction(UIAlertAction(title: "Not Now", style: .cancel))
        alert.addAction(UIAlertAction(title: "Sign Up", style: .default) { [weak self] _ in
            self?.navigateToSignUp()
        })
        
        present(alert, animated: true)
    }
    
    @IBAction func downloadTapped(_ sender: UIButton) {
        guard let audiobook = audiobook else {
            showAlert(message: "No audiobook selected.")
            return
        }
        
        // Block guest users from downloading
        if let currentUser = UserDataModelSupabase.shared.cachedCurrentUser,
           currentUser.isGuest {
            showGuestDownloadAlert()
            return
        }
        
        let downloadManager = AudiobookDownloadManager.shared
        
        // Check if already downloaded
        if downloadManager.isDownloaded(bookId: audiobook.bookId) {
            showDownloadedAlert()
            return
        }
        
        // Check if download in progress
        if let download = model.getDownload(for: audiobook.bookId) {
            if download.status == .downloading || download.status == .queued {
                showDownloadInProgressAlert(download: download, bookId: audiobook.bookId)
                return
            } else if download.status == .paused {
                showResumeDownloadAlert(bookId: audiobook.bookId)
                return
            }
        }
        
        // Check WiFi-only preference
        if let userId = UserDataModel.shared.getCurrentUser()?.id,
           let listener = model.getListener(for: userId),
           listener.preferences.wifiOnlyDownloads && !isOnWiFi() {
            showWiFiRequiredAlert()
            return
        }
        
        // Haptic feedback
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()
        
        // Show confirmation dialog
        showDownloadConfirmation(audiobook: audiobook)
    }
    
    @IBAction func shareTapped(_ sender: UIButton) {
        guard let audiobook = audiobook else {
            showAlert(message: "No audiobook to share.")
            return
        }
        
        // Haptic feedback
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
        
        let text = "Check out \(audiobook.title) by \(audiobook.authorName)\n\nGenre: \(audiobook.genre.rawValue)\nRating:  \(String(format: "%.1f", audiobook.rating))"
        let activityVC = UIActivityViewController(activityItems: [text], applicationActivities: nil)
        
        // For iPad support
        if let popoverController = activityVC.popoverPresentationController {
            popoverController.sourceView = sender
            popoverController.sourceRect = sender.bounds
        }
        
        present(activityVC, animated: true)
    }

    @objc private func showSafetyActions() {
        guard let audiobook = audiobook else { return }

        let alert = UIAlertController(title: "Safety Options", message: audiobook.authorName, preferredStyle: .actionSheet)
        alert.addAction(UIAlertAction(title: "Rate Book", style: .default) { [weak self] _ in
            self?.presentRatingOptions()
        })
        alert.addAction(UIAlertAction(title: "Report Author", style: .default) { [weak self] _ in
            self?.presentReportReasons(for: .author)
        })
        alert.addAction(UIAlertAction(title: "Report Book", style: .default) { [weak self] _ in
            self?.presentReportReasons(for: .book)
        })

        if ModerationService.shared.isAuthorBlocked(audiobook.authorId) {
            alert.addAction(UIAlertAction(title: "Author Already Blocked", style: .default))
        } else {
            alert.addAction(UIAlertAction(title: "Block Author", style: .destructive) { [weak self] _ in
                self?.confirmBlockAuthor()
            })
        }

        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        configureActionSheetPopover(alert)
        present(alert, animated: true)
    }

    private func presentRatingOptions() {
        guard let audiobook = audiobook else { return }

        let currentSummary: String
        if audiobook.reviewCount > 0 {
            currentSummary = String(format: "Average rating: %.1f from %d ratings", audiobook.rating, audiobook.reviewCount)
        } else {
            currentSummary = "This book has no ratings yet."
        }

        let alert = UIAlertController(
            title: "Rate Book",
            message: "\(audiobook.title)\n\n\(currentSummary)",
            preferredStyle: .actionSheet
        )

        for stars in stride(from: 5, through: 1, by: -1) {
            let title = starOptionTitle(for: stars)
            alert.addAction(UIAlertAction(title: title, style: .default) { [weak self] _ in
                self?.submitRating(Double(stars))
            })
        }

        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        configureActionSheetPopover(alert)
        present(alert, animated: true)
    }

    private func starOptionTitle(for stars: Int) -> String {
        let clampedStars = max(1, min(5, stars))
        let filledStars = String(repeating: "★", count: clampedStars)
        let emptyStars = String(repeating: "☆", count: 5 - clampedStars)
        return "\(filledStars)\(emptyStars)"
    }

    private func submitRating(_ rating: Double) {
        guard let audiobook = audiobook else { return }

        Task {
            do {
                let refreshedBook = try await ListenerDataModelSupabase.shared.submitRating(
                    forBookId: audiobook.bookId,
                    rating: rating
                )

                await AnalyticsService.shared.trackBookRated(
                    publishedBookId: audiobook.bookId,
                    authorId: audiobook.authorId,
                    rating: rating
                )

                await MainActor.run {
                    self.applyRefreshedRating(refreshedBook, fallbackRating: rating)
                    self.showAlert(message: "Thanks for rating this audiobook.")
                }
            } catch {
                await MainActor.run {
                    self.showAlert(message: "Could not submit rating. \(error.localizedDescription)")
                }
            }
        }
    }

    private func applyRefreshedRating(_ refreshedBook: SupabasePublishedBook?, fallbackRating: Double) {
        guard var audiobook = audiobook else { return }

        if let refreshedBook {
            audiobook.rating = refreshedBook.averageRating
            audiobook.reviewCount = refreshedBook.totalRatings

            let chapterDuration = refreshedBook.chapters.reduce(0.0) { $0 + max(0, $1.duration) }
            let resolvedDuration = max(refreshedBook.totalDuration, chapterDuration)
            if resolvedDuration > 0 {
                audiobook.duration = resolvedDuration
            }
        } else {
            let existingAverage = max(0, min(5, audiobook.rating))
            let existingCount = max(0, audiobook.reviewCount)
            let boundedFallback = max(0, min(5, fallbackRating))

            if existingCount > 0 {
                let weightedAverage = ((existingAverage * Double(existingCount)) + boundedFallback) / Double(existingCount + 1)
                audiobook.rating = weightedAverage
                audiobook.reviewCount = existingCount + 1
            } else {
                audiobook.rating = boundedFallback
                audiobook.reviewCount = 1
            }
        }

        self.audiobook = audiobook

        if var libraryItem = model.getLibraryItemByBookId(bookId: audiobook.bookId) {
            libraryItem.audiobook.rating = audiobook.rating
            libraryItem.audiobook.reviewCount = audiobook.reviewCount
            libraryItem.audiobook.duration = audiobook.duration
            model.updateLibraryItem(libraryItem)
        }

        setupUI()
    }

    private func presentReportReasons(for surface: ReportSurface) {
        let alert = UIAlertController(
            title: "Report \(surface.title.capitalized)",
            message: "Select the reason for your report.",
            preferredStyle: .actionSheet
        )

        for reason in ModerationReportReason.allCases {
            alert.addAction(UIAlertAction(title: reason.displayTitle, style: .default) { [weak self] _ in
                self?.submitReport(reason: reason, surface: surface)
            })
        }

        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        configureActionSheetPopover(alert)
        present(alert, animated: true)
    }

    private func submitReport(reason: ModerationReportReason, surface: ReportSurface) {
        guard let audiobook = audiobook else { return }

        Task {
            do {
                switch surface {
                case .author:
                    try await ModerationService.shared.submitAuthorReport(authorId: audiobook.authorId, reason: reason)
                case .book:
                    try await ModerationService.shared.submitBookReport(bookId: audiobook.bookId, authorId: audiobook.authorId, reason: reason)
                }

                await MainActor.run {
                    self.showAlert(message: "Thanks. Your report has been submitted for review.")
                }
            } catch {
                await MainActor.run {
                    self.handleModerationError(error, actionDescription: "submit this report")
                }
            }
        }
    }

    private func confirmBlockAuthor() {
        guard let audiobook = audiobook else { return }

        let alert = UIAlertController(
            title: "Block Author",
            message: "You will no longer see books from \(audiobook.authorName) in your catalog and recommendations.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Block", style: .destructive) { [weak self] _ in
            self?.blockAuthor()
        })
        present(alert, animated: true)
    }

    private func blockAuthor() {
        guard let audiobook = audiobook else { return }

        Task {
            do {
                try await ModerationService.shared.blockAuthor(authorId: audiobook.authorId)
                await MainActor.run {
                    let alert = UIAlertController(
                        title: "Author Blocked",
                        message: "\(audiobook.authorName) has been blocked and their content will be hidden from your listener experience.",
                        preferredStyle: .alert
                    )
                    alert.addAction(UIAlertAction(title: "OK", style: .default) { [weak self] _ in
                        self?.navigationController?.popViewController(animated: true)
                    })
                    self.present(alert, animated: true)
                }
            } catch {
                await MainActor.run {
                    self.handleModerationError(error, actionDescription: "block this author")
                }
            }
        }
    }

    private func handleModerationError(_ error: Error, actionDescription: String) {
        if let moderationError = error as? ModerationServiceError {
            showAlert(message: moderationError.localizedDescription)
            return
        }

        showAlert(message: "Could not \(actionDescription). \(error.localizedDescription)")
    }

    private func configureActionSheetPopover(_ alert: UIAlertController) {
        if let popover = alert.popoverPresentationController {
            if let barButtonItem = navigationItem.rightBarButtonItem {
                popover.barButtonItem = barButtonItem
            } else {
                popover.sourceView = view
                popover.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.maxY - 1, width: 1, height: 1)
            }
        }
    }
    
    private func showAlert(message: String) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
    
    // MARK: - Download Management
    
    private func setupDownloadObservers() {
        // Observe download progress
        let progressObserver = NotificationCenter.default.addObserver(
            forName: .downloadProgressUpdated,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            self?.handleDownloadProgress(notification)
        }
        downloadObservers.append(progressObserver)
        
        // Observe download completion
        let completedObserver = NotificationCenter.default.addObserver(
            forName: .downloadCompleted,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            self?.handleDownloadCompleted(notification)
        }
        downloadObservers.append(completedObserver)
        
        // Observe download failure
        let failedObserver = NotificationCenter.default.addObserver(
            forName: .downloadFailed,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            self?.handleDownloadFailed(notification)
        }
        downloadObservers.append(failedObserver)
    }
    
    private func updateDownloadButtonState() {
        guard let audiobook = audiobook else { return }
        
        let downloadManager = AudiobookDownloadManager.shared
        
        if downloadManager.isDownloaded(bookId: audiobook.bookId) {
            // Already downloaded
            downloadButton?.setTitle("Downloaded", for: .normal)
            downloadButton?.setImage(UIImage(systemName: "checkmark.circle.fill"), for: .normal)
            downloadButton?.tintColor = .systemGreen
        } else if let download = model.getDownload(for: audiobook.bookId) {
            // Download in progress or paused
            switch download.status {
            case .downloading, .queued:
                let percentage = Int(download.progress * 100)
                downloadButton?.setTitle("\(percentage)%", for: .normal)
                downloadButton?.setImage(UIImage(systemName: "arrow.down.circle"), for: .normal)
                downloadButton?.tintColor = .systemBlue
                isDownloading = true
            case .paused:
                downloadButton?.setTitle("Resume", for: .normal)
                downloadButton?.setImage(UIImage(systemName: "pause.circle"), for: .normal)
                downloadButton?.tintColor = .systemOrange
            case .failed:
                downloadButton?.setTitle("Retry", for: .normal)
                downloadButton?.setImage(UIImage(systemName: "exclamationmark.circle"), for: .normal)
                downloadButton?.tintColor = .systemRed
            case .completed:
                downloadButton?.setTitle("Downloaded", for: .normal)
                downloadButton?.setImage(UIImage(systemName: "checkmark.circle.fill"), for: .normal)
                downloadButton?.tintColor = .systemGreen
            }
        } else {
            // Not downloaded
            downloadButton?.setTitle("Download", for: .normal)
            downloadButton?.setImage(UIImage(systemName: "arrow.down.circle"), for: .normal)
            downloadButton?.tintColor = .systemBlue
            isDownloading = false
        }
    }
    
    private func showDownloadConfirmation(audiobook: ListenerAudiobook) {
        let chapterCount = audiobook.chapters.count
        let estimatedSizeMB = chapterCount * 5 // 5MB per chapter estimate
        
        let message = "Download \(chapterCount) chapters (~\(estimatedSizeMB)MB)?\n\nThis audiobook will be available for offline playback."
        
        let alert = UIAlertController(
            title: "Download \(audiobook.title)?",
            message: message,
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "Download", style: .default) { [weak self] _ in
            self?.startDownload(audiobook: audiobook)
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        present(alert, animated: true)
    }
    
    private func startDownload(audiobook: ListenerAudiobook) {
        AudiobookDownloadManager.shared.startDownload(for: audiobook)
        isDownloading = true
        updateDownloadButtonState()
        
        // Success haptic
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
        
        // Show toast
        showToast(message: "Download started")
    }
    
    private func showDownloadedAlert() {
        let alert = UIAlertController(
            title: "Already Downloaded",
            message: "This audiobook is already available offline.",
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "Delete Download", style: .destructive) { [weak self] _ in
            self?.confirmDeleteDownload()
        })
        
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        
        present(alert, animated: true)
    }
    
    private func showDownloadInProgressAlert(download: Download, bookId: UUID) {
        let percentage = Int(download.progress * 100)
        
        let alert = UIAlertController(
            title: "Download in Progress",
            message: "Download is \(percentage)% complete.",
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "Pause", style: .default) { [weak self] _ in
            AudiobookDownloadManager.shared.pauseDownload(for: bookId)
            self?.updateDownloadButtonState()
        })
        
        alert.addAction(UIAlertAction(title: "Cancel Download", style: .destructive) { [weak self] _ in
            AudiobookDownloadManager.shared.cancelDownload(for: bookId)
            self?.updateDownloadButtonState()
        })
        
        alert.addAction(UIAlertAction(title: "OK", style: .cancel))
        
        present(alert, animated: true)
    }
    
    private func showResumeDownloadAlert(bookId: UUID) {
        let alert = UIAlertController(
            title: "Download Paused",
            message: "Would you like to resume downloading?",
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "Resume", style: .default) { [weak self] _ in
            AudiobookDownloadManager.shared.resumeDownload(for: bookId)
            self?.updateDownloadButtonState()
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        present(alert, animated: true)
    }
    
    private func showWiFiRequiredAlert() {
        let alert = UIAlertController(
            title: "WiFi Required",
            message: "Your settings require WiFi for downloads. Please connect to WiFi to download this audiobook.",
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        
        present(alert, animated: true)
    }
    
    private func confirmDeleteDownload() {
        guard let audiobook = audiobook else { return }
        
        let alert = UIAlertController(
            title: "Delete Download?",
            message: "This will remove the downloaded audiobook from your device. You can download it again later.",
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "Delete", style: .destructive) { [weak self] _ in
            AudiobookDownloadManager.shared.deleteDownloadedFiles(for: audiobook.bookId)
            self?.updateDownloadButtonState()
            self?.showToast(message: "Download deleted")
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        present(alert, animated: true)
    }
    
    private func handleDownloadProgress(_ notification: Notification) {
        guard let audiobook = audiobook,
              let bookId = notification.userInfo?["bookId"] as? UUID,
              bookId == audiobook.bookId,
              let progress = notification.userInfo?["progress"] as? Double else {
            return
        }
        
        downloadProgress = progress
        updateDownloadButtonState()
    }
    
    private func handleDownloadCompleted(_ notification: Notification) {
        guard let audiobook = audiobook,
              let bookId = notification.userInfo?["bookId"] as? UUID,
              bookId == audiobook.bookId else {
            return
        }
        
        isDownloading = false
        updateDownloadButtonState()
        
        // Success haptic
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
        
        showToast(message: "Download complete!")
    }
    
    private func handleDownloadFailed(_ notification: Notification) {
        guard let audiobook = audiobook,
              let bookId = notification.userInfo?["bookId"] as? UUID,
              bookId == audiobook.bookId,
              let error = notification.userInfo?["error"] as? String else {
            return
        }
        
        isDownloading = false
        updateDownloadButtonState()
        
        // Error haptic
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.error)
        
        showAlert(message: "Download failed: \(error)")
    }
    
    private func isOnWiFi() -> Bool {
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
    
    private func showToast(message: String) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        present(alert, animated: true)
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            alert.dismiss(animated: true)
        }
    }
    
    // MARK: - Navigation
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        if segue.identifier == "startListening" {
            guard let audiobook = audiobook,
                  let dest = segue.destination as? NowPlayingViewController else {
                return
            }
            
            dest.audiobook = audiobook
            dest.experienceMode = selectedMode

            if let chapterIndex = pendingStartChapterIndex,
               chapterIndex >= 0,
               chapterIndex < audiobook.chapters.count {
                dest.initialChapterIndex = chapterIndex
                dest.initialStartTime = audiobook.chapters[chapterIndex].startTime
            }

            pendingStartChapterIndex = nil
        }
    }
}

// MARK: - UITableView DataSource & Delegate
extension BookDetailViewController: UITableViewDataSource, UITableViewDelegate {
    
    func numberOfSections(in tableView: UITableView) -> Int {
        return 1
    }
    
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return audiobook?.chapters.count ?? 0
    }
    
    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        return 0.01
    }
    
    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        return nil
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(withIdentifier: "ChapterCell", for: indexPath) as? ChapterTableViewCell,
              let audiobook = audiobook,
              indexPath.row < audiobook.chapters.count else {
            return UITableViewCell()
        }
        
        let chapter = audiobook.chapters[indexPath.row]
        
        let safeDuration = chapter.duration.isFinite ? chapter.duration : 0
        let totalSeconds = Int(safeDuration)
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let seconds = totalSeconds % 60
        
        let durationString: String
        if hours > 0 {
            durationString = String(format: "%d:%02d:%02d", hours, minutes, seconds)
        } else {
            durationString = String(format: "%d:%02d", minutes, seconds)
        }
        
        cell.configure(chapterNumber: indexPath.row + 1, title: chapter.title, duration: durationString)
        cell.onPlayTapped = { [weak self] in
            self?.playChapter(at: indexPath.row)
        }
        
        return cell
    }
    
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        // Deselect with animation
        tableView.deselectRow(at: indexPath, animated: true)
        
        // Haptic feedback
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
        
        // Safety: Check valid selection
        guard let audiobook = audiobook,
              indexPath.row < audiobook.chapters.count else {
            return
        }

        playChapter(at: indexPath.row)
    }
    
    // MARK: - Author Profile Navigation
    
    @objc private func authorLabelTapped() {
        guard let audiobook = audiobook else { return }
        
        // Navigate to author profile
        let authorFollowVC = AuthorFollowViewController()
        authorFollowVC.authorId = audiobook.authorId
        navigationController?.pushViewController(authorFollowVC, animated: true)
    }
}
