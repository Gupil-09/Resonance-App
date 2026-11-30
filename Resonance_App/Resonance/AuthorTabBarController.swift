 import UIKit

class AuthorTabBarController: UITabBarController {
    
    private var miniPlayerView: MiniPlayerView!
    private var audioObservers: [NSObjectProtocol] = []
    private var lastTabBarSize: CGSize = .zero
    private let miniPlayerHeight: CGFloat = 80
    private let miniPlayerReservedBottomInset: CGFloat = 96
    private var isMiniPlayerVisible = false
    private let selectedTabColor = UIColor(red: 0.035294117647058823, green: 0.66274509803921566, blue: 0.63529411764705879, alpha: 1.0)
    private let unselectedTabColor = UIColor.white

    override func viewDidLoad() {
        super.viewDidLoad()
        AppLaunchPreferences.savePreferredRole(.author)
        restorePreferredSelectedTabIfAvailable()
        delegate = self
        setupTabBarAppearance()
        createMiniPlayerView()
        setupMiniPlayer()
        setupAudioObservers()
        updateMiniPlayerInsetsForAllTabs()
        registerForTraitChangesIfNeeded()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        AppLaunchPreferences.savePreferredRole(.author)
        setupTabBarAppearance()
        
        if AudioPlayerManager.shared.getCurrentAudiobook() != nil {
            updateMiniPlayerUI()
            showMiniPlayer()
        }
    }
    
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if #available(iOS 13.0, *) {
            overrideUserInterfaceStyle = .dark
            view.window?.overrideUserInterfaceStyle = .dark
        }
        setupTabBarAppearance()
    }
    
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if tabBar.bounds.size != lastTabBarSize {
            lastTabBarSize = tabBar.bounds.size
            configureStableTabItemLayout()
        }
        applyPerItemTabColors()
    }
    
    @available(iOS, introduced: 13.0, deprecated: 17.0)
    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        setupTabBarAppearance()
    }

    private func registerForTraitChangesIfNeeded() {
        guard #available(iOS 17.0, *) else { return }
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, _) in
            self.setupTabBarAppearance()
        }
    }
    
    private func setupTabBarAppearance() {
        tabBar.tintColor = selectedTabColor
        tabBar.unselectedItemTintColor = unselectedTabColor
        tabBar.backgroundColor = .clear
        tabBar.barTintColor = nil
        tabBar.isTranslucent = true
        
        if #available(iOS 13.0, *) {
            tabBar.overrideUserInterfaceStyle = .dark
            
            let appearance = UITabBarAppearance()
            appearance.configureWithDefaultBackground()
            
            let normalAttributes: [NSAttributedString.Key: Any] = [.foregroundColor: unselectedTabColor]
            let selectedAttributes: [NSAttributedString.Key: Any] = [.foregroundColor: selectedTabColor]
            
            let itemAppearances = [
                appearance.stackedLayoutAppearance,
                appearance.inlineLayoutAppearance,
                appearance.compactInlineLayoutAppearance
            ]
            
            itemAppearances.forEach { itemAppearance in
                itemAppearance.normal.iconColor = unselectedTabColor
                itemAppearance.normal.titleTextAttributes = normalAttributes
                itemAppearance.selected.iconColor = selectedTabColor
                itemAppearance.selected.titleTextAttributes = selectedAttributes
            }
            
            tabBar.standardAppearance = appearance
            
            if #available(iOS 15.0, *) {
                tabBar.scrollEdgeAppearance = appearance
            }
        }
        
        configureStableTabItemLayout()
        applyPerItemTabColors()
        DispatchQueue.main.async { [weak self] in
            self?.configureStableTabItemLayout()
            self?.applyPerItemTabColors()
        }
    }

    private func configureStableTabItemLayout() {
        guard let items = tabBar.items, !items.isEmpty else { return }
        tabBar.itemPositioning = .fill
        tabBar.itemSpacing = 0
        tabBar.itemWidth = tabBar.bounds.width / CGFloat(items.count)
        tabBar.setNeedsLayout()
        tabBar.layoutIfNeeded()
    }
    
    private func applyPerItemTabColors() {
        let normalAttributes: [NSAttributedString.Key: Any] = [.foregroundColor: unselectedTabColor]
        let selectedAttributes: [NSAttributedString.Key: Any] = [.foregroundColor: selectedTabColor]
        
        tabBar.items?.forEach { item in
            item.setTitleTextAttributes(normalAttributes, for: .normal)
            item.setTitleTextAttributes(selectedAttributes, for: .selected)
            
            if let image = item.image {
                item.image = image.withRenderingMode(.alwaysTemplate)
            }
            if let selectedImage = item.selectedImage {
                item.selectedImage = selectedImage.withRenderingMode(.alwaysTemplate)
            }
        }
    }

    private func restorePreferredSelectedTabIfAvailable() {
        guard let count = viewControllers?.count, count > 0 else { return }
        let preferredIndex = AppLaunchPreferences.preferredTabIndex(for: .author, fallback: selectedIndex)
        selectedIndex = min(max(preferredIndex, 0), count - 1)
    }
    
    // MARK: - Mini Player Setup
    
    private func createMiniPlayerView() {
        // Mini player view is created programmatically
        miniPlayerView = MiniPlayerView()
        miniPlayerView.translatesAutoresizingMaskIntoConstraints = false
        miniPlayerView.isHidden = true
        
        // Add to view hierarchy
        view.addSubview(miniPlayerView)
        
        // Set up constraints
        NSLayoutConstraint.activate([
            miniPlayerView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            miniPlayerView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            miniPlayerView.bottomAnchor.constraint(equalTo: tabBar.topAnchor),
            miniPlayerView.heightAnchor.constraint(equalToConstant: miniPlayerHeight)
        ])
    }
    
    private func setupMiniPlayer() {
        miniPlayerView.isHidden = true
        
        // Configure callbacks
        miniPlayerView.onTap = { [weak self] in
            self?.presentNowPlayingViewController()
        }
        
        miniPlayerView.onPlayPause = {
            AudioPlayerManager.shared.togglePlayPause()
        }
        
        miniPlayerView.onPrevious = { [weak self] in
            self?.playPreviousAudiobook()
        }
        
        miniPlayerView.onNext = { [weak self] in
            self?.playNextAudiobook()
        }
        
        miniPlayerView.onBookmark = { [weak self] in
            self?.addBookmarkAtCurrentTime()
        }
        
        miniPlayerView.onDismiss = { [weak self] in
            self?.hideMiniPlayer()
            AudioPlayerManager.shared.pause()
        }
        
        // Check if there's an active playback session
        if AudioPlayerManager.shared.getCurrentAudiobook() != nil {
            updateMiniPlayerUI()
            showMiniPlayer()
        }
    }
    
    private func addBookmarkAtCurrentTime() {
        guard let audiobook = AudioPlayerManager.shared.getCurrentAudiobook() else { return }
        
        let currentTime = AudioPlayerManager.shared.getCurrentTime()
        let chapterIndex = AudioPlayerManager.shared.getCurrentChapterIndex()
        
        let bookmark = Bookmark(
            audiobookId: audiobook.id,
            chapterIndex: chapterIndex,
            timestamp: currentTime,
            note: nil,
            audiobookTitle: audiobook.title
        )
        
        ListenerDataModel.shared.addBookmark(bookmark)
        
        // Show confirmation
        let alert = UIAlertController(title: "Bookmark Added", message: "Bookmark saved at current position", preferredStyle: .alert)
        alert.overrideUserInterfaceStyle = .dark
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        
        if let topVC = getTopViewController() {
            topVC.present(alert, animated: true)
        }
    }
    
    private func getTopViewController() -> UIViewController? {
        let base: UIViewController?
        if let selectedNav = selectedViewController as? UINavigationController {
            base = selectedNav.visibleViewController ?? selectedNav.topViewController
        } else {
            base = selectedViewController
        }

        var top = base
        while let presented = top?.presentedViewController {
            top = presented
        }
        return top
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

        let unavailableObserver = NotificationCenter.default.addObserver(
            forName: .audiobookUnavailable,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            self?.handleAudiobookUnavailable(notification)
        }
        audioObservers.append(unavailableObserver)
    }
    
    // MARK: - Notification Handlers
    
    private func handlePlaybackStateChange(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let isPlaying = userInfo["isPlaying"] as? Bool,
              userInfo["audiobook"] as? ListenerAudiobook != nil else {
            return
        }
        
        // Update mini player UI
        miniPlayerView?.updatePlayPauseState(isPlaying: isPlaying)
        
        // Show mini player if playing, or if paused but still has content
        if AudioPlayerManager.shared.getCurrentAudiobook() != nil {
            updateMiniPlayerUI()
            showMiniPlayer()
        }
    }
    
    private func handleProgressUpdate(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let progress = userInfo["progress"] as? Float else {
            return
        }
        
        miniPlayerView?.updateProgress(progress)
    }

    private func handleAudiobookUnavailable(_ notification: Notification) {
        hideMiniPlayer()

        let removedTitle = (notification.userInfo?["title"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let message: String
        if let removedTitle, !removedTitle.isEmpty {
            message = "'\(removedTitle)' is no longer available."
        } else {
            message = "This audiobook is no longer available."
        }

        let alert = UIAlertController(
            title: "Audiobook Unavailable",
            message: message,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        alert.overrideUserInterfaceStyle = .dark

        getTopViewController()?.present(alert, animated: true)
    }
    
    // MARK: - Mini Player Display
    
    private func updateMiniPlayerUI() {
        guard let audiobook = AudioPlayerManager.shared.getCurrentAudiobook() else {
            return
        }
        
        let progress = AudioPlayerManager.shared.getCurrentProgress()
        let isPlaying = AudioPlayerManager.shared.isCurrentlyPlaying()
        
        miniPlayerView?.configure(audiobook: audiobook, progress: progress, isPlaying: isPlaying)
    }

    private func playNextAudiobook() {
        guard playAdjacentAudiobookInAuthorQueue(.next) != nil else { return }
        updateMiniPlayerUI()
        showMiniPlayer()
    }

    private func playPreviousAudiobook() {
        guard playAdjacentAudiobookInAuthorQueue(.previous) != nil else { return }
        updateMiniPlayerUI()
        showMiniPlayer()
    }
    
    private func showMiniPlayer() {
        guard let miniPlayerView = miniPlayerView else { return }
        guard miniPlayerView.isHidden else { return }
        guard AudioPlayerManager.shared.isCurrentlyPlaying() else { return }
        
        isMiniPlayerVisible = true
        updateMiniPlayerInsetsForAllTabs()
        miniPlayerView.show(animated: true)
    }
    
    func hideMiniPlayer() {
        guard let miniPlayerView = miniPlayerView else {
            return
        }
        
        isMiniPlayerVisible = false
        updateMiniPlayerInsetsForAllTabs()
        if !miniPlayerView.isHidden {
            miniPlayerView.hide(animated: true)
        }
    }

    private func updateMiniPlayerInsetsForAllTabs() {
        let inset = isMiniPlayerVisible ? miniPlayerReservedBottomInset : 0
        viewControllers?.forEach { applyBottomInset(inset, to: $0) }
    }

    private func applyBottomInset(_ inset: CGFloat, to controller: UIViewController) {
        if let nav = controller as? UINavigationController {
            nav.additionalSafeAreaInsets.bottom = inset
            // Avoid double-applying the same inset through both navigation and child controllers.
            nav.viewControllers.forEach { $0.additionalSafeAreaInsets.bottom = 0 }
        } else {
            controller.additionalSafeAreaInsets.bottom = inset
        }
    }
    
    // MARK: - Navigation
    
    private func presentNowPlayingViewController() {
        guard let audiobook = AudioPlayerManager.shared.getCurrentAudiobook() else {
            return
        }
        
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        guard let nowPlayingVC = storyboard.instantiateViewController(
            withIdentifier: "NowPlayingViewController"
        ) as? NowPlayingViewController else {
            return
        }
        
        nowPlayingVC.audiobook = audiobook
        nowPlayingVC.experienceMode = AudioPlayerManager.shared.getCurrentExperienceMode() ?? .pureNarration
        nowPlayingVC.navigationQueue = buildAuthorNavigationQueue(currentAudiobook: audiobook)
        nowPlayingVC.restrictNavigationToQueue = true
        nowPlayingVC.modalPresentationStyle = .fullScreen
        
        // Present from the selected tab's navigation controller
        if let selectedNav = selectedViewController as? UINavigationController {
            selectedNav.present(nowPlayingVC, animated: true)
        } else {
            selectedViewController?.present(nowPlayingVC, animated: true)
        }
    }

    private func playAdjacentAudiobookInAuthorQueue(_ direction: AudiobookNavigationDirection) -> ListenerAudiobook? {
        guard let current = AudioPlayerManager.shared.getCurrentAudiobook() else { return nil }
        let queue = buildAuthorNavigationQueue(currentAudiobook: current)
        guard queue.count > 1 else { return nil }

        let mode = AudioPlayerManager.shared.getCurrentExperienceMode() ?? .pureNarration

        guard let currentIndex = queue.firstIndex(where: { $0.bookId == current.bookId || $0.id == current.id }) else {
            let fallback = (direction == .next) ? queue.first! : queue.last!
            AudioPlayerManager.shared.loadAudiobook(fallback, experienceMode: mode)
            AudioPlayerManager.shared.play()
            return fallback
        }

        let targetIndex: Int
        switch direction {
        case .next:
            targetIndex = (currentIndex + 1) % queue.count
        case .previous:
            targetIndex = (currentIndex == 0) ? queue.count - 1 : currentIndex - 1
        }

        let target = queue[targetIndex]
        AudioPlayerManager.shared.loadAudiobook(target, experienceMode: mode)
        AudioPlayerManager.shared.play()
        return target
    }

    private func buildAuthorNavigationQueue(currentAudiobook: ListenerAudiobook) -> [ListenerAudiobook] {
        let currentUser = UserDataModelSupabase.shared.cachedCurrentUser ?? UserDataModel.shared.getCurrentUser()
        let signedInAuthorId = currentUser.flatMap { AuthorDataModel.shared.getAuthor(for: $0.id)?.id }
        let queueAuthorId = signedInAuthorId ?? currentAudiobook.authorId

        var candidates = ListenerDataModel.shared.getAudiobooksByAuthor(authorId: queueAuthorId)
        candidates.append(currentAudiobook)

        var seenBookIds = Set<UUID>()
        var deduped: [ListenerAudiobook] = []
        for var candidate in candidates {
            candidate = candidate.normalizedForBookId()
            guard !seenBookIds.contains(candidate.bookId) else { continue }
            seenBookIds.insert(candidate.bookId)
            deduped.append(candidate)
        }

        let playable = deduped.filter {
            AudioPlayerManager.shared.hasAudioFile(for: $0) || $0.bookId == currentAudiobook.bookId
        }
        return playable.isEmpty ? [currentAudiobook.normalizedForBookId()] : playable
    }
    
    // MARK: - Cleanup
    
    deinit {
        audioObservers.forEach { NotificationCenter.default.removeObserver($0) }
    }
}

extension AuthorTabBarController: UITabBarControllerDelegate {
    func tabBarController(_ tabBarController: UITabBarController, didSelect viewController: UIViewController) {
        applyPerItemTabColors()
        updateMiniPlayerInsetsForAllTabs()
        AppLaunchPreferences.savePreferredTabIndex(tabBarController.selectedIndex, for: .author)
    }
}
