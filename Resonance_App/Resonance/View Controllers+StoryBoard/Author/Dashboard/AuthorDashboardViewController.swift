////
////  AuthorDashboardViewController.swift
////  Resonance
////
////  Created on 3 December 2025.
////
//
//import UIKit
//
//class AuthorDashboardViewController: UIViewController {
//    
//    // MARK: - IBOutlets
//    
//    // Main scroll view structure
//    @IBOutlet weak var scrollView: UIScrollView!
//    @IBOutlet weak var contentView: UIView!
//    @IBOutlet weak var mainStackView: UIStackView!
//    
//    // Header section
//    @IBOutlet weak var headerContainer: UIView!
//    @IBOutlet weak var dashboardTitleLabel: UILabel!
//    @IBOutlet weak var settingsButton: UIButton!
//    @IBOutlet weak var profileCardView: UIView!
//    @IBOutlet weak var profileIconContainer: UIView!
//    @IBOutlet weak var profileNameLabel: UILabel!
//    @IBOutlet weak var profileSubtitleLabel: UILabel!
//    @IBOutlet weak var ratingLabel: UILabel!
//    @IBOutlet weak var booksCountLabel: UILabel!
//    
//    // Quick actions section
//    @IBOutlet weak var quickActionsStack: UIStackView!
//    @IBOutlet weak var newBookCardView: UIView!
//    @IBOutlet weak var newBookIconImageView: UIImageView!
//    @IBOutlet weak var newBookTitleLabel: UILabel!
//    @IBOutlet weak var newBookSubtitleLabel: UILabel!
//    
//    @IBOutlet weak var recordCardView: UIView!
//    @IBOutlet weak var recordIconImageView: UIImageView!
//    @IBOutlet weak var recordTitleLabel: UILabel!
//    @IBOutlet weak var recordSubtitleLabel: UILabel!
//    
//    @IBOutlet weak var draftsCardView: UIView!
//    @IBOutlet weak var draftsIconImageView: UIImageView!
//    @IBOutlet weak var draftsTitleLabel: UILabel!
//    @IBOutlet weak var draftsSubtitleLabel: UILabel!
//    
//    @IBOutlet weak var myBooksCardView: UIView!
//    @IBOutlet weak var myBooksIconImageView: UIImageView!
//    @IBOutlet weak var myBooksTitleLabel: UILabel!
//    @IBOutlet weak var myBooksSubtitleLabel: UILabel!
//    
//    // Continue Working section
//    @IBOutlet weak var continueWorkingSectionStack: UIStackView!
//    @IBOutlet weak var continueWorkingListStack: UIStackView!
//    @IBOutlet weak var viewAllButton: UIButton!
//    
//    // Recent Activity section
//    @IBOutlet weak var recentActivitySectionStack: UIStackView!
//    @IBOutlet weak var recentActivityListStack: UIStackView!
//    
//    // MARK: - Properties
//    
//    var author: Author?
//    private var hasPresentedIdentityVerification = false
//    
//    // MARK: - Lifecycle
//    
//    override func viewDidLoad() {
//        super.viewDidLoad()
//        setupUI()
//        loadData()
//    }
//    
//    override func viewWillAppear(_ animated: Bool) {
//        super.viewWillAppear(animated)
//        hasPresentedIdentityVerification = false
//        // Reload data when view appears
//        loadData()
//    }
//
//    override func viewDidAppear(_ animated: Bool) {
//        super.viewDidAppear(animated)
//        presentIdentityVerificationIfNeeded()
//    }
//    
//    // MARK: - UI Setup
//    
//    private func setupUI() {
//        view.backgroundColor = UIColor(red: 11/255, green: 17/255, blue: 24/255, alpha: 1)
//        navigationItem.title = ""
//        
//        // Style quick action cards
//        styleQuickActionCards()
//    }
//    
//    private func styleQuickActionCards() {
//        // Apply any additional styling if needed
//        // The card colors and icons are already set in storyboard
//    }
//    
//    // MARK: - Data Loading
//    
//    private func loadData() {
//        // Get current user and author
//        guard let currentUser = UserDataModel.shared.getCurrentUser() else {

//            return
//        }
//        
//        guard let author = AuthorDataModel.shared.getAuthor(for: currentUser.id) else {

//            return
//        }
//        
//        self.author = author
//        
//        // Load dashboard data
//        loadHeaderData()
//        loadContinueWorkingData()
//        loadRecentActivityData()
//    }
//
//    private func presentIdentityVerificationIfNeeded() {
//        guard !hasPresentedIdentityVerification else { return }
//        guard let currentUser = UserDataModel.shared.getCurrentUser() else { return }
//        guard currentUser.role == .author else { return }
//        guard !currentUser.hasCompletedAuthorVerification else { return }
//
//        hasPresentedIdentityVerification = true
//
//        let storyboard = UIStoryboard(name: "AuthorHome", bundle: nil)
//        guard let identityVC = storyboard.instantiateViewController(
//            withIdentifier: "IdentityVerificationViewController"
//        ) as? IdentityVerificationViewController else {
//            hasPresentedIdentityVerification = false
//            return
//        }
//
//        identityVC.dataStorage = AuthorDataModel.shared
//        identityVC.shouldDismissAfterIdentityCapture = true
//        let navController = UINavigationController(rootViewController: identityVC)
//        navController.modalPresentationStyle = .fullScreen
//
//        present(navController, animated: true)
//    }
//    
//    private func loadHeaderData() {
//        guard let author = author else { return }
//        
//        profileNameLabel?.text = author.penName
//        let genreText = author.genres.first?.rawValue ?? "Author"
//        profileSubtitleLabel?.text = genreText + " Author"
//        ratingLabel?.text = String(format: "%.1f", author.rating)
//        booksCountLabel?.text = "\(author.books.count) Books"
//        
//        // Update drafts count dynamically
//        let draftCount = author.books.filter { $0.status == .draft }.count
//        draftsSubtitleLabel?.text = "\(draftCount) in progress"
//    }
//    
//    private func loadContinueWorkingData() {
//        guard let author = author else { return }
//        
//        // Get books that are in progress (not published)
//        let booksInProgress = author.books
//            .filter { $0.status != .published }
//            .sorted { $0.updatedAt > $1.updatedAt }  // Most recent first
//            .prefix(3)  // Show top 3
//        
//        // Clear existing cards
//        continueWorkingListStack?.arrangedSubviews.forEach {
//            continueWorkingListStack?.removeArrangedSubview($0)
//            $0.removeFromSuperview()
//        }
//        
//        // Add new cards
//        for book in booksInProgress {
//            let cardView = createBookCard(for: book)
//            continueWorkingListStack?.addArrangedSubview(cardView)
//            
//            // Set card height
//            cardView.heightAnchor.constraint(equalToConstant: 96).isActive = true
//        }
//        
//        // Hide section if no books in progress
//        continueWorkingSectionStack?.isHidden = booksInProgress.isEmpty
//    }
//    
//    // MARK: - Create Book Card
//    
//    private func createBookCard(for book: Book) -> UIView {
//        // Container card view
//        let cardView = UIView()
//        cardView.translatesAutoresizingMaskIntoConstraints = false
//        cardView.backgroundColor = UIColor(red: 30/255, green: 38/255, blue: 44/255, alpha: 1)
//        cardView.layer.cornerRadius = 16
//        cardView.layer.masksToBounds = true
//        
//        // Main horizontal stack
//        let mainStack = UIStackView()
//        mainStack.translatesAutoresizingMaskIntoConstraints = false
//        mainStack.axis = .horizontal
//        mainStack.alignment = .center
//        mainStack.distribution = .fill
//        mainStack.spacing = 12
//        cardView.addSubview(mainStack)
//        
//        // Cover image
//        let coverImageView = UIImageView()
//        coverImageView.translatesAutoresizingMaskIntoConstraints = false
//        coverImageView.image = UIImage(systemName: "book.fill")
//        coverImageView.tintColor = getColorForBook(book)
//        coverImageView.contentMode = .scaleAspectFit
//        coverImageView.layer.cornerRadius = 8
//        coverImageView.layer.masksToBounds = true
//        
//        // Text vertical stack
//        let textStack = UIStackView()
//        textStack.axis = .vertical
//        textStack.alignment = .leading
//        textStack.distribution = .fill
//        textStack.spacing = 6
//        
//        // Title label
//        let titleLabel = UILabel()
//        titleLabel.text = book.title
//        titleLabel.font = UIFont.systemFont(ofSize: 16, weight: .semibold)
//        titleLabel.textColor = .white
//        titleLabel.numberOfLines = 1
//        
//        // Subtitle label
//        let subtitleLabel = UILabel()
//        let statusText = getStatusText(for: book)
//        let chapterCount = book.chapters.count
//        subtitleLabel.text = "Chapter \(chapterCount) • \(statusText)"
//        subtitleLabel.font = UIFont.systemFont(ofSize: 13, weight: .regular)
//        subtitleLabel.textColor = UIColor(red: 156/255, green: 163/255, blue: 175/255, alpha: 1)
//        subtitleLabel.numberOfLines = 1
//        
//        // Progress row stack
//        let progressStack = UIStackView()
//        progressStack.axis = .horizontal
//        progressStack.alignment = .center
//        progressStack.distribution = .fill
//        progressStack.spacing = 8
//        
//        // Progress bar
//        let progressView = UIProgressView()
//        progressView.progress = Float(book.progress)
//        progressView.progressTintColor = UIColor(red: 0/255, green: 183/255, blue: 147/255, alpha: 1)
//        progressView.trackTintColor = UIColor(red: 50/255, green: 58/255, blue: 64/255, alpha: 1)
//        progressView.translatesAutoresizingMaskIntoConstraints = false
//        
//        // Progress label
//        let progressLabel = UILabel()
//        progressLabel.text = "\(Int(book.progress * 100))%"
//        progressLabel.font = UIFont.systemFont(ofSize: 13, weight: .regular)
//        progressLabel.textColor = .white
//        progressLabel.textAlignment = .right
//        progressLabel.translatesAutoresizingMaskIntoConstraints = false
//        
//        // Action button
//        let actionButton = UIButton(type: .system)
//        actionButton.translatesAutoresizingMaskIntoConstraints = false
//        let buttonIcon = getButtonIcon(for: book)
//        actionButton.setImage(UIImage(systemName: buttonIcon), for: .normal)
//        actionButton.tintColor = UIColor(red: 0/255, green: 183/255, blue: 147/255, alpha: 1)
//        actionButton.addTarget(self, action: #selector(bookCardActionTapped(_:)), for: .touchUpInside)
//        actionButton.tag = book.id.hashValue
//        
//        // Assemble progress stack
//        progressStack.addArrangedSubview(progressView)
//        progressStack.addArrangedSubview(progressLabel)
//        
//        // Assemble text stack
//        textStack.addArrangedSubview(titleLabel)
//        textStack.addArrangedSubview(subtitleLabel)
//        textStack.addArrangedSubview(progressStack)
//        
//        // Assemble main stack
//        mainStack.addArrangedSubview(coverImageView)
//        mainStack.addArrangedSubview(textStack)
//        mainStack.addArrangedSubview(actionButton)
//        
//        // Constraints
//        NSLayoutConstraint.activate([
//            mainStack.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 16),
//            mainStack.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 16),
//            mainStack.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -16),
//            mainStack.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -16),
//            
//            coverImageView.widthAnchor.constraint(equalToConstant: 64),
//            coverImageView.heightAnchor.constraint(equalToConstant: 64),
//            
//            progressView.heightAnchor.constraint(equalToConstant: 6),
//            
//            progressLabel.widthAnchor.constraint(equalToConstant: 40),
//            
//            actionButton.widthAnchor.constraint(equalToConstant: 44),
//            actionButton.heightAnchor.constraint(equalToConstant: 44)
//        ])
//        
//        return cardView
//    }
//    
//    // MARK: - Helper Methods for Book Cards
//    
//    private func getStatusText(for book: Book) -> String {
//        switch book.status {
//        case .pendingApproval:
//            return "Pending admin approval"
//        case .draft:
//            if book.chapters.isEmpty {
//                return "Planning phase"
//            } else {
//                return "Draft review"
//            }
//        case .inReview:
//            return "In review"
//        case .ready:
//            return "Ready to publish"
//        case .published:
//            return "Published"
//        case .processing:
//            return "Recording in progress"
//        }
//    }
//    
//    private func getButtonIcon(for book: Book) -> String {
//        switch book.status {
//        case .pendingApproval:
//            return "clock.fill"
//        case .draft:
//            return "pencil.circle.fill"  // Edit icon
//        case .inReview:
//            return "eye.circle.fill"  // Review icon
//        case .ready:
//            return "checkmark.circle.fill"  // Ready icon
//        case .published:
//            return "play.circle.fill"  // Play icon
//        case .processing:
//            return "pause.circle.fill"  // Pause icon
//        }
//    }
//    
//    private func getColorForBook(_ book: Book) -> UIColor {
//        switch book.status {
//        case .processing:
//            return UIColor(red: 0/255, green: 183/255, blue: 147/255, alpha: 1)  // Teal
//        case .pendingApproval:
//            return UIColor(red: 251/255, green: 146/255, blue: 60/255, alpha: 1)  // Orange
//        case .draft:
//            return UIColor(red: 168/255, green: 85/255, blue: 247/255, alpha: 1)  // Purple
//        case .inReview:
//            return UIColor(red: 251/255, green: 146/255, blue: 60/255, alpha: 1)  // Orange
//        default:
//            return .systemGray
//        }
//    }
//    
//    @objc private func bookCardActionTapped(_ sender: UIButton) {
//        guard let author = author else { return }
//        
//        // Find the book by tag (hash value)
//        if let book = author.books.first(where: { $0.id.hashValue == sender.tag }) {

//            // TODO: Navigate to book detail or editor
//        }
//    }
//    
//    private func loadRecentActivityData() {
//        guard let author = author else { return }
//        
//        // Get recent activities (limit to 5)
//        let recentActivities = author.recentActivities
//            .sorted { $0.timestamp > $1.timestamp }
//            .prefix(5)
//        
//        // Clear existing rows
//        recentActivityListStack?.arrangedSubviews.forEach {
//            recentActivityListStack?.removeArrangedSubview($0)
//            $0.removeFromSuperview()
//        }
//        
//        // Add new activity rows
//        for activity in recentActivities {
//            let activityRow = createActivityRow(for: activity)
//            recentActivityListStack?.addArrangedSubview(activityRow)
//            
//            // Set row height
//            activityRow.heightAnchor.constraint(equalToConstant: 64).isActive = true
//        }
//        
//        // Hide section if no activities
//        recentActivitySectionStack?.isHidden = recentActivities.isEmpty
//    }
//    
//    // MARK: - Create Activity Row
//    
//    private func createActivityRow(for activity: AuthorRecentActivity) -> UIView {
//        // Container view
//        let rowView = UIView()
//        rowView.translatesAutoresizingMaskIntoConstraints = false
//        rowView.backgroundColor = UIColor(red: 30/255, green: 38/255, blue: 44/255, alpha: 1)
//        rowView.layer.cornerRadius = 12
//        rowView.layer.masksToBounds = true
//        
//        // Main horizontal stack
//        let mainStack = UIStackView()
//        mainStack.translatesAutoresizingMaskIntoConstraints = false
//        mainStack.axis = .horizontal
//        mainStack.alignment = .center
//        mainStack.distribution = .fill
//        mainStack.spacing = 12
//        rowView.addSubview(mainStack)
//        
//        // Icon container
//        let iconContainer = UIView()
//        iconContainer.translatesAutoresizingMaskIntoConstraints = false
//        iconContainer.backgroundColor = getActivityIconColor(for: activity.type)
//        iconContainer.layer.cornerRadius = 20
//        iconContainer.layer.masksToBounds = true
//        
//        // Icon image
//        let iconImageView = UIImageView()
//        iconImageView.translatesAutoresizingMaskIntoConstraints = false
//        iconImageView.image = UIImage(systemName: getActivityIcon(for: activity.type))
//        iconImageView.tintColor = .white
//        iconImageView.contentMode = .scaleAspectFit
//        iconContainer.addSubview(iconImageView)
//        
//        // Text vertical stack
//        let textStack = UIStackView()
//        textStack.axis = .vertical
//        textStack.alignment = .leading
//        textStack.distribution = .fill
//        textStack.spacing = 2
//        
//        // Title label
//        let titleLabel = UILabel()
//        titleLabel.text = activity.title
//        titleLabel.font = UIFont.systemFont(ofSize: 15, weight: .medium)
//        titleLabel.textColor = .white
//        titleLabel.numberOfLines = 1
//        
//        // Subtitle label
//        let subtitleLabel = UILabel()
//        let timeAgo = getTimeAgoString(from: activity.timestamp)
//        subtitleLabel.text = "\(activity.description) • \(timeAgo)"
//        subtitleLabel.font = UIFont.systemFont(ofSize: 13, weight: .regular)
//        subtitleLabel.textColor = UIColor(red: 156/255, green: 163/255, blue: 175/255, alpha: 1)
//        subtitleLabel.numberOfLines = 1
//        
//        // Assemble text stack
//        textStack.addArrangedSubview(titleLabel)
//        textStack.addArrangedSubview(subtitleLabel)
//        
//        // Assemble main stack
//        mainStack.addArrangedSubview(iconContainer)
//        mainStack.addArrangedSubview(textStack)
//        
//        // Constraints
//        NSLayoutConstraint.activate([
//            mainStack.topAnchor.constraint(equalTo: rowView.topAnchor, constant: 12),
//            mainStack.leadingAnchor.constraint(equalTo: rowView.leadingAnchor, constant: 16),
//            mainStack.trailingAnchor.constraint(equalTo: rowView.trailingAnchor, constant: -16),
//            mainStack.bottomAnchor.constraint(equalTo: rowView.bottomAnchor, constant: -12),
//            
//            iconContainer.widthAnchor.constraint(equalToConstant: 40),
//            iconContainer.heightAnchor.constraint(equalToConstant: 40),
//            
//            iconImageView.centerXAnchor.constraint(equalTo: iconContainer.centerXAnchor),
//            iconImageView.centerYAnchor.constraint(equalTo: iconContainer.centerYAnchor),
//            iconImageView.widthAnchor.constraint(equalToConstant: 20),
//            iconImageView.heightAnchor.constraint(equalToConstant: 20)
//        ])
//        
//        return rowView
//    }
//    
//    // MARK: - Helper Methods for Activity Rows
//    
//    private func getActivityIcon(for type: AuthorActivityType) -> String {
//        switch type {
//        case .bookPublished:
//            return "checkmark.circle.fill"
//        case .reviewReceived:
//            return "star.fill"
//        case .followerGained:
//            return "person.2.fill"
//        case .recordingCompleted:
//            return "mic.circle.fill"
//        case .milestoneReached:
//            return "flag.fill"
//        case .chapterCompleted:
//            return "doc.text.fill"
//        case .draftSaved:
//            return "square.and.arrow.down.fill"
//        case .authorApproved:
//            return "checkmark.seal.fill"
//        case .audiobookGenerated:
//            return "waveform"
//        case .bookUploaded:
//            return "icloud.and.arrow.up.fill"
//        case .authorRejected:
//            return "xmark.seal.fill"
//        case .verificationPending:
//            return "clock.badge.questionmark"
//        }
//    }
//    
//    private func getActivityIconColor(for type: AuthorActivityType) -> UIColor {
//        switch type {
//        case .bookPublished, .milestoneReached, .authorApproved:
//            return UIColor(red: 0/255, green: 183/255, blue: 147/255, alpha: 1)  // Teal
//        case .reviewReceived:
//            return UIColor(red: 251/255, green: 191/255, blue: 36/255, alpha: 1)  // Yellow
//        case .followerGained, .bookUploaded:
//            return UIColor(red: 168/255, green: 85/255, blue: 247/255, alpha: 1)  // Purple
//        case .recordingCompleted, .chapterCompleted, .audiobookGenerated:
//            return UIColor(red: 59/255, green: 130/255, blue: 246/255, alpha: 1)  // Blue
//        case .draftSaved:
//            return UIColor(red: 156/255, green: 163/255, blue: 175/255, alpha: 1)  // Gray
//        case .authorRejected:
//            return UIColor(red: 239/255, green: 68/255, blue: 68/255, alpha: 1)  // Red
//        case .verificationPending:
//            return UIColor(red: 251/255, green: 191/255, blue: 36/255, alpha: 1)  // Yellow
//        }
//    }
//    
//    private func getTimeAgoString(from date: Date) -> String {
//        let calendar = Calendar.current
//        let now = Date()
//        let components = calendar.dateComponents([.minute, .hour, .day], from: date, to: now)
//        
//        if let days = components.day, days > 0 {
//            return days == 1 ? "1 day ago" : "\(days) days ago"
//        } else if let hours = components.hour, hours > 0 {
//            return hours == 1 ? "1 hour ago" : "\(hours) hours ago"
//        } else if let minutes = components.minute, minutes > 0 {
//            return minutes == 1 ? "1 minute ago" : "\(minutes) minutes ago"
//        } else {
//            return "Just now"
//        }
//    }
//    
//    // MARK: - Actions
//    
//    @IBAction func settingsButtonTapped(_ sender: UIButton) {

//    }
//    
//    @IBAction func newBookCardTapped(_ sender: UIButton) {

//        let storyboard = UIStoryboard(name: "AuthorHome", bundle: nil)
//        guard let bookOwnershipVC = storyboard.instantiateViewController(
//            withIdentifier: "BookOwnershipViewController"
//        ) as? BookOwnershipViewController else {
//            return
//        }
//        navigationController?.pushViewController(bookOwnershipVC, animated: true)
//    }
//    
//    @IBAction func recordCardTapped(_ sender: UIButton) {

//    }
//    
//    
//    @IBAction func draftsCardTapped(_ sender: UIButton) {

//    }
//    
//    
//    @IBAction func myBooksCardTapped(_ sender: UIButton) {

//    }
//    
////    @IBAction func newBookCardTapped(_ sender: UITapGestureRecognizer) {

////        showCreateBookAlert()
////    }
//    
////    @IBAction func recordCardTapped(_ sender: UITapGestureRecognizer) {

////    }
//    
////    @IBAction func draftsCardTapped(_ sender: UITapGestureRecognizer) {

////        // Navigate to drafts
////    }
//    
////    @IBAction func myBooksCardTapped(_ sender: UITapGestureRecognizer) {

////    }
//    
//    @IBAction func viewAllButtonTapped(_ sender: UIButton) {

//    }
//    
//    // MARK: - Create Book Alert
//    
//    private func showCreateBookAlert() {
//        let isApprovalPending = author?.verificationStatus == .adminReviewPending
//            || (author?.books.contains(where: { $0.awaitingVerification }) ?? false)
//
//        let alert = UIAlertController(
//            title: isApprovalPending ? "Admin Approval Pending" : "Create New Book",
//            message: isApprovalPending
//                ? "Your first book verification is under review. You can keep saving drafts, but generation stays locked until approval."
//                : "Enter your book details",
//            preferredStyle: .alert
//        )
//        
//        alert.addTextField { textField in
//            textField.placeholder = "Book Title"
//        }
//        
//        alert.addTextField { textField in
//            textField.placeholder = "Description"
//        }
//        
//        let createAction = UIAlertAction(title: isApprovalPending ? "Save Draft" : "Create", style: .default) { [weak self] _ in
//            guard let title = alert.textFields?[0].text, !title.isEmpty,
//                  let description = alert.textFields?[1].text, !description.isEmpty else {
//                return
//            }
//            
//            self?.createNewBook(title: title, description: description, genre: .fiction)
//        }
//        
//        let cancelAction = UIAlertAction(title: "Cancel", style: .cancel)
//        
//        alert.addAction(createAction)
//        alert.addAction(cancelAction)
//        
//        present(alert, animated: true)
//    }
//    
//    private func createNewBook(title: String, description: String, genre: AuthorGenre) {
//        guard let currentUser = UserDataModel.shared.getCurrentUser() else {

//            return
//        }
//        
//        var author: Author
//        if let existingAuthor = AuthorDataModel.shared.getAuthor(for: currentUser.id) {
//            author = existingAuthor
//        } else {
//            author = Author(userId: currentUser.id, penName: currentUser.fullName, bio: nil, genres: [genre])
//            AuthorDataModel.shared.createAuthor(author)
//        }
//        
//        var newBook = Book(
//            authorId: author.id,
//            title: title,
//            description: description,
//            genre: genre,
//            status: .draft
//        )
//
//        if author.verificationStatus == .adminReviewPending {
//            newBook.status = .pendingApproval
//            newBook.awaitingVerification = true
//        }
//        
//        let success = AuthorDataModel.shared.addBook(newBook, to: author.id)
//        
//        if success {

//            
//            // Reload data to show new book
//            loadData()
//            
//            // Show success message
//            let successAlert = UIAlertController(
//                title: "Success!",
//                message: "Your book '\(title)' has been created.",
//                preferredStyle: .alert
//            )
//            successAlert.addAction(UIAlertAction(title: "OK", style: .default))
//            present(successAlert, animated: true)
//        } else {

//        }
//    }
//}
