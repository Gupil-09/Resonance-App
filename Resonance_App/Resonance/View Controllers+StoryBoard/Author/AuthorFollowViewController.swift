//
//  AuthorFollowViewController.swift
//  Resonance
//
//  View controller for displaying author profile with follow/unfollow functionality
//

import UIKit

class AuthorFollowViewController: UIViewController {
    private enum ReportSurface {
        case author
    }
    
    // MARK: - UI Components
    
    private let scrollView = UIScrollView()
    private let contentView = UIView()
    
    private let profileImageView: UIImageView = {
        let imageView = UIImageView()
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.layer.cornerRadius = 50
        imageView.layer.borderWidth = 2
        imageView.layer.borderColor = UIColor.systemGray4.cgColor
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.backgroundColor = .systemGray6
        return imageView
    }()
    
    private let penNameLabel: UILabel = {
        let label = UILabel()
        label.font = .systemFont(ofSize: 24, weight: .bold)
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private let followButton: UIButton = {
        let button = UIButton(type: .system)
        button.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        button.layer.cornerRadius = 8
        button.translatesAutoresizingMaskIntoConstraints = false
        button.transform = .identity  // For animations
        return button
    }()
    
    private let followerCountLabel: UILabel = {
        let label = UILabel()
        label.font = .systemFont(ofSize: 14)
        label.textColor = .secondaryLabel
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private let statsStackView: UIStackView = {
        let stack = UIStackView()
        stack.axis = .horizontal
        stack.distribution = .fillEqually
        stack.spacing = 20
        stack.translatesAutoresizingMaskIntoConstraints = false
        return stack
    }()
    
    private let booksLabel = StatLabel(title: "Books", value: "0")
    private let listenersLabel = StatLabel(title: "Listeners", value: "0")
    private let ratingLabel = StatLabel(title: "Rating", value: "0.0")
    
    private let booksCollectionView: UICollectionView = {
        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .vertical
        layout.minimumInteritemSpacing = 10
        layout.minimumLineSpacing = 10
        layout.sectionInset = UIEdgeInsets(top: 10, left: 10, bottom: 10, right: 10)
        
        let collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        collectionView.backgroundColor = UIColor(red: 0.12, green: 0.15, blue: 0.20, alpha: 1.0)
        collectionView.register(BookCoverCell.self, forCellWithReuseIdentifier: "BookCoverCell")
        return collectionView
    }()
    
    // MARK: - Properties
    
    var authorId: UUID?
    private var author: Author?
    private var isFollowing = false
    private var publishedBooks: [SupabasePublishedBook] = []
    private var followerCount = 0
    
    // MARK: - Lifecycle
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupActions()
        loadAuthorData()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleModerationStateChanged),
            name: .moderationBlocksChanged,
            object: nil
        )
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        exitIfBlocked()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }
    
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // Invalidate layout to recalculate cell sizes with correct bounds
        booksCollectionView.collectionViewLayout.invalidateLayout()
    }
    
    // MARK: - Setup
    
    private func setupUI() {
        view.backgroundColor = UIColor(red: 0.12, green: 0.15, blue: 0.20, alpha: 1.0)
        title = "Author Profile"
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            image: UIImage(systemName: "ellipsis"),
            style: .plain,
            target: self,
            action: #selector(showSafetyActions)
        )
        
        // Add close button if presented modally
        if presentingViewController != nil {
            navigationItem.leftBarButtonItem = UIBarButtonItem(
                barButtonSystemItem: .close,
                target: self,
                action: #selector(closeButtonTapped)
            )
        }
        
        view.addSubview(scrollView)
        scrollView.addSubview(contentView)
        
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        contentView.translatesAutoresizingMaskIntoConstraints = false
        
        contentView.addSubview(profileImageView)
        contentView.addSubview(penNameLabel)
        contentView.addSubview(followButton)
        contentView.addSubview(followerCountLabel)
        contentView.addSubview(statsStackView)
        contentView.addSubview(booksCollectionView)
        
        statsStackView.addArrangedSubview(booksLabel)
        statsStackView.addArrangedSubview(listenersLabel)
        statsStackView.addArrangedSubview(ratingLabel)
        
        booksCollectionView.delegate = self
        booksCollectionView.dataSource = self
        
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            
            contentView.topAnchor.constraint(equalTo: scrollView.topAnchor),
            contentView.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor),
            contentView.widthAnchor.constraint(equalTo: scrollView.widthAnchor),
            
            profileImageView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 20),
            profileImageView.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            profileImageView.widthAnchor.constraint(equalToConstant: 100),
            profileImageView.heightAnchor.constraint(equalToConstant: 100),
            
            penNameLabel.topAnchor.constraint(equalTo: profileImageView.bottomAnchor, constant: 16),
            penNameLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            penNameLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            
            followButton.topAnchor.constraint(equalTo: penNameLabel.bottomAnchor, constant: 20),
            followButton.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            followButton.widthAnchor.constraint(equalToConstant: 200),
            followButton.heightAnchor.constraint(equalToConstant: 44),
            
            followerCountLabel.topAnchor.constraint(equalTo: followButton.bottomAnchor, constant: 8),
            followerCountLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            followerCountLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            
            statsStackView.topAnchor.constraint(equalTo: followerCountLabel.bottomAnchor, constant: 24),
            statsStackView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 40),
            statsStackView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -40),
            
            booksCollectionView.topAnchor.constraint(equalTo: statsStackView.bottomAnchor, constant: 24),
            booksCollectionView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            booksCollectionView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            booksCollectionView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            booksCollectionView.heightAnchor.constraint(equalToConstant: 400)
        ])
        
        updateFollowButton(isFollowing: false, animated: false)
    }
    
    private func setupActions() {
        followButton.addTarget(self, action: #selector(followButtonTapped), for: .touchUpInside)
    }
    
    // MARK: - Data Loading
    
    private func loadAuthorData() {
        guard let authorId = authorId else { return }
        
        
        Task {
            do {
                // Load author from Supabase
                author = try await AuthorDataModelSupabase.shared.getAuthorById(authorId)
                
                // Try to get local cached author data (this may have local profile image paths)
                let localAuthor = author.flatMap { AuthorDataModel.shared.getAuthorById($0.id) }
                
                // Load user to get profile image URL
                var user: User? = nil
                var localUser: User? = nil
                
                if let userId = author?.userId {
                    // Check if this author is the CURRENT logged-in user
                    
                    let cachedSupabaseUser = UserDataModelSupabase.shared.cachedCurrentUser
                    let cachedLocalUser = UserDataModel.shared.getCurrentUser()
                    
                    
                    let currentUser = cachedSupabaseUser ?? cachedLocalUser
                    
                    if currentUser?.id == userId {
                        // This is the logged-in user viewing their own profile
                        // Use the cached current user which has the uploaded profile image
                        localUser = currentUser
                    } else {
                        // This is a different author - fetch from Supabase
                        user = try? await SupabaseDataService.shared.getUser(byId: userId)
                        
                        // Try local cached user (may have local file paths)
                        localUser = UserDataModel.shared.getUser(by: userId)
                    }
                }
                
                // Load PUBLISHED books from published_books table (not books table)
                publishedBooks = try await SupabaseDataService.shared.getPublishedBooks(byAuthorId: authorId)
                
                // Keep a no-op touch to avoid dead-code stripping of early fetch in debug-only probes.
                _ = publishedBooks.first
                
                // Load follower count
                followerCount = try await AuthorDataModelSupabase.shared.getFollowerCount(authorId: authorId)
                
                // Check if current user is following
                if let currentUser = UserDataModel.shared.getCurrentUser() {
                    isFollowing = try await AuthorDataModelSupabase.shared.isFollowing(
                        userId: currentUser.id,
                        authorId: authorId
                    )
                }
                
                // Load analytics
                let totalListeners = try await AuthorDataModelSupabase.shared.getAuthorPublishedBookListenersTotal(authorId: authorId)
                let ratedBooks = publishedBooks.filter { $0.totalRatings > 0 && $0.averageRating > 0 }
                let avgRating = ratedBooks.isEmpty
                    ? 0.0
                    : ratedBooks.reduce(0.0) { $0 + $1.averageRating } / Double(ratedBooks.count)
                
                await MainActor.run {
                    updateUI(
                        author: author,
                        localAuthor: localAuthor,
                        user: user,
                        localUser: localUser,
                        publishedBooks: publishedBooks,
                        followerCount: followerCount,
                        totalListeners: totalListeners,
                        avgRating: avgRating,
                        isFollowing: isFollowing
                    )
                }
            } catch {
                await MainActor.run {
                    showError("Failed to load author data: \(error.localizedDescription)")
                }
            }
        }
    }
    
    private func updateUI(author: Author?, localAuthor: Author?, user: User?, localUser: User?, publishedBooks: [SupabasePublishedBook], followerCount: Int, totalListeners: Int, avgRating: Double, isFollowing: Bool) {
        guard let author = author else { return }
        
        
        penNameLabel.text = author.penName
        
        // Load profile image - Priority: Local User > Supabase User > Local Author > Supabase Author > Published books
        var profileImageURL: String? = nil
        
        // 1. Try local cached User (may have local file paths)
        if let localUserURL = localUser?.profileImageURL, !localUserURL.isEmpty {
            profileImageURL = localUserURL
        }
        // 2. Try Supabase User
        else if let userURL = user?.profileImageURL, !userURL.isEmpty {
            profileImageURL = userURL
        }
        // 3. Try local cached Author
        else if let localAuthorURL = localAuthor?.profileImageURL, !localAuthorURL.isEmpty {
            profileImageURL = localAuthorURL
        }
        // 4. Try Supabase Author
        else if let authorURL = author.profileImageURL, !authorURL.isEmpty {
            profileImageURL = authorURL
        }
        // 5. Fallback to published books
        else if let bookURL = publishedBooks.first?.authorProfileImageURL, !bookURL.isEmpty {
            profileImageURL = bookURL
        }
        
        if let url = profileImageURL, !url.isEmpty {
            loadImage(from: url)
        } else {
            setDefaultProfileImage()
        }
        
        // Update stats
        booksLabel.setValue("\(publishedBooks.count)")
        listenersLabel.setValue(formatNumber(totalListeners))
        ratingLabel.setValue(String(format: "%.1f", avgRating))
        
        // Update follower count
        followerCountLabel.text = "\(formatNumber(followerCount)) followers"
        
        // Update follow button (no animation on initial load)
        updateFollowButton(isFollowing: isFollowing, animated: false)
        
        // Reload books collection
        self.publishedBooks = publishedBooks
        booksCollectionView.reloadData()
    }
    
    private func updateFollowButton(isFollowing: Bool, animated: Bool = false) {
        self.isFollowing = isFollowing
        
        let updateUI = {
            if isFollowing {
                self.followButton.setTitle("Following", for: .normal)
                self.followButton.backgroundColor = UIColor(white: 0.35, alpha: 1.0)  // Lighter grey
                self.followButton.setTitleColor(UIColor(white: 0.9, alpha: 1.0), for: .normal)
            } else {
                self.followButton.setTitle("Follow", for: .normal)
                self.followButton.backgroundColor = UIColor(red: 0.0, green: 0.8, blue: 0.6, alpha: 1.0)  // Green
                self.followButton.setTitleColor(.white, for: .normal)
            }
        }
        
        if animated {
            // YouTube-style bounce animation
            UIView.animate(withDuration: 0.1, animations: {
                self.followButton.transform = CGAffineTransform(scaleX: 0.9, y: 0.9)
            }) { _ in
                UIView.animate(withDuration: 0.2, delay: 0, usingSpringWithDamping: 0.5, initialSpringVelocity: 0.8, options: .curveEaseInOut, animations: {
                    self.followButton.transform = .identity
                    updateUI()
                })
            }
        } else {
            updateUI()
        }
    }
    
    private func loadImage(from urlString: String) {
        
        // Check if it's a remote URL (Supabase)
        if urlString.lowercased().hasPrefix("http"), let url = URL(string: urlString) {
            
            Task {
                do {
                    let (data, _) = try await URLSession.shared.data(from: url)
                    
                    if let image = UIImage(data: data) {
                        await MainActor.run {
                            self.profileImageView.image = image
                            self.profileImageView.tintColor = nil
                        }
                    } else {
                        await MainActor.run {
                            self.setDefaultProfileImage()
                        }
                    }
                } catch {
                    await MainActor.run {
                        self.setDefaultProfileImage()
                    }
                }
            }
        } 
        // Try loading from local file path
        else if let localImage = FileStorageManager.shared.loadImage(fromPath: urlString) {
            profileImageView.image = localImage
            profileImageView.tintColor = nil
        }
        // Fallback to default icon
        else {
            setDefaultProfileImage()
        }
    }
    
    private func setDefaultProfileImage() {
        profileImageView.image = UIImage(systemName: "person.crop.circle.fill")
        profileImageView.tintColor = .systemGray3
    }
    
    // MARK: - Actions
    
    @objc private func followButtonTapped() {
        guard let currentUser = UserDataModel.shared.getCurrentUser(),
              let authorId = authorId else {
            return
        }
        
        // Block guest users from following authors
        if currentUser.isGuest {
            showGuestFollowAlert()
            return
        }
        
        // Prevent self-following
        if author?.userId == currentUser.id {
            showError("You cannot follow yourself")
            return
        }
        
        followButton.isEnabled = false
        
        Task {
            do {
                if isFollowing {
                    try await AuthorDataModelSupabase.shared.unfollowAuthor(
                        userId: currentUser.id,
                        authorId: authorId
                    )
                    followerCount -= 1
                    await AnalyticsService.shared.trackAuthorUnfollowed(authorId: authorId)
                } else {
                    try await AuthorDataModelSupabase.shared.followAuthor(
                        userId: currentUser.id,
                        authorId: authorId
                    )
                    followerCount += 1
                    await AnalyticsService.shared.trackAuthorFollowed(authorId: authorId)
                }
                
                await MainActor.run {
                    isFollowing.toggle()
                    updateFollowButton(isFollowing: isFollowing, animated: true)
                    followerCountLabel.text = "\(formatNumber(followerCount)) followers"
                    followButton.isEnabled = true
                }
            } catch {
                await MainActor.run {
                    showError("Failed to update follow status: \(error.localizedDescription)")
                    followButton.isEnabled = true
                }
            }
        }
    }
    
    @objc private func closeButtonTapped() {
        dismiss(animated: true)
    }

    @objc private func handleModerationStateChanged() {
        exitIfBlocked()
    }

    @objc private func showSafetyActions() {
        guard let authorId = authorId else { return }

        let alert = UIAlertController(title: "Safety Options", message: penNameLabel.text, preferredStyle: .actionSheet)
        alert.addAction(UIAlertAction(title: "Report Author", style: .default) { [weak self] _ in
            self?.presentReportReasons(for: .author)
        })

        if ModerationService.shared.isAuthorBlocked(authorId) {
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
    
    // MARK: - Helpers
    
    private func formatNumber(_ number: Int) -> String {
        if number >= 1000 {
            let value = Double(number) / 1000.0
            return String(format: "%.1fK", value)
        }
        return "\(number)"
    }
    
    private func showError(_ message: String) {
        let alert = UIAlertController(title: "Error", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }

    private func presentReportReasons(for surface: ReportSurface) {
        let alert = UIAlertController(
            title: "Report Author",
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
        guard let authorId = authorId else { return }

        Task {
            do {
                switch surface {
                case .author:
                    try await ModerationService.shared.submitAuthorReport(authorId: authorId, reason: reason)
                }

                await MainActor.run {
                    self.showInfo("Thanks. Your report has been submitted for review.")
                }
            } catch {
                await MainActor.run {
                    self.handleModerationError(error, actionDescription: "submit this report")
                }
            }
        }
    }

    private func confirmBlockAuthor() {
        guard let authorId = authorId else { return }

        let authorName = penNameLabel.text ?? "this author"
        let alert = UIAlertController(
            title: "Block Author",
            message: "You will no longer see books from \(authorName) in your catalog and recommendations.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Block", style: .destructive) { [weak self] _ in
            self?.blockAuthor(authorId: authorId, authorName: authorName)
        })
        present(alert, animated: true)
    }

    private func blockAuthor(authorId: UUID, authorName: String) {
        Task {
            do {
                try await ModerationService.shared.blockAuthor(authorId: authorId)
                await MainActor.run {
                    let alert = UIAlertController(
                        title: "Author Blocked",
                        message: "\(authorName) has been blocked and their content will be hidden from your listener experience.",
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
            showInfo(moderationError.localizedDescription)
            return
        }

        showError("Could not \(actionDescription). \(error.localizedDescription)")
    }

    private func showInfo(_ message: String) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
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

    private func exitIfBlocked() {
        guard let authorId = authorId, ModerationService.shared.isAuthorBlocked(authorId) else { return }

        let alert = UIAlertController(
            title: "Author Blocked",
            message: "This author's content is hidden because you blocked them.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "OK", style: .default) { [weak self] _ in
            self?.navigationController?.popViewController(animated: true)
        })

        if presentedViewController == nil {
            present(alert, animated: true)
        }
    }
    
    private func showGuestFollowAlert() {
        let alert = UIAlertController(
            title: "Account Required",
            message: "Sign up or log in to follow authors and get updates on their new releases",
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "Sign Up", style: .default) { [weak self] _ in
            self?.navigateToLogin()
        })
        alert.addAction(UIAlertAction(title: "Log In", style: .default) { [weak self] _ in
            self?.navigateToLogin()
        })
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        present(alert, animated: true)
    }
    
    private func navigateToLogin() {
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
    
    // MARK: - Book Detail Navigation
    
    private func navigateToBookDetail(book: SupabasePublishedBook) {
        // Show loading indicator
        let loadingAlert = UIAlertController(title: nil, message: "Loading...", preferredStyle: .alert)
        let loadingIndicator = UIActivityIndicatorView(style: .medium)
        loadingIndicator.translatesAutoresizingMaskIntoConstraints = false
        loadingIndicator.startAnimating()
        loadingAlert.view.addSubview(loadingIndicator)
        NSLayoutConstraint.activate([
            loadingIndicator.centerXAnchor.constraint(equalTo: loadingAlert.view.centerXAnchor),
            loadingIndicator.topAnchor.constraint(equalTo: loadingAlert.view.topAnchor, constant: 50)
        ])
        present(loadingAlert, animated: true)
        
        
        // Book is already from published_books table, navigate directly
        Task {
            await navigateToPublishedBook(publishedBook: book, loadingAlert: loadingAlert)
        }
    }
    
    private func navigateToPublishedBook(publishedBook: SupabasePublishedBook, loadingAlert: UIAlertController) async {
        // Convert to ListenerAudiobook
        let listenerAudiobook = convertSupabaseToListenerAudiobook(publishedBook)
        
        await MainActor.run {
            loadingAlert.dismiss(animated: true) {
                // Navigate to BookDetailViewController
                let storyboard = UIStoryboard(name: "Main", bundle: nil)
                if let bookDetailVC = storyboard.instantiateViewController(withIdentifier: "BookDetailViewController") as? BookDetailViewController {
                    bookDetailVC.audiobook = listenerAudiobook
                    self.navigationController?.pushViewController(bookDetailVC, animated: true)
                } else {
                    self.showError("Unable to open book details.")
                }
            }
        }
    }
    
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
            duration: supabaseBook.totalDuration,
            description: supabaseBook.bookDescription
        )
        
        // Set additional properties
        audiobook.coverImageURL = supabaseBook.coverImageURL
        audiobook.audioFileURL = supabaseBook.audioFileURL
        audiobook.rating = supabaseBook.averageRating
        audiobook.reviewCount = supabaseBook.totalRatings
        audiobook.chapters = chapters
        audiobook.releaseDate = supabaseBook.publishedDate
        audiobook.isFeatured = supabaseBook.totalPlays > 1000
        audiobook.isNewRelease = Date().timeIntervalSince(supabaseBook.publishedDate) < 30 * 24 * 3600 // 30 days
        
        return audiobook
    }
}

// MARK: - CollectionView DataSource & Delegate

extension AuthorFollowViewController: UICollectionViewDataSource, UICollectionViewDelegate, UICollectionViewDelegateFlowLayout {
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return publishedBooks.count
    }
    
    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "BookCoverCell", for: indexPath) as! BookCoverCell
        let book = publishedBooks[indexPath.row]
        
        
        cell.configure(with: book)
        return cell
    }
    
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        let padding: CGFloat = 10  // Space between cells
        let totalPadding = padding * 4  // Left (10) + Middle (10) + Middle (10) + Right (10)
        let availableWidth = collectionView.bounds.width - totalPadding
        let itemWidth = floor(availableWidth / 3)  // 3 columns
        let itemHeight = itemWidth * 1.5  // Standard book cover aspect ratio
        
        
        return CGSize(width: itemWidth, height: itemHeight)
    }
    
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        guard indexPath.row < publishedBooks.count else { return }
        
        let book = publishedBooks[indexPath.row]
        navigateToBookDetail(book: book)
    }
}

// MARK: - BookCoverCell

class BookCoverCell: UICollectionViewCell {
    private var bookTitle: String = ""
    
    private let coverImageView: UIImageView = {
        let imageView = UIImageView()
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.layer.cornerRadius = 8
        imageView.backgroundColor = .systemGray5
        imageView.translatesAutoresizingMaskIntoConstraints = false
        return imageView
    }()
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    override func prepareForReuse() {
        super.prepareForReuse()
        coverImageView.image = nil
        coverImageView.backgroundColor = .systemGray5
        coverImageView.subviews.forEach { $0.removeFromSuperview() }
        bookTitle = ""
    }
    
    private func setupUI() {
        contentView.addSubview(coverImageView)
        NSLayoutConstraint.activate([
            coverImageView.topAnchor.constraint(equalTo: contentView.topAnchor),
            coverImageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            coverImageView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            coverImageView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor)
        ])
    }
    
    func configure(with book: SupabasePublishedBook) {
        // Reset image immediately (important for cell reuse)
        coverImageView.image = nil
        coverImageView.backgroundColor = .systemGray5
        coverImageView.subviews.forEach { $0.removeFromSuperview() }
        
        // Store book title for fallback use
        bookTitle = book.title
        
        
        // Load Supabase URL
        if let coverURL = book.coverImageURL, !coverURL.isEmpty {
            loadImage(from: coverURL)
        } else {
            setFallbackImageWithTitle(bookTitle)
        }
    }
    
    private func setFallbackImageWithTitle(_ title: String) {
        // Create a colored background with the first letter of the title
        let colors: [UIColor] = [
            UIColor(red: 0.2, green: 0.6, blue: 0.86, alpha: 1.0),  // Blue
            UIColor(red: 0.0, green: 0.8, blue: 0.6, alpha: 1.0),   // Teal
            UIColor(red: 0.9, green: 0.5, blue: 0.2, alpha: 1.0),   // Orange
            UIColor(red: 0.7, green: 0.3, blue: 0.8, alpha: 1.0),   // Purple
            UIColor(red: 0.95, green: 0.3, blue: 0.5, alpha: 1.0)   // Pink
        ]
        
        let firstLetter = String(title.prefix(1)).uppercased()
        let colorIndex = abs(title.hashValue) % colors.count
        
        coverImageView.backgroundColor = colors[colorIndex]
        
        // Create an attributed string with the first letter
        let label = UILabel(frame: coverImageView.bounds)
        label.text = firstLetter
        label.textAlignment = .center
        label.font = UIFont.boldSystemFont(ofSize: 60)
        label.textColor = .white
        label.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        
        // Remove any existing subviews
        coverImageView.subviews.forEach { $0.removeFromSuperview() }
        coverImageView.addSubview(label)
        
    }
    
    private func loadImage(from urlString: String) {
        guard let url = URL(string: urlString) else { 
            setFallbackImageWithTitle(bookTitle)
            return 
        }
        
        Task {
            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                if let image = UIImage(data: data) {
                    await MainActor.run {
                        self.coverImageView.subviews.forEach { $0.removeFromSuperview() }
                        self.coverImageView.image = image
                        self.coverImageView.backgroundColor = .clear
                    }
                } else {
                    await MainActor.run {
                        self.setFallbackImageWithTitle(self.bookTitle)
                    }
                }
            } catch {
                await MainActor.run {
                    self.setFallbackImageWithTitle(self.bookTitle)
                }
            }
        }
    }
}

// MARK: - StatLabel (Helper View)

class StatLabel: UIView {
    private let titleLabel: UILabel = {
        let label = UILabel()
        label.font = .systemFont(ofSize: 12)
        label.textColor = .secondaryLabel
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private let valueLabel: UILabel = {
        let label = UILabel()
        label.font = .systemFont(ofSize: 20, weight: .bold)
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    init(title: String, value: String) {
        super.init(frame: .zero)
        titleLabel.text = title
        valueLabel.text = value
        setupUI()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    private func setupUI() {
        addSubview(valueLabel)
        addSubview(titleLabel)
        
        NSLayoutConstraint.activate([
            valueLabel.topAnchor.constraint(equalTo: topAnchor),
            valueLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            
            titleLabel.topAnchor.constraint(equalTo: valueLabel.bottomAnchor, constant: 4),
            titleLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            titleLabel.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }
    
    func setValue(_ value: String) {
        valueLabel.text = value
    }
}
