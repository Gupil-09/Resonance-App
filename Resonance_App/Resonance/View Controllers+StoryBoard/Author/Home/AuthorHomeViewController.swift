import UIKit

class AuthorHomeViewController: UIViewController {

    // MARK: - IBOutlets (connect these in storyboard)
    @IBOutlet weak var scrollView: UIScrollView?
    @IBOutlet weak var contentView: UIView?
    @IBOutlet weak var mainStackView: UIStackView?
    @IBOutlet weak var getStartedLabel: UILabel?

    // Create card
    @IBOutlet weak var createCardView: UIView?
    @IBOutlet weak var createIconContainer: UIView?
    @IBOutlet weak var createIconImageView: UIImageView?
    @IBOutlet weak var createTitleLabel: UILabel?
    @IBOutlet weak var createSubtitleLabel: UILabel?
    @IBOutlet weak var createArrowImageView: UIImageView?

    // Record card
    @IBOutlet weak var recordCardView: UIView?
    @IBOutlet weak var recordIconContainer: UIView?
    @IBOutlet weak var recordIconImageView: UIImageView?
    @IBOutlet weak var recordTitleLabel: UILabel?
    @IBOutlet weak var recordSubtitleLabel: UILabel?
    @IBOutlet weak var recordArrowImageView: UIImageView?

    // Continue Working section (Programmatic)
    private var continueWorkingSectionContainer: UIView?
    private var continueWorkingTableView: UITableView?
    private var continueWorkingHeightConstraint: NSLayoutConstraint?
    private var continueWorkingEmptyLabel: UILabel?

    // Stats section - dynamic
    @IBOutlet weak var statsCardView: UIView?
    @IBOutlet weak var statsIconContainer: UIView?
    @IBOutlet weak var statsTitleLabel: UILabel?
    @IBOutlet weak var statsSubtitleLabel: UILabel?

    @IBOutlet weak var booksLabel: UILabel?
    @IBOutlet weak var listenersLabel: UILabel?
    @IBOutlet weak var reviewsLabel: UILabel?
    @IBOutlet weak var hoursLabel: UILabel?

    // MARK: - Properties
    var author: Author? // Set this before presenting the screen
    private var continueWorkingItems: [ContinueWorkingItem] = []
    private var canonicalListenerTotal: Int?
    private var canonicalListenerAuthorId: UUID?

    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        loadAuthorData()
        setupVisuals()
        setupNavigationBar()
        checkIfShouldShowDashboard()
        updateStatsUI()
        refreshCanonicalListenerTotal()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        loadAuthorData()
        checkIfShouldShowDashboard()
        updateStatsUI()
        refreshCanonicalListenerTotal()
        updateNotificationBadge()
        
        // Use dispatch to ensure view is fully loaded
        DispatchQueue.main.async { [weak self] in
            // Setup Continue Working section if not already done
            if self?.continueWorkingSectionContainer == nil {
                self?.setupContinueWorkingSection()
                self?.setupTableView()
            }
            self?.updateContinueWorkingData()
        }
    }
    
    // MARK: - Data Loading

    private func loadAuthorData() {
        if let currentUser = UserDataModel.shared.getCurrentUser() {
            author = AuthorDataModel.shared.getAuthor(for: currentUser.id)
        }
        if author == nil {
            author = AuthorDataModel.shared.getAllAuthors().first
        }

        updateCreateCardTitle()

        let currentAuthorId = author?.id
        if canonicalListenerAuthorId != currentAuthorId {
            canonicalListenerAuthorId = currentAuthorId
            canonicalListenerTotal = nil
        }
    }

    private func refreshCanonicalListenerTotal() {
        guard let authorId = author?.id else { return }

        Task { [weak self] in
            let liveListenerTotal = try? await AuthorDataModelSupabase.shared.getAuthorPublishedBookListenersTotal(authorId: authorId)
            await MainActor.run {
                guard let self else { return }
                guard self.author?.id == authorId else { return }
                guard let liveListenerTotal else { return }

                self.canonicalListenerAuthorId = authorId
                self.canonicalListenerTotal = liveListenerTotal
                self.updateStatsUI()
            }
        }
    }
    
    // MARK: - Dashboard Check
    
    private func checkIfShouldShowDashboard() {
        guard let currentUser = UserDataModel.shared.getCurrentUser(),
              let author = AuthorDataModel.shared.getAuthor(for: currentUser.id) else {
            updateCreateCardTitle()
            return
        }

        updateCreateCardTitle(for: author)
        
        if !author.books.isEmpty {
            // User has books - they should see dashboard
        }
    }

    private func updateCreateCardTitle(for author: Author? = nil) {
        let resolvedAuthor = author ?? self.author
        let hasCreatedAnyBook = !(resolvedAuthor?.books.isEmpty ?? true) || !(resolvedAuthor?.drafts.isEmpty ?? true)
        createTitleLabel?.text = hasCreatedAnyBook ? "Create Book" : "Create Your First Book"
    }
    
    private func navigateToDashboard() {
        guard let dashboardVC = storyboard?.instantiateViewController(withIdentifier: "AuthorDashboardViewController") else {
            return
        }
        navigationController?.setViewControllers([dashboardVC], animated: true)
    }

    // MARK: - UI Setup
    private func setupVisuals() {
        // Corner radius (can also be set in storyboard)
        createCardView?.layer.cornerRadius = 24
        recordCardView?.layer.cornerRadius = 24
        statsCardView?.layer.cornerRadius = 24
        createIconContainer?.layer.cornerRadius = 20
        recordIconContainer?.layer.cornerRadius = 20
        statsIconContainer?.layer.cornerRadius = 22
    }

    private func setupContinueWorkingSection() {
        
        // Check if mainStackView is connected
        guard let mainStackView = mainStackView else { 
            return 
        }
        
        
        
        // Check if already setup
        if continueWorkingSectionContainer != nil {
            return
        }
        
        // 1. Container
        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false
        self.continueWorkingSectionContainer = container
        
        // 2. Main vertical stack for this section
        let sectionStack = UIStackView()
        sectionStack.axis = .vertical
        sectionStack.spacing = 16
        sectionStack.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(sectionStack)
        
        // 3. Header stack
        let headerStack = UIStackView()
        headerStack.axis = .horizontal
        headerStack.alignment = .center
        headerStack.distribution = .fill
        headerStack.spacing = 10
        
        let titleLabel = UILabel()
        titleLabel.text = "Continue Working"
        titleLabel.font = .systemFont(ofSize: 20, weight: .bold)
        titleLabel.textColor = .white
        
        let viewAllButton = UIButton(type: .system)
        let buttonTitle = "View In Drafts"
        let config = UIImage.SymbolConfiguration(pointSize: 12, weight: .medium)
        viewAllButton.setTitle(buttonTitle, for: .normal)
        viewAllButton.setImage(UIImage(systemName: "chevron.right", withConfiguration: config), for: .normal)
        viewAllButton.semanticContentAttribute = .forceRightToLeft
        viewAllButton.tintColor = UIColor(red: 0/255, green: 183/255, blue: 147/255, alpha: 1) // Teal
        viewAllButton.titleLabel?.font = .systemFont(ofSize: 14, weight: .medium)
        viewAllButton.addTarget(self, action: #selector(viewAllContinueWorkingTapped(_:)), for: .touchUpInside)
        
        headerStack.addArrangedSubview(titleLabel)
        headerStack.addArrangedSubview(viewAllButton)
        
        // 4. Table View
        let tableView = UITableView()
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.backgroundColor = .clear
        tableView.separatorStyle = .none
        tableView.isScrollEnabled = false
        self.continueWorkingTableView = tableView
        
        // 4a. Empty state label (shown when no items)
        let emptyLabel = UILabel()
        emptyLabel.text = "Your books in development will appear here"
        emptyLabel.textAlignment = .center
        emptyLabel.textColor = UIColor(white: 0.5, alpha: 1)
        emptyLabel.font = .systemFont(ofSize: 14, weight: .regular)
        emptyLabel.numberOfLines = 0
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        emptyLabel.isHidden = true
        self.continueWorkingEmptyLabel = emptyLabel

        sectionStack.addArrangedSubview(headerStack)
        sectionStack.addArrangedSubview(emptyLabel)
        sectionStack.addArrangedSubview(tableView)
        
        // Constraints
        NSLayoutConstraint.activate([
            sectionStack.topAnchor.constraint(equalTo: container.topAnchor),
            sectionStack.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            sectionStack.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            sectionStack.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])
        
        let heightConstraint = tableView.heightAnchor.constraint(equalToConstant: 0)
        heightConstraint.isActive = true
        self.continueWorkingHeightConstraint = heightConstraint
        
        // Add to main stack view after "Get Started" label and cards
        // Index 0: Get Started Label
        // Index 1: Create First Book Card
        // Index 2: Record Voice Sample Card
        // We want it at index 3 or just add it.
        if mainStackView.arrangedSubviews.count >= 3 {
            mainStackView.insertArrangedSubview(container, at: 3)
        } else {
            mainStackView.addArrangedSubview(container)
        }
        
        container.isHidden = false
    }

    private func setupTableView() {
        continueWorkingTableView?.register(ContinueWorkingCell.self, forCellReuseIdentifier: "ContinueWorkingCell")
        continueWorkingTableView?.dataSource = self
        continueWorkingTableView?.delegate = self
        continueWorkingTableView?.separatorStyle = .none
        continueWorkingTableView?.backgroundColor = .clear
        continueWorkingTableView?.isScrollEnabled = false // Table view is inside a scroll view
    }

    private func updateContinueWorkingData() {
        
        guard let author = author else {
            continueWorkingItems = []
            continueWorkingSectionContainer?.isHidden = false // Keep visible even without author
            continueWorkingEmptyLabel?.isHidden = false
            continueWorkingTableView?.isHidden = true
            continueWorkingHeightConstraint?.constant = 0
            return
        }


        // Items from books (ready, processing, inReview, draft but NOT published)
        let bookItems: [ContinueWorkingItem] = author.books
            .filter { $0.status != .published }
            .map { ContinueWorkingItem(book: $0) }

        // Items from drafts — books that are in draft-review stage
        // Include drafts whose corresponding book is NOT already in bookItems
        let bookIds = Set(bookItems.map { $0.bookId })
        let draftItems: [ContinueWorkingItem] = author.drafts
            .filter { !bookIds.contains($0.book.id) }
            .map { ContinueWorkingItem(draft: $0) }

        // Merge, sort by most recent, cap at 3
        continueWorkingItems = (bookItems + draftItems)
            .sorted { $0.updatedAt > $1.updatedAt }
            .prefix(3)
            .map { $0 }


        // Always show the section
        continueWorkingSectionContainer?.isHidden = false

        if continueWorkingItems.isEmpty {
            continueWorkingEmptyLabel?.isHidden = false
            continueWorkingTableView?.isHidden = true
            continueWorkingHeightConstraint?.constant = 0
        } else {
            continueWorkingEmptyLabel?.isHidden = true
            continueWorkingTableView?.isHidden = false
            continueWorkingTableView?.reloadData()
            let rowHeight: CGFloat = 88
            continueWorkingHeightConstraint?.constant = CGFloat(continueWorkingItems.count) * rowHeight
        }
        view.layoutIfNeeded()
    }

    // MARK: - Navigation Bar & Notifications
    
    private func setupNavigationBar() {
        let bellImage = UIImage(systemName: "bell")
        let barButtonItem = UIBarButtonItem(image: bellImage, style: .plain, target: self, action: #selector(notificationBellTapped))
        barButtonItem.tintColor = .white
        
        navigationItem.rightBarButtonItem = barButtonItem
    }
    
    private func updateNotificationBadge() {
        guard let author = author else { return }
        let activities = AuthorDataModel.shared.getRecentActivities(for: author.id) ?? []
        let notificationActivities = activities.filter { 
            $0.type == .authorApproved || 
            $0.type == .audiobookGenerated || 
            $0.type == .bookUploaded 
        }
        let hasNotifications = !notificationActivities.isEmpty
        
        let iconName = hasNotifications ? "bell.badge.fill" : "bell"
        navigationItem.rightBarButtonItem?.image = UIImage(systemName: iconName)
        
        if hasNotifications {
            navigationItem.rightBarButtonItem?.tintColor = UIColor(red: 251/255, green: 146/255, blue: 60/255, alpha: 1) // Orange badge
        } else {
            navigationItem.rightBarButtonItem?.tintColor = .white
        }
    }
    
    @objc private func notificationBellTapped() {
        guard let author = author else { return }
        let notificationsVC = AuthorNotificationsViewController(authorId: author.id)
        let navController = UINavigationController(rootViewController: notificationsVC)
        
        if let sheet = navController.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
        }
        
        present(navController, animated: true)
    }


    // MARK: - Actions
    
    @IBAction func createFirstBookTapped(_ sender: UIButton) {
        // Segue is connected in storyboard
    }
    
    @IBAction func recordVoiceSample(_ sender: UIButton) {
        // Segue is connected in storyboard
    }
    
    // MARK: - Book Creation
    
    func createNewBook(title: String, description: String, genre: AuthorGenre) {
        // Get the current logged-in user
        guard let currentUser = UserDataModel.shared.getCurrentUser() else {
            return
        }
        
        // Get or create the author profile
        var author: Author
        if let existingAuthor = AuthorDataModel.shared.getAuthor(for: currentUser.id) {
            author = existingAuthor
        } else {
            author = Author(userId: currentUser.id, penName: currentUser.fullName, bio: nil, genres: [genre])
            AuthorDataModel.shared.createAuthor(author)
        }
        
        // Create a new book with draft status
        let newBook = Book(
            authorId: author.id,
            title: title,
            description: description,
            genre: genre,
            status: .draft
        )
        
        // Save the book to the data model
        let success = AuthorDataModel.shared.addBook(newBook, to: author.id)
        
        if success {
            // Show success message and navigate to dashboard
            let alert = UIAlertController(
                title: "Success!",
                message: "Your book '\(title)' has been created. Welcome to your dashboard!",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "Let's Go!", style: .default) { _ in
                // Navigate to dashboard
                //self?.navigateToDashboard()
            })
            present(alert, animated: true)
        }
    }

    // MARK: - Stats
    private func updateStatsUI() {
        guard let author = author else { return }
        let booksPublished = author.books.filter { $0.status == .published }.count
        let fallbackTotalListeners = author.books.reduce(0) { $0 + $1.totalListeners }
        let totalListeners = (canonicalListenerAuthorId == author.id)
            ? (canonicalListenerTotal ?? fallbackTotalListeners)
            : fallbackTotalListeners
        let reviews = author.books.reduce(0) { partialResult, book in
            partialResult + (book.audiobook?.stats.reviewsCount ?? 0)
        }
        let hoursRecorded = author.books.reduce(0) { partialResult, book in
            partialResult + Int(book.audiobook?.totalDuration ?? 0) / 3600
        }

        booksLabel?.text = "\(booksPublished)"
        listenersLabel?.text = "\(totalListeners)"
        reviewsLabel?.text = "\(reviews)"
        hoursLabel?.text = "\(hoursRecorded)"

        // Accessibility
        booksLabel?.accessibilityLabel = "Books published \(booksPublished)"
        listenersLabel?.accessibilityLabel = "Total listeners \(totalListeners)"
        reviewsLabel?.accessibilityLabel = "Reviews \(reviews)"
        hoursLabel?.accessibilityLabel = "Hours recorded \(hoursRecorded)"
    }

    // MARK: - Actions
    @objc func viewAllContinueWorkingTapped(_ sender: UIButton) {
        // Switch to the Drafts tab (index 1)
        tabBarController?.selectedIndex = 1
    }

    // MARK: - Storyboard segues
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        if segue.identifier == "showAuthorVerification" {
            // Book creation flow
        } else if segue.identifier == "showVoiceRecording" {
            // Voice recording flow
        }
    }
}

// MARK: - UITableViewDataSource & Delegate
extension AuthorHomeViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return continueWorkingItems.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(withIdentifier: "ContinueWorkingCell", for: indexPath) as? ContinueWorkingCell else {
            return UITableViewCell()
        }
        let item = continueWorkingItems[indexPath.row]
        cell.configure(with: item, index: indexPath.row)
        return cell
    }

    func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        return 88
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let item = continueWorkingItems[indexPath.row]

        // Find the actual Book from the author's books or drafts
        guard let author = author else { return }
        let book = author.books.first(where: { $0.id == item.bookId })
            ?? author.drafts.first(where: { $0.book.id == item.bookId })?.book
        guard let book = book else { return }

        let draftStoryboard = UIStoryboard(name: "Draft", bundle: nil)
        guard let reviewVC = draftStoryboard.instantiateViewController(withIdentifier: "BookReviewDetailViewController") as? BookReviewDetailViewController else {
            return
        }

        reviewVC.book = book
        reviewVC.author = author
        reviewVC.onBookUpdated = { [weak self] _ in
            self?.loadAuthorData()
            self?.updateContinueWorkingData()
        }

        reviewVC.modalPresentationStyle = .pageSheet
        if let sheet = reviewVC.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
        }

        present(reviewVC, animated: true)
    }
}
