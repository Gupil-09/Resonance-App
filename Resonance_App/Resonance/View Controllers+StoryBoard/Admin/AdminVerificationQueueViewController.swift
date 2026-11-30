//
//  AdminVerificationQueueViewController.swift
//  Resonance
//
//  Manage Authors queue screen (search + segmented filtering + status cards).
//

import UIKit

final class AdminVerificationQueueViewController: UITableViewController {

    // MARK: - State

    private enum FilterMode: Int {
        case all = 0
        case pending = 1
        case approved = 2
        case rejected = 3
    }

    private var allRequests: [VerificationRequest] = []
    private var filteredRequests: [VerificationRequest] = []
    private var searchQuery: String = ""
    private var currentFilter: FilterMode = .all
    private let loadStateView = BackendLoadStateView()

    // MARK: - Header UI

    private let headerContainer = UIView()
    private let titleLabel = UILabel()
    private let searchContainer = UIView()
    private let searchIconView = UIImageView(image: UIImage(systemName: "magnifyingglass"))
    private let searchField = UITextField()
    private let segmentedControl = UISegmentedControl(items: ["All Users", "Pending", "Approved", "Rejected"])

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        loadStateView.install(in: view)
        loadVerificationRequests()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(focusPendingFilter),
            name: .adminQueueFocusPending,
            object: nil
        )
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleVerificationDecisionMade),
            name: .adminVerificationDecisionMade,
            object: nil
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        loadVerificationRequests()
        styleTabBar()
    }

    // MARK: - UI Setup

    private func setupUI() {
        title = nil
        tableView.backgroundColor = UIColor(red: 0.051, green: 0.067, blue: 0.090, alpha: 1.0)
        tableView.separatorStyle = .none
        tableView.showsVerticalScrollIndicator = false
        tableView.contentInset = UIEdgeInsets(top: 0, left: 0, bottom: 110, right: 0)
        tableView.register(AdminAuthorRequestCell.self, forCellReuseIdentifier: AdminAuthorRequestCell.reuseIdentifier)
        // Keep rows stable to avoid collapsed/overlapping rendering on reuse.
        tableView.rowHeight = 104
        tableView.estimatedRowHeight = 104

        configureHeaderView()

        let refreshControl = UIRefreshControl()
        refreshControl.tintColor = UIColor(red: 0.0, green: 0.82, blue: 0.66, alpha: 1.0)
        refreshControl.addTarget(self, action: #selector(refreshData), for: .valueChanged)
        self.refreshControl = refreshControl
    }

    private func configureHeaderView() {
        let headerHeight: CGFloat = 238
        headerContainer.frame = CGRect(x: 0, y: 0, width: view.bounds.width, height: headerHeight)
        headerContainer.backgroundColor = UIColor(red: 0.051, green: 0.067, blue: 0.090, alpha: 1.0)

        titleLabel.text = "Manage Authors"
        titleLabel.font = UIFont.systemFont(ofSize: 48, weight: .bold)
        titleLabel.textColor = .white
        titleLabel.numberOfLines = 1
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.65
        titleLabel.lineBreakMode = .byClipping
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        headerContainer.addSubview(titleLabel)

        searchContainer.backgroundColor = UIColor(red: 0.20, green: 0.24, blue: 0.32, alpha: 1.0)
        searchContainer.layer.cornerRadius = 18
        searchContainer.translatesAutoresizingMaskIntoConstraints = false
        headerContainer.addSubview(searchContainer)

        searchIconView.tintColor = UIColor(white: 0.63, alpha: 1.0)
        searchIconView.translatesAutoresizingMaskIntoConstraints = false
        searchContainer.addSubview(searchIconView)

        searchField.placeholder = "Search"
        searchField.textColor = .white
        searchField.tintColor = .white
        searchField.font = UIFont.systemFont(ofSize: 17, weight: .medium)
        searchField.clearButtonMode = .whileEditing
        searchField.attributedPlaceholder = NSAttributedString(
            string: "Search",
            attributes: [.foregroundColor: UIColor(white: 0.63, alpha: 1.0)]
        )
        searchField.addTarget(self, action: #selector(searchFieldChanged), for: .editingChanged)
        searchField.translatesAutoresizingMaskIntoConstraints = false
        searchContainer.addSubview(searchField)

        segmentedControl.selectedSegmentIndex = FilterMode.all.rawValue
        segmentedControl.backgroundColor = UIColor(red: 0.27, green: 0.30, blue: 0.38, alpha: 1.0)
        segmentedControl.selectedSegmentTintColor = UIColor(red: 0.0, green: 0.82, blue: 0.66, alpha: 1.0)
        segmentedControl.setTitleTextAttributes([.foregroundColor: UIColor(white: 0.63, alpha: 1.0)], for: .normal)
        segmentedControl.setTitleTextAttributes([.foregroundColor: UIColor.white], for: .selected)
        segmentedControl.addTarget(self, action: #selector(filterChanged), for: .valueChanged)
        segmentedControl.translatesAutoresizingMaskIntoConstraints = false
        headerContainer.addSubview(segmentedControl)

        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: headerContainer.topAnchor, constant: 10),
            titleLabel.leadingAnchor.constraint(equalTo: headerContainer.leadingAnchor, constant: 20),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: headerContainer.trailingAnchor, constant: -20),

            searchContainer.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 20),
            searchContainer.leadingAnchor.constraint(equalTo: headerContainer.leadingAnchor, constant: 20),
            searchContainer.trailingAnchor.constraint(equalTo: headerContainer.trailingAnchor, constant: -20),
            searchContainer.heightAnchor.constraint(equalToConstant: 60),

            searchIconView.leadingAnchor.constraint(equalTo: searchContainer.leadingAnchor, constant: 16),
            searchIconView.centerYAnchor.constraint(equalTo: searchContainer.centerYAnchor),
            searchIconView.widthAnchor.constraint(equalToConstant: 22),
            searchIconView.heightAnchor.constraint(equalToConstant: 22),

            searchField.leadingAnchor.constraint(equalTo: searchIconView.trailingAnchor, constant: 10),
            searchField.trailingAnchor.constraint(equalTo: searchContainer.trailingAnchor, constant: -14),
            searchField.topAnchor.constraint(equalTo: searchContainer.topAnchor),
            searchField.bottomAnchor.constraint(equalTo: searchContainer.bottomAnchor),

            segmentedControl.topAnchor.constraint(equalTo: searchContainer.bottomAnchor, constant: 18),
            segmentedControl.leadingAnchor.constraint(equalTo: headerContainer.leadingAnchor, constant: 20),
            segmentedControl.trailingAnchor.constraint(equalTo: headerContainer.trailingAnchor, constant: -20),
            segmentedControl.heightAnchor.constraint(equalToConstant: 52)
        ])

        tableView.tableHeaderView = headerContainer
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard let header = tableView.tableHeaderView else { return }
        if abs(header.frame.width - tableView.bounds.width) > .ulpOfOne {
            var frame = header.frame
            frame.size.width = tableView.bounds.width
            header.frame = frame
            tableView.tableHeaderView = header
        }
    }

    private func styleTabBar() {
        guard let tabBar = tabBarController?.tabBar else { return }
        tabBar.tintColor = UIColor(red: 0.0, green: 0.82, blue: 0.66, alpha: 1.0)
        tabBar.unselectedItemTintColor = UIColor(white: 0.85, alpha: 0.9)

        let appearance = UITabBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = UIColor(red: 0.12, green: 0.16, blue: 0.22, alpha: 0.92)
        appearance.stackedLayoutAppearance.selected.iconColor = tabBar.tintColor
        appearance.stackedLayoutAppearance.selected.titleTextAttributes = [.foregroundColor: tabBar.tintColor ?? UIColor.systemTeal]
        appearance.stackedLayoutAppearance.normal.iconColor = tabBar.unselectedItemTintColor
        appearance.stackedLayoutAppearance.normal.titleTextAttributes = [.foregroundColor: tabBar.unselectedItemTintColor ?? UIColor.lightGray]

        tabBar.standardAppearance = appearance
        tabBar.scrollEdgeAppearance = appearance
        tabBar.layer.cornerRadius = 30
        tabBar.layer.masksToBounds = true
    }

    // MARK: - Data

    private func loadVerificationRequests() {
        if allRequests.isEmpty {
            loadStateView.showLoading(message: "Loading verification queue...")
        }

        Task {
            do {
                let fetched = try await AdminDataModel.shared.getVerificationRequestsAsync()
                await MainActor.run {
                    self.allRequests = fetched.sorted { $0.submissionDate > $1.submissionDate }
                    self.applyFilters()
                    self.refreshControl?.endRefreshing()
                    self.loadStateView.hide()
                }
            } catch {
                await MainActor.run {
                    self.allRequests = AdminDataModel.shared.getVerificationRequests().sorted { $0.submissionDate > $1.submissionDate }
                    self.applyFilters()
                    self.refreshControl?.endRefreshing()
                    if self.allRequests.isEmpty {
                        self.loadStateView.showNetworkError(
                            message: "Network error. Please check your connection and retry."
                        ) { [weak self] in
                            self?.loadVerificationRequests()
                        }
                    } else {
                        self.loadStateView.hide()
                    }
                }
            }
        }
    }

    private func applyFilters() {
        // 1) Collapse to latest request per author across *all* statuses so an older
        //    pending row doesn't override a newer rejected/approved one.
        let latestPerAuthor = latestRequestPerAuthor(from: allRequests)

        // 2) Apply filter to that collapsed list.
        let byStatus: [VerificationRequest] = latestPerAuthor.filter { request in
            switch currentFilter {
            case .all:
                return true
            case .pending:
                return isPending(request.verificationStatus)
            case .approved:
                return isApproved(request.verificationStatus)
            case .rejected:
                return request.verificationStatus == .rejected
            }
        }

        // 3) Apply search.
        let normalizedQuery = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if normalizedQuery.isEmpty {
            filteredRequests = byStatus
        } else {
            filteredRequests = byStatus.filter { request in
                request.authorName.lowercased().contains(normalizedQuery)
                    || request.email.lowercased().contains(normalizedQuery)
            }
        }

        tableView.reloadData()
        updateEmptyStateIfNeeded()
    }

    private func latestRequestPerAuthor(from requests: [VerificationRequest]) -> [VerificationRequest] {
        var latestByAuthor: [UUID: VerificationRequest] = [:]

        for request in requests {
            if let existing = latestByAuthor[request.authorId] {
                if request.submissionDate > existing.submissionDate {
                    latestByAuthor[request.authorId] = request
                }
            } else {
                latestByAuthor[request.authorId] = request
            }
        }

        return Array(latestByAuthor.values).sorted { $0.submissionDate > $1.submissionDate }
    }

    private func updateEmptyStateIfNeeded() {
        guard filteredRequests.isEmpty else {
            tableView.backgroundView = nil
            return
        }

        let emptyLabel = UILabel()
        switch currentFilter {
        case .all:
            emptyLabel.text = "No authors found"
        case .pending:
            emptyLabel.text = "No pending applications"
        case .approved:
            emptyLabel.text = "No approved applications"
        case .rejected:
            emptyLabel.text = "No rejected applications"
        }
        emptyLabel.textColor = UIColor(white: 0.65, alpha: 1.0)
        emptyLabel.font = UIFont.systemFont(ofSize: 18, weight: .semibold)
        emptyLabel.textAlignment = .center
        tableView.backgroundView = emptyLabel
    }

    private func isPending(_ status: AuthorVerificationStatus) -> Bool {
        switch status {
        case .documentsSubmitted, .aiAnalysisPending, .aiAnalysisCompleted, .adminReviewPending:
            return true
        default:
            return false
        }
    }

    private func isApproved(_ status: AuthorVerificationStatus) -> Bool {
        status == .verified || status == .adminReviewCompleted
    }

    private func displayStatus(for status: AuthorVerificationStatus) -> AdminAuthorRequestCell.DisplayStatus {
        if isPending(status) { return .pending }
        if isApproved(status) { return .approved }
        if status == .rejected { return .rejected }
        return .pending
    }

    // MARK: - Actions

    @objc private func filterChanged(_ sender: UISegmentedControl) {
        currentFilter = FilterMode(rawValue: sender.selectedSegmentIndex) ?? .all
        applyFilters()
    }

    @objc private func searchFieldChanged(_ sender: UITextField) {
        searchQuery = sender.text ?? ""
        applyFilters()
    }

    @objc private func refreshData() {
        loadVerificationRequests()
    }
    
    @objc private func handleVerificationDecisionMade() {
        // Reload the queue when admin makes a decision (approve/reject)
        loadVerificationRequests()
    }

    @objc private func focusPendingFilter() {
        segmentedControl.selectedSegmentIndex = FilterMode.pending.rawValue
        currentFilter = .pending
        applyFilters()
    }

    func applyPendingPresetFromDashboard() {
        focusPendingFilter()
    }

    // MARK: - Table DataSource

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        filteredRequests.count
    }

    override func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        104
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(
            withIdentifier: AdminAuthorRequestCell.reuseIdentifier,
            for: indexPath
        ) as? AdminAuthorRequestCell else {
            return UITableViewCell()
        }

        let request = filteredRequests[indexPath.row]
        cell.configure(
            name: request.authorName,
            email: request.email,
            status: displayStatus(for: request.verificationStatus)
        )
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        showReviewDetail(for: filteredRequests[indexPath.row])
    }

    // MARK: - Navigation

    private func showReviewDetail(for request: VerificationRequest) {
        performSegue(withIdentifier: "showReviewDetail", sender: request)
    }

    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        if segue.identifier == "showReviewDetail",
           let detailVC = segue.destination as? AdminReviewDetailViewController,
           let request = sender as? VerificationRequest {
            detailVC.verificationRequest = request
        }
    }
}

// MARK: - Cell

private final class AdminAuthorRequestCell: UITableViewCell {
    static let reuseIdentifier = "AdminAuthorRequestCell"

    enum DisplayStatus {
        case pending
        case approved
        case rejected

        var title: String {
            switch self {
            case .pending: return "Pending"
            case .approved: return "Approved"
            case .rejected: return "Rejected"
            }
        }

        var textColor: UIColor {
            switch self {
            case .pending: return UIColor(red: 1.0, green: 0.69, blue: 0.05, alpha: 1.0)
            case .approved: return UIColor(red: 0.0, green: 0.82, blue: 0.66, alpha: 1.0)
            case .rejected: return UIColor(red: 1.0, green: 0.35, blue: 0.35, alpha: 1.0)
            }
        }

        var backgroundColor: UIColor {
            switch self {
            case .pending: return UIColor(red: 0.33, green: 0.23, blue: 0.02, alpha: 1.0)
            case .approved: return UIColor(red: 0.0, green: 0.30, blue: 0.24, alpha: 1.0)
            case .rejected: return UIColor(red: 0.35, green: 0.08, blue: 0.10, alpha: 1.0)
            }
        }

        var icon: String {
            switch self {
            case .pending: return "clock.fill"
            case .approved: return "checkmark.circle.fill"
            case .rejected: return "xmark.circle.fill"
            }
        }
    }

    private let cardView = UIView()
    private let avatarView = UIView()
    private let avatarLabel = UILabel()
    private let nameLabel = UILabel()
    private let emailLabel = UILabel()
    private let statusPill = UIView()
    private let statusIcon = UIImageView()
    private let statusLabel = UILabel()
    private let chevron = UIImageView(image: UIImage(systemName: "chevron.right"))

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        backgroundColor = UIColor(red: 0.051, green: 0.067, blue: 0.090, alpha: 1.0)
        contentView.backgroundColor = backgroundColor
        contentView.clipsToBounds = true
        selectionStyle = .none

        cardView.backgroundColor = UIColor(red: 0.15, green: 0.18, blue: 0.24, alpha: 1.0)
        cardView.layer.cornerRadius = 16
        cardView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(cardView)

        avatarView.backgroundColor = UIColor(red: 0.0, green: 0.82, blue: 0.66, alpha: 1.0)
        avatarView.layer.cornerRadius = 22
        avatarView.translatesAutoresizingMaskIntoConstraints = false
        cardView.addSubview(avatarView)

        avatarLabel.font = UIFont.systemFont(ofSize: 22, weight: .bold)
        avatarLabel.textColor = .white
        avatarLabel.textAlignment = .center
        avatarLabel.translatesAutoresizingMaskIntoConstraints = false
        avatarView.addSubview(avatarLabel)

        nameLabel.font = UIFont.systemFont(ofSize: 19, weight: .bold)
        nameLabel.textColor = .white
        nameLabel.numberOfLines = 1

        emailLabel.font = UIFont.systemFont(ofSize: 16, weight: .medium)
        emailLabel.textColor = UIColor(white: 0.64, alpha: 1.0)
        emailLabel.numberOfLines = 1

        statusPill.layer.cornerRadius = 18
        statusPill.clipsToBounds = true
        statusPill.translatesAutoresizingMaskIntoConstraints = false

        statusIcon.translatesAutoresizingMaskIntoConstraints = false
        statusPill.addSubview(statusIcon)

        statusLabel.font = UIFont.systemFont(ofSize: 15, weight: .semibold)
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        statusPill.addSubview(statusLabel)

        chevron.tintColor = UIColor(white: 0.62, alpha: 1.0)
        chevron.translatesAutoresizingMaskIntoConstraints = false
        cardView.addSubview(chevron)

        let textStack = UIStackView(arrangedSubviews: [nameLabel, emailLabel])
        textStack.axis = .vertical
        textStack.spacing = 6
        textStack.translatesAutoresizingMaskIntoConstraints = false
        cardView.addSubview(textStack)
        cardView.addSubview(statusPill)

        NSLayoutConstraint.activate([
            cardView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 6),
            cardView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            cardView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            cardView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -6),
            cardView.heightAnchor.constraint(greaterThanOrEqualToConstant: 92),

            avatarView.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 16),
            avatarView.centerYAnchor.constraint(equalTo: cardView.centerYAnchor),
            avatarView.widthAnchor.constraint(equalToConstant: 44),
            avatarView.heightAnchor.constraint(equalToConstant: 44),

            avatarLabel.centerXAnchor.constraint(equalTo: avatarView.centerXAnchor),
            avatarLabel.centerYAnchor.constraint(equalTo: avatarView.centerYAnchor),

            textStack.leadingAnchor.constraint(equalTo: avatarView.trailingAnchor, constant: 12),
            textStack.centerYAnchor.constraint(equalTo: cardView.centerYAnchor),
            textStack.trailingAnchor.constraint(lessThanOrEqualTo: statusPill.leadingAnchor, constant: -12),
            textStack.topAnchor.constraint(greaterThanOrEqualTo: cardView.topAnchor, constant: 14),
            textStack.bottomAnchor.constraint(lessThanOrEqualTo: cardView.bottomAnchor, constant: -14),

            chevron.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -16),
            chevron.centerYAnchor.constraint(equalTo: cardView.centerYAnchor),
            chevron.widthAnchor.constraint(equalToConstant: 18),
            chevron.heightAnchor.constraint(equalToConstant: 18),

            statusPill.trailingAnchor.constraint(equalTo: chevron.leadingAnchor, constant: -10),
            statusPill.centerYAnchor.constraint(equalTo: cardView.centerYAnchor),
            statusPill.heightAnchor.constraint(equalToConstant: 36),
            statusPill.widthAnchor.constraint(greaterThanOrEqualToConstant: 115),
            statusPill.topAnchor.constraint(greaterThanOrEqualTo: cardView.topAnchor, constant: 14),
            statusPill.bottomAnchor.constraint(lessThanOrEqualTo: cardView.bottomAnchor, constant: -14),

            statusIcon.leadingAnchor.constraint(equalTo: statusPill.leadingAnchor, constant: 10),
            statusIcon.centerYAnchor.constraint(equalTo: statusPill.centerYAnchor),
            statusIcon.widthAnchor.constraint(equalToConstant: 16),
            statusIcon.heightAnchor.constraint(equalToConstant: 16),

            statusLabel.leadingAnchor.constraint(equalTo: statusIcon.trailingAnchor, constant: 6),
            statusLabel.trailingAnchor.constraint(equalTo: statusPill.trailingAnchor, constant: -12),
            statusLabel.centerYAnchor.constraint(equalTo: statusPill.centerYAnchor)
        ])
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        nameLabel.text = nil
        emailLabel.text = nil
        avatarLabel.text = nil
        statusLabel.text = nil
        statusIcon.image = nil
    }

    func configure(name: String, email: String, status: DisplayStatus) {
        let sanitizedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let sanitizedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        nameLabel.text = sanitizedName.isEmpty ? "Unknown Author" : sanitizedName
        emailLabel.text = sanitizedEmail.isEmpty ? "No email available" : sanitizedEmail
        avatarLabel.text = String((nameLabel.text ?? "?").prefix(1)).uppercased()

        statusPill.backgroundColor = status.backgroundColor
        statusIcon.image = UIImage(systemName: status.icon)
        statusIcon.tintColor = status.textColor
        statusLabel.text = status.title
        statusLabel.textColor = status.textColor
    }
}
