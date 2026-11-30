//
//  ListenerTabBarController.swift
//  Resonance_player
//
//  Created by Ramanjot Singh on 19/11/25.
//

import UIKit

class ListenerTabBarController: UITabBarController {
    
    private var miniPlayerView: MiniPlayerView!
    private var audioObservers: [NSObjectProtocol] = []
    private var lastSyncedTab: Int = -1
    private var lastTabBarSize: CGSize = .zero
    private let miniPlayerHeight: CGFloat = 80
    private var miniPlayerReservedBottomInset: CGFloat { miniPlayerHeight }
    private var isMiniPlayerVisible = false
    private let selectedTabColor = UIColor(red: 0x09/255.0, green: 0xA9/255.0, blue: 0xA2/255.0, alpha: 1.0)
    private let unselectedTabColor = UIColor.white
    
    override func viewDidLoad() {
        super.viewDidLoad()
        overrideUserInterfaceStyle = .dark
        view.backgroundColor = UIColor(red: 0x12/255.0, green: 0x1C/255.0, blue: 0x2A/255.0, alpha: 1.0)
        AppLaunchPreferences.savePreferredRole(.listener)
        restorePreferredSelectedTabIfAvailable()
        setupTabBar()
        createMiniPlayerView()
        setupMiniPlayer()
        setupAudioObservers()
        setupTabBarObserver()
        updateMiniPlayerInsetsForAllTabs()
        registerForTraitChangesIfNeeded()
        prewarmListenerCaches()
    }
    
    private func setupTabBarObserver() {
        // Sync books when switching to Home or Search tabs
        self.delegate = self
    }

    private func prewarmListenerCaches() {
        Task {
            _ = try? await ListenerDataModelSupabase.shared.syncPublishedBooks(forceRefresh: false)
            _ = try? await ListenerDataModelSupabase.shared.getLibrary(forceRefresh: false)
        }
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        AppLaunchPreferences.savePreferredRole(.listener)
        setupTabBar()
        
        if AudioPlayerManager.shared.getCurrentAudiobook() != nil {
            updateMiniPlayerUI()
            showMiniPlayer()
        }
    }
    
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        setupTabBar()
    }
    
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if tabBar.bounds.size != lastTabBarSize {
            lastTabBarSize = tabBar.bounds.size
            configureStableTabItemLayout()
        }
        clearTabBarBackdropIfNeeded()
        applyPerItemTabColors()
    }
    
    @available(iOS, introduced: 13.0, deprecated: 17.0)
    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        setupTabBar()
    }

    private func registerForTraitChangesIfNeeded() {
        guard #available(iOS 17.0, *) else { return }
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, _) in
            self.setupTabBar()
        }
    }
    
    private func setupTabBar() {
        view.backgroundColor = UIColor(red: 0x12/255.0, green: 0x1C/255.0, blue: 0x2A/255.0, alpha: 1.0)
        tabBar.tintColor = selectedTabColor
        tabBar.unselectedItemTintColor = unselectedTabColor
        tabBar.backgroundColor = .clear
        tabBar.barTintColor = nil
        tabBar.isTranslucent = true
        tabBar.layer.backgroundColor = UIColor.clear.cgColor
        tabBar.layer.borderWidth = 0
        tabBar.clipsToBounds = true
        
        if #available(iOS 13.0, *) {
            let appearance = UITabBarAppearance()
            appearance.configureWithTransparentBackground()
            appearance.backgroundEffect = nil
            appearance.backgroundColor = .clear
            appearance.shadowColor = .clear
            
            let normalAttributes: [NSAttributedString.Key: Any] = [
                .foregroundColor: unselectedTabColor
            ]
            let selectedAttributes: [NSAttributedString.Key: Any] = [
                .foregroundColor: selectedTabColor
            ]
            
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

        // Remove any legacy image/shadow backgrounds to keep the bar fully clear.
        tabBar.backgroundImage = UIImage()
        tabBar.shadowImage = UIImage()
        tabBar.selectionIndicatorImage = UIImage()
        
        configureStableTabItemLayout()
        applyPerItemTabColors()
        DispatchQueue.main.async { [weak self] in
            self?.clearTabBarBackdropIfNeeded()
            self?.configureStableTabItemLayout()
            self?.applyPerItemTabColors()
        }
    }

    private func clearTabBarBackdropIfNeeded() {
        // iOS can re-insert an internal background view; clear only that view.
        tabBar.subviews.forEach { subview in
            let className = String(describing: type(of: subview))
            if className.contains("UIBarBackground") {
                subview.backgroundColor = .clear

                if let effectView = subview as? UIVisualEffectView {
                    effectView.effect = nil
                }

                subview.subviews.forEach { nested in
                    if let nestedEffect = nested as? UIVisualEffectView {
                        nestedEffect.effect = nil
                    }
                    nested.backgroundColor = .clear
                }
            }
        }

        // Remove any selection indicator layer/image if the system re-applies it.
        tabBar.selectionIndicatorImage = UIImage()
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
        let preferredIndex = AppLaunchPreferences.preferredTabIndex(for: .listener, fallback: selectedIndex)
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
    
    // MARK: - Audiobook Navigation
    
    private func playNextAudiobook() {
        guard AudioPlayerManager.shared.playAdjacentAudiobook(.next) != nil else { return }
        updateMiniPlayerUI()
        showMiniPlayer()
    }
    
    private func playPreviousAudiobook() {
        guard AudioPlayerManager.shared.playAdjacentAudiobook(.previous) != nil else { return }
        updateMiniPlayerUI()
        showMiniPlayer()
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
        nowPlayingVC.modalPresentationStyle = .fullScreen
        
        // Present from the selected tab's navigation controller
        if let selectedNav = selectedViewController as? UINavigationController {
            selectedNav.present(nowPlayingVC, animated: true)
        } else {
            selectedViewController?.present(nowPlayingVC, animated: true)
        }
    }
    
    // MARK: - Cleanup
    
    deinit {
        audioObservers.forEach { NotificationCenter.default.removeObserver($0) }
    }
}

// MARK: - UITabBarControllerDelegate
extension ListenerTabBarController: UITabBarControllerDelegate {
    func tabBarController(_ tabBarController: UITabBarController, didSelect viewController: UIViewController) {
        applyPerItemTabColors()
        updateMiniPlayerInsetsForAllTabs()
        let selectedIndex = tabBarController.selectedIndex
        AppLaunchPreferences.savePreferredTabIndex(selectedIndex, for: .listener)
        
        if (selectedIndex == 0 || selectedIndex == 1) && selectedIndex != lastSyncedTab {
            ListenerDataModel.shared.syncPublishedBooks()
            lastSyncedTab = selectedIndex
        }
    }
}
