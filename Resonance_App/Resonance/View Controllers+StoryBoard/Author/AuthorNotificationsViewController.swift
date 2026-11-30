import UIKit

class AuthorNotificationsViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    
    var tableView: UITableView!
    var notifications: [AuthorRecentActivity] = []
    var authorId: UUID
    private let loadStateView = BackendLoadStateView()
    
    init(authorId: UUID) {
        self.authorId = authorId
        super.init(nibName: nil, bundle: nil)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        title = "Notifications"
        view.backgroundColor = UIColor(red: 11/255, green: 17/255, blue: 24/255, alpha: 1)
        
        setupTableView()
        loadStateView.install(in: view)
        fetchNotifications()
    }
    
    private func setupTableView() {
        tableView = UITableView(frame: view.bounds, style: .plain)
        tableView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        tableView.backgroundColor = .clear
        tableView.separatorStyle = .none
        tableView.dataSource = self
        tableView.delegate = self
        // Allow Auto Layout to dictate cell height; prevents \"unable to satisfy constraints\" logs
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 120
        
        tableView.register(NotificationCell.self, forCellReuseIdentifier: NotificationCell.reuseIdentifier)
        
        view.addSubview(tableView)
    }
    
    private func fetchNotifications() {
        if notifications.isEmpty {
            loadStateView.showLoading(message: "Loading notifications...")
        }

        Task {
            do {
                let rows = try await SupabaseDataService.shared.getNotifications(forAuthorId: authorId)
                let mapped: [AuthorRecentActivity] = rows.map { row in
                    var activity = AuthorRecentActivity(
                        type: activityType(for: row.notificationType),
                        title: row.title,
                        description: row.description,
                        bookId: row.relatedBookId
                    )
                    if let createdAt = row.createdAt {
                        activity.timestamp = createdAt
                    }
                    return activity
                }

                await MainActor.run {
                    self.notifications = mapped
                    self.tableView.reloadData()
                    self.updateEmptyStateLabel()
                    self.loadStateView.hide()
                }
            } catch {
                // Fallback to local activity feed if Supabase fetch fails.
                if let recentActivities = AuthorDataModel.shared.getRecentActivities(for: authorId) {
                    await MainActor.run {
                        self.notifications = recentActivities.filter {
                            $0.type == .authorApproved
                                || $0.type == .audiobookGenerated
                                || $0.type == .bookUploaded
                        }
                        self.tableView.reloadData()
                        self.updateEmptyStateLabel()
                        if self.notifications.isEmpty {
                            self.loadStateView.showNetworkError(
                                message: "Network error. Please check your connection and retry."
                            ) { [weak self] in
                                self?.fetchNotifications()
                            }
                        } else {
                            self.loadStateView.hide()
                        }
                    }
                } else {
                    await MainActor.run {
                        self.notifications = []
                        self.tableView.reloadData()
                        self.updateEmptyStateLabel()
                        self.loadStateView.showNetworkError(
                            message: "Network error. Please check your connection and retry."
                        ) { [weak self] in
                            self?.fetchNotifications()
                        }
                    }
                }
            }
        }
    }

    private func updateEmptyStateLabel() {
        guard notifications.isEmpty else {
            tableView.backgroundView = nil
            return
        }

        let label = UILabel()
        label.text = "No notifications yet"
        label.textColor = UIColor(white: 0.68, alpha: 1.0)
        label.font = UIFont.systemFont(ofSize: 16, weight: .medium)
        label.textAlignment = .center
        tableView.backgroundView = label
    }

    private func activityType(for notificationType: String) -> AuthorActivityType {
        switch notificationType.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "author_approved":
            return .authorApproved
        case "audiobook_generated":
            return .audiobookGenerated
        case "book_uploaded":
            return .bookUploaded
        default:
            return .draftSaved
        }
    }
    
    // MARK: - UITableViewDataSource
    
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return notifications.count
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(withIdentifier: NotificationCell.reuseIdentifier, for: indexPath) as? NotificationCell else {
            return UITableViewCell()
        }
        
        cell.configure(with: notifications[indexPath.row])
        return cell
    }
    
    // MARK: - UITableViewDelegate
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
    }
}
