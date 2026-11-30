//
//  DashboardViewController.swift
//  Resonance
//
//  Created by Ramanjot Singh on 19/11/25.
//

import UIKit

class DashboardViewController: UIViewController {
    
    @IBOutlet weak var collectionView: UICollectionView! 
    
    let model = ListenerDataModel.shared  // For library/local data
    let supabaseModel = ListenerDataModelSupabase.shared  //  For Supabase books
    
    private var continueListeningItems: [LibraryItem] = []
    private var trending: [SupabasePublishedBook] = []  //  Use Supabase type
    private var popular: [SupabasePublishedBook] = []  //  Use Supabase type
    private var recommended: [SupabasePublishedBook] = []  //  Use Supabase type
    private var featured: [SupabasePublishedBook] = []  //  Use Supabase type
    private var recentlyAdded: [SupabasePublishedBook] = []  //  Use Supabase type
    
    private let refreshControl = UIRefreshControl()
    private var refreshTask: Task<Void, Never>?
    private var lastRefreshAt: Date?
    private let loadStateView = BackendLoadStateView()
    private let backgroundRefreshIndicator = UIActivityIndicatorView(style: .large)

    // Show only sections that currently have data, so launch doesn't display empty headers.
    private var visibleSections: [DashboardSection] {
        var sections: [DashboardSection] = []
        if !trending.isEmpty {
            sections.append(.trending)
        }
        if !popular.isEmpty {
            sections.append(.popular)
        }
        if !recommended.isEmpty {
            sections.append(.recommended)
        }
        if !featured.isEmpty {
            sections.append(.featured)
        }
        if !continueListeningItems.isEmpty {
            sections.append(.continueListening)
        }
        if !recentlyAdded.isEmpty {
            sections.append(.recentlyAdded)
        }
        return sections
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        collectionView.delegate = self
        collectionView.dataSource = self
        collectionView.collectionViewLayout = createLayout()
        loadStateView.install(in: view)
        setupBackgroundRefreshIndicator()
        
        setupRefreshControl()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleCatalogChanged),
            name: .listenerCatalogChanged,
            object: nil
        )
        loadData()
        refreshCatalogIfNeeded(force: false)
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }
    
    private func setupRefreshControl() {
        refreshControl.tintColor = UIColor(red: 0.035, green: 0.663, blue: 0.635, alpha: 1.0)
        refreshControl.addTarget(self, action: #selector(handleRefresh), for: .valueChanged)
        collectionView.refreshControl = refreshControl
    }

    private func setupBackgroundRefreshIndicator() {
        backgroundRefreshIndicator.translatesAutoresizingMaskIntoConstraints = false
        backgroundRefreshIndicator.hidesWhenStopped = true
        backgroundRefreshIndicator.color = UIColor(red: 0.035, green: 0.663, blue: 0.635, alpha: 1.0)
        view.addSubview(backgroundRefreshIndicator)

        NSLayoutConstraint.activate([
            backgroundRefreshIndicator.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            backgroundRefreshIndicator.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -40)
        ])
    }
    
    @objc private func handleRefresh() {
        refreshCatalogIfNeeded(force: true)
    }

    @objc private func handleCatalogChanged() {
        loadData()
    }
    
    override func viewWillAppear(_ animated: Bool) { // every time view appears calling happens
        super.viewWillAppear(animated) //calling parent class method first
        navigationController?.setNavigationBarHidden(true, animated: animated) // hide nav bar
        tabBarController?.tabBar.isHidden = false // show tab bar

        // Always paint from cache immediately, then refresh in background.
        loadData()
        refreshCatalogIfNeeded(force: false)
    }

    private func refreshCatalogIfNeeded(force: Bool) {
        let refreshCooldown: TimeInterval = 8
        if !force,
           let lastRefreshAt,
           Date().timeIntervalSince(lastRefreshAt) < refreshCooldown {
            return
        }

        // Prevent stacked refreshes when tab switches and notifications happen together.
        if refreshTask != nil { return }
        setBackgroundRefreshing(true)

        refreshTask = Task { [weak self] in
            guard let self else { return }
            defer {
                Task { @MainActor [weak self] in
                    self?.refreshTask = nil
                }
            }

            var didFail = false
            do {
                async let syncTask = ListenerDataModelSupabase.shared.syncPublishedBooks(forceRefresh: force)
                async let libraryTask = ListenerDataModelSupabase.shared.getLibrary(forceRefresh: force)
                _ = try await (syncTask, libraryTask)
            } catch {
                didFail = true
            }

            await MainActor.run {
                if !didFail {
                    self.lastRefreshAt = Date()
                }
                ListenerDataModel.shared.cleanupOrphanedLibraryItems()
                self.loadData()
                if self.refreshControl.isRefreshing {
                    self.refreshControl.endRefreshing()
                }
                self.setBackgroundRefreshing(false)

                if didFail && !self.hasVisibleContent {
                    self.loadStateView.showNetworkError(
                        message: "Network error. Please check your connection and retry."
                    ) { [weak self] in
                        self?.refreshCatalogIfNeeded(force: true)
                    }
                } else {
                    self.loadStateView.hide()
                }
            }
        }
    }

    private func setBackgroundRefreshing(_ isRefreshing: Bool) {
        let shouldShowCenteredLoader = isRefreshing && !hasCatalogContent
        if shouldShowCenteredLoader {
            backgroundRefreshIndicator.startAnimating()
        } else {
            backgroundRefreshIndicator.stopAnimating()
        }
    }

    private var hasCatalogContent: Bool {
        !trending.isEmpty ||
        !popular.isEmpty ||
        !recommended.isEmpty ||
        !featured.isEmpty ||
        !recentlyAdded.isEmpty
    }

    private var hasVisibleContent: Bool {
        !continueListeningItems.isEmpty ||
        hasCatalogContent
    }

    private func createLayout() -> UICollectionViewLayout { 
        let layout = UICollectionViewCompositionalLayout { [weak self] (sectionIndex, layoutEnvironment) -> NSCollectionLayoutSection? in // closure to define layout for each section
            guard let self else { return nil }
            guard sectionIndex < self.visibleSections.count else { return nil }
            let sectionType = self.visibleSections[sectionIndex]
            
            let itemSize: NSCollectionLayoutSize
            let groupSize: NSCollectionLayoutSize
            let item: NSCollectionLayoutItem
            let group: NSCollectionLayoutGroup
            
            switch sectionType {
            case .trending:
                // Trending
                itemSize = NSCollectionLayoutSize(
                    widthDimension: .absolute(160),
                    heightDimension: .absolute(300)
                )
                item = NSCollectionLayoutItem(layoutSize: itemSize)
                item.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 8)
                
                groupSize = NSCollectionLayoutSize(
                    widthDimension: .absolute(160),
                    heightDimension: .absolute(300)
                )
                group = NSCollectionLayoutGroup.horizontal(layoutSize: groupSize, subitems: [item])
                
            case .popular:
                // Popular This Week
                itemSize = NSCollectionLayoutSize(
                    widthDimension: .absolute(250),
                    heightDimension: .absolute(300)
                )
                item = NSCollectionLayoutItem(layoutSize: itemSize)
                item.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 8)
                
                groupSize = NSCollectionLayoutSize(
                    widthDimension: .absolute(250),
                    heightDimension: .absolute(300)
                )
                group = NSCollectionLayoutGroup.horizontal(layoutSize: groupSize, subitems: [item])
                
            case .recommended:
                // Recommended
                itemSize = NSCollectionLayoutSize(
                    widthDimension: .absolute(160),
                    heightDimension: .absolute(300)
                )
                item = NSCollectionLayoutItem(layoutSize: itemSize)
                item.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 8)
                
                groupSize = NSCollectionLayoutSize(
                    widthDimension: .absolute(160),
                    heightDimension: .absolute(300)
                )
                group = NSCollectionLayoutGroup.horizontal(layoutSize: groupSize, subitems: [item])
                
            case .featured:
                // Featured
                itemSize = NSCollectionLayoutSize(
                    widthDimension: .absolute(230),
                    heightDimension: .absolute(340)
                )
                item = NSCollectionLayoutItem(layoutSize: itemSize)
                item.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 8)
                
                groupSize = NSCollectionLayoutSize(
                    widthDimension: .absolute(230),
                    heightDimension: .absolute(340)
                )
                group = NSCollectionLayoutGroup.horizontal(layoutSize: groupSize, subitems: [item])
                
            case .continueListening:
                // Continue Listening - Use 92% of screen width to prevent next cell from peeking
                let screenWidth = layoutEnvironment.container.effectiveContentSize.width
                let cellWidth = screenWidth * 0.92  // 92% of screen width
                
                itemSize = NSCollectionLayoutSize(
                    widthDimension: .absolute(cellWidth),
                    heightDimension: .absolute(120)
                )
                item = NSCollectionLayoutItem(layoutSize: itemSize)
                item.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 8)
                
                groupSize = NSCollectionLayoutSize(
                    widthDimension: .absolute(cellWidth),
                    heightDimension: .absolute(120)
                )
                group = NSCollectionLayoutGroup.horizontal(layoutSize: groupSize, subitems: [item])
                
            case .recentlyAdded:
                // Recently Added
                itemSize = NSCollectionLayoutSize(
                    widthDimension: .absolute(160),
                    heightDimension: .absolute(300)
                )
                item = NSCollectionLayoutItem(layoutSize: itemSize)
                item.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 8)
                
                groupSize = NSCollectionLayoutSize(
                    widthDimension: .absolute(160),
                    heightDimension: .absolute(300)
                )
                group = NSCollectionLayoutGroup.horizontal(layoutSize: groupSize, subitems: [item])
            }
            
            // Horizontal scrolling section
            let section = NSCollectionLayoutSection(group: group)
            section.orthogonalScrollingBehavior = .continuous
            section.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 0, bottom: 16, trailing: 0)
            
            // Add header
            let headerSize = NSCollectionLayoutSize(
                widthDimension: .fractionalWidth(1.0),
                heightDimension: .absolute(60)
            )
            let sectionHeader = NSCollectionLayoutBoundarySupplementaryItem(
                layoutSize: headerSize,
                elementKind: UICollectionView.elementKindSectionHeader,
                alignment: .top
            )
            section.boundarySupplementaryItems = [sectionHeader]
            
            return section
        }
        return layout
    }
    
    private func loadData() {
        model.ensureCurrentListener()
        
        guard let listenerId = model.currentListenerId else {
            return
        }
        
        // Use the same source as Library screen so both tabs always match.
        let localInProgress = model
            .getLibrary(for: listenerId)
            .filter { $0.progress > 0 && !$0.isCompleted }
            .sorted { $0.lastListened > $1.lastListened }

        continueListeningItems = Array(localInProgress.prefix(5))
        
        //  Diversified allocation across dashboard sections (instead of raw shuffle).
        let sectionBooks = buildDiversifiedSectionBooks(listenerId: listenerId, limitPerSection: 10)
        trending = sectionBooks[.trending] ?? []
        popular = sectionBooks[.popular] ?? []
        recommended = sectionBooks[.recommended] ?? []
        featured = sectionBooks[.featured] ?? []
        recentlyAdded = sectionBooks[.recentlyAdded] ?? []
        
        collectionView.reloadData()
    }

    /// Builds section lists so the same index across sections prefers different books.
    /// This avoids repetitive cards like the same title showing at slot 0 in multiple sections.
    private func buildDiversifiedSectionBooks(
        listenerId: UUID,
        limitPerSection: Int
    ) -> [DashboardSection: [SupabasePublishedBook]] {
        let allBooks = supabaseModel.cachedPublishedBooks
        guard !allBooks.isEmpty else { return [:] }

        let sections: [DashboardSection] = [.trending, .popular, .recommended, .featured, .recentlyAdded]
        let effectiveLimit = max(0, min(limitPerSection, allBooks.count))
        guard effectiveLimit > 0 else { return [:] }

        let dailySeed = dashboardSeed(for: listenerId)
        let rankedPools: [DashboardSection: [SupabasePublishedBook]] = [
            .trending: rotatedBooks(supabaseModel.getTrendingAudiobooks(limit: allBooks.count), by: dailySeed + 1),
            .popular: rotatedBooks(Array(allBooks.sorted { $0.averageRating > $1.averageRating }), by: dailySeed + 3),
            .recommended: rotatedBooks(supabaseModel.getRecommendedAudiobooks(limit: allBooks.count), by: dailySeed + 5),
            .featured: rotatedBooks(supabaseModel.getFeaturedAudiobooks(limit: allBooks.count), by: dailySeed + 7),
            .recentlyAdded: rotatedBooks(
                supabaseModel.getNewReleases(limit: allBooks.count).isEmpty
                    ? Array(allBooks.sorted { $0.publishedDate > $1.publishedDate })
                    : supabaseModel.getNewReleases(limit: allBooks.count),
                by: dailySeed + 11
            )
        ]

        var assigned: [DashboardSection: [SupabasePublishedBook]] = [:]
        var sectionUsed: [DashboardSection: Set<UUID>] = [:]
        var globalUsage: [UUID: Int] = [:]

        for section in sections {
            assigned[section] = []
            sectionUsed[section] = []
        }

        // Pass 1: enforce "different books at same index" across sections.
        for _ in 0..<effectiveLimit {
            var usedAtThisIndex: Set<UUID> = []
            for section in sections {
                guard let pool = rankedPools[section] else { continue }
                guard let picked = pickBestCandidate(
                    from: pool,
                    usedAtIndex: usedAtThisIndex,
                    usedInSection: sectionUsed[section] ?? [],
                    globalUsage: globalUsage
                ) else {
                    continue
                }

                assigned[section, default: []].append(picked)
                sectionUsed[section, default: []].insert(picked.id)
                usedAtThisIndex.insert(picked.id)
                globalUsage[picked.id, default: 0] += 1
            }
        }

        // Pass 2: top-up each section (still no duplicates inside the same section).
        for section in sections {
            guard let pool = rankedPools[section] else { continue }
            while assigned[section, default: []].count < effectiveLimit {
                guard let picked = pickBestCandidate(
                    from: pool,
                    usedAtIndex: [],
                    usedInSection: sectionUsed[section] ?? [],
                    globalUsage: globalUsage
                ) else {
                    break
                }

                assigned[section, default: []].append(picked)
                sectionUsed[section, default: []].insert(picked.id)
                globalUsage[picked.id, default: 0] += 1
            }
        }

        return assigned
    }

    private func dashboardSeed(for listenerId: UUID) -> Int {
        var hasher = Hasher()
        hasher.combine(listenerId)
        hasher.combine(Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 0)
        return abs(hasher.finalize())
    }

    private func rotatedBooks(_ books: [SupabasePublishedBook], by offset: Int) -> [SupabasePublishedBook] {
        guard !books.isEmpty else { return [] }
        let shift = ((offset % books.count) + books.count) % books.count
        guard shift != 0 else { return books }
        return Array(books[shift...]) + Array(books[..<shift])
    }

    private func pickBestCandidate(
        from pool: [SupabasePublishedBook],
        usedAtIndex: Set<UUID>,
        usedInSection: Set<UUID>,
        globalUsage: [UUID: Int]
    ) -> SupabasePublishedBook? {
        var bestBook: SupabasePublishedBook?
        var bestUsage = Int.max
        var bestOrder = Int.max

        for (order, book) in pool.enumerated() {
            if usedAtIndex.contains(book.id) || usedInSection.contains(book.id) {
                continue
            }

            let usageCount = globalUsage[book.id, default: 0]
            let isBetter = usageCount < bestUsage || (usageCount == bestUsage && order < bestOrder)
            if isBetter {
                bestBook = book
                bestUsage = usageCount
                bestOrder = order
            }
        }

        return bestBook
    }
    
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        if segue.identifier == "showSeeAll",
           let seeAllVC = segue.destination as? SeeAllViewController,
           let sectionTag = sender as? Int,
           let section = DashboardSection(rawValue: sectionTag) {
            
            switch section {
            case .trending:
                seeAllVC.titleText = "Trending Now"
                seeAllVC.audiobooks = trending.map { convertSupabaseToListenerAudiobook($0) }
            case .popular:
                seeAllVC.titleText = "Popular This Week"
                seeAllVC.audiobooks = popular.map { convertSupabaseToListenerAudiobook($0) }
            case .recommended:
                seeAllVC.titleText = "Recommended for You"
                seeAllVC.audiobooks = recommended.map { convertSupabaseToListenerAudiobook($0) }
            case .featured:
                seeAllVC.titleText = "Featured"
                seeAllVC.audiobooks = featured.map { convertSupabaseToListenerAudiobook($0) }
            case .recentlyAdded:
                seeAllVC.titleText = "Recently Added"
                seeAllVC.audiobooks = recentlyAdded.map { convertSupabaseToListenerAudiobook($0) }
            case .continueListening:
                break
            }
        } else if segue.identifier == "showBookDetail",
                  let bookDetailVC = segue.destination as? BookDetailViewController,
                  let audiobook = sender as? ListenerAudiobook {
            bookDetailVC.audiobook = audiobook
        }
    }
    
    private func navigateToBookDetail(audiobook: ListenerAudiobook) {
        // Check if user is guest and has reached limit
        if let currentUser = UserDataModelSupabase.shared.cachedCurrentUser,
           currentUser.isGuest {
            let canAccess = GuestAccessManager.shared.canAccessBook(bookId: audiobook.id)
            if !canAccess {
                showGuestLimitAlert()
                return
            }
        }
        
        performSegue(withIdentifier: "showBookDetail", sender: audiobook)
    }
    
    private func showGuestLimitAlert() {
        let accessed = GuestAccessManager.shared.getAccessedBookCount()
        
        let alert = UIAlertController(
            title: "Guest Limit Reached",
            message: "You've listened to \(accessed)/6 books as a guest. Sign up for free to enjoy unlimited audiobooks!",
            preferredStyle: .alert
        )
        alert.overrideUserInterfaceStyle = .dark
        
        alert.addAction(UIAlertAction(title: "Maybe Later", style: .cancel))
        alert.addAction(UIAlertAction(title: "Sign Up", style: .default) { [weak self] _ in
            self?.navigateToLogin()
        })
        
        present(alert, animated: true)
    }
    
    private func navigateToLogin() {
        // Navigate back to login screen via storyboard initial controller.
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
}

extension DashboardViewController: UICollectionViewDataSource {
    
    func numberOfSections(in collectionView: UICollectionView) -> Int {
        return visibleSections.count
    }
    
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        guard section < visibleSections.count else { return 0 }
        let sectionType = visibleSections[section]
        
        switch sectionType {
        case .trending:
            return trending.count
        case .popular:
            return popular.count
        case .recommended:
            return recommended.count
        case .featured:
            return featured.count
        case .continueListening:
            return continueListeningItems.count
        case .recentlyAdded:
            return recentlyAdded.count
        }
    }
    
    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        guard indexPath.section < visibleSections.count else { return UICollectionViewCell() }
        let sectionType = visibleSections[indexPath.section]
        
        if sectionType == .continueListening {
            guard let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "ContinueListeningCell", for: indexPath) as? ContinueListeningCell else {
                return UICollectionViewCell()
            }
            
            let item = continueListeningItems[indexPath.item]
            cell.configure(with: item.audiobook, progress: item.progress)
            cell.delegate = self
            return cell
        } else {
            guard let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "AudiobookCell", for: indexPath) as? AudiobookCollectionViewCell else {
                return UICollectionViewCell()
            }
            
            let audiobook: SupabasePublishedBook  //  Use Supabase type
            switch sectionType {
            case .trending:
                audiobook = trending[indexPath.item]
            case .popular:
                audiobook = popular[indexPath.item]
            case .recommended:
                audiobook = recommended[indexPath.item]
            case .featured:
                audiobook = featured[indexPath.item]
            case .recentlyAdded:
                audiobook = recentlyAdded[indexPath.item]
            case .continueListening:
                // Convert to SupabasePublishedBook for continuity (this path won't execute due to earlier condition)
                fatalError("Unexpected continueListening in this branch")
            }
            
            //  Convert SupabasePublishedBook to ListenerAudiobook for cell
            let listenerBook = convertSupabaseToListenerAudiobook(audiobook)
            cell.configure(with: listenerBook, for: sectionType)
            return cell
        }
    }
    // for creating headers for each section--->0,1,2,3,4,5 (6 sections)
    func collectionView(_ collectionView: UICollectionView, viewForSupplementaryElementOfKind kind: String, at indexPath: IndexPath) -> UICollectionReusableView {
        guard kind == UICollectionView.elementKindSectionHeader,
              let header = collectionView.dequeueReusableSupplementaryView(
                ofKind: kind,
                withReuseIdentifier: "DashboardHeaderView",
                for: indexPath
              ) as? DashboardSectionHeaderView,
              indexPath.section < visibleSections.count else {
            return UICollectionReusableView()
        }

        let section = visibleSections[indexPath.section]
        
        header.configure(
            title: section.title,
            iconName: section.iconName,
            showSeeAll: section.showSeeAll,
            section: section.rawValue //pass section raw value to the dashboard header vc in that file
        )
        
        header.onSeeAllTapped = { [weak self] sectionRaw in
            guard let self = self,
                  let section = DashboardSection(rawValue: sectionRaw),
                  section != .continueListening else { return }
            
            self.performSegue(withIdentifier: "showSeeAll", sender: sectionRaw)
        }
        
        return header
    }
}

extension DashboardViewController: UICollectionViewDelegate {
    
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        collectionView.deselectItem(at: indexPath, animated: true)
        
        guard indexPath.section < visibleSections.count else { return }
        let sectionType = visibleSections[indexPath.section]
        
        let audiobook: ListenerAudiobook
        switch sectionType {
        case .trending:
            audiobook = convertSupabaseToListenerAudiobook(trending[indexPath.item])
        case .popular:
            audiobook = convertSupabaseToListenerAudiobook(popular[indexPath.item])
        case .recommended:
            audiobook = convertSupabaseToListenerAudiobook(recommended[indexPath.item])
        case .featured:
            audiobook = convertSupabaseToListenerAudiobook(featured[indexPath.item])
        case .continueListening:
            audiobook = continueListeningItems[indexPath.item].audiobook
        case .recentlyAdded:
            audiobook = convertSupabaseToListenerAudiobook(recentlyAdded[indexPath.item])
        }
        
        navigateToBookDetail(audiobook: audiobook)
    }
}

extension DashboardViewController: ContinueListeningCellDelegate {
    
    func didTapPlay(for audiobook: ListenerAudiobook) {
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        guard let nowPlayingVC = storyboard.instantiateViewController(withIdentifier: "NowPlayingViewController") as? NowPlayingViewController else {
            return
        }
        
        nowPlayingVC.audiobook = audiobook
        nowPlayingVC.experienceMode = ListenerExperienceMode.pureNarration
        nowPlayingVC.modalPresentationStyle = UIModalPresentationStyle.fullScreen
        
        present(nowPlayingVC, animated: true)
    }
    
    func didTapDelete(for audiobook: ListenerAudiobook) {
        let alert = UIAlertController(
            title: "Remove from Library",
            message: "Are you sure you want to remove \"\(audiobook.title)\" from your library?",
            preferredStyle: .alert
        )
        alert.overrideUserInterfaceStyle = .dark
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Remove", style: .destructive) { [weak self] _ in
            self?.model.removeFromLibrary(audiobook.bookId)
            self?.loadData()
        })
        
        present(alert, animated: true)
    }
    
    //  CONVERSION METHOD: SupabasePublishedBook → ListenerAudiobook
    private func convertSupabaseToListenerAudiobook(_ supabaseBook: SupabasePublishedBook) -> ListenerAudiobook {
        let chapters = supabaseBook.chapters.enumerated().map { index, ch in
            ListenerChapter(
                title: ch.title,
                duration: ch.duration,
                order: index,
                startTime: ch.startTime,
                audioUrl: ch.audioUrl,
                bucketName: ch.bucketName
            )
        }
        
        let genre = ListenerGenre(rawValue: supabaseBook.genre) ?? .fiction
        
        var audiobook = ListenerAudiobook(
            id: supabaseBook.bookId,
            bookId: supabaseBook.bookId,
            title: supabaseBook.title,
            authorName: supabaseBook.authorName,
            authorId: supabaseBook.authorId,
            genre: genre,
            duration: supabaseBook.resolvedDuration,
            description: supabaseBook.bookDescription
        )
        
        // Set additional properties
        audiobook.coverImageURL = resolvedCoverURL(for: supabaseBook)
        audiobook.audioFileURL = supabaseBook.audioFileURL
        audiobook.rating = supabaseBook.averageRating
        audiobook.reviewCount = supabaseBook.totalRatings
        audiobook.chapters = chapters
        audiobook.releaseDate = supabaseBook.publishedDate
        audiobook.isFeatured = supabaseBook.totalPlays > 1000
        audiobook.isNewRelease = Date().timeIntervalSince(supabaseBook.publishedDate) < 30 * 24 * 3600 // 30 days
        
        return audiobook
    }

    private func resolvedCoverURL(for supabaseBook: SupabasePublishedBook) -> String? {
        let directCover = supabaseBook.coverImageURL?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !directCover.isEmpty {
            return directCover
        }

        let bookId = supabaseBook.bookId.uuidString
        let storagePathCandidates = [
            "covers/\(bookId).jpg",
            "\(bookId).jpg",
            "covers/Book_Cover_\(bookId).jpg",
            "Book_Cover_\(bookId).jpg"
        ]

        for storagePath in storagePathCandidates {
            if let publicURL = try? SupabaseManager.shared.getPublicURL(bucket: "covers", path: storagePath) {
                return publicURL
            }
        }

        return nil
    }
}
