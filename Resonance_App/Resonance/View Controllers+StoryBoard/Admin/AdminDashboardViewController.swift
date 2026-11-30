//
//  AdminDashboardViewController.swift
//  Resonance
//
//  Dark admin dashboard aligned to Admin Screens reference UI.
//

import UIKit

final class AdminDashboardViewController: UIViewController {

    // MARK: - UI

    private let scrollView = UIScrollView()
    private let contentView = UIView()
    private let contentStack = UIStackView()

    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()

    private let totalAuthorsCard = DashboardStatCardView(
        title: "Total Authors",
        icon: "person.2.fill",
        accentColor: UIColor(red: 0.0, green: 0.82, blue: 0.66, alpha: 1.0),
        iconBackground: UIColor(red: 0.0, green: 0.30, blue: 0.24, alpha: 1.0)
    )
    private let pendingCard = DashboardStatCardView(
        title: "Pending Applications",
        icon: "clock.fill",
        accentColor: UIColor(red: 1.0, green: 0.69, blue: 0.05, alpha: 1.0),
        iconBackground: UIColor(red: 0.33, green: 0.23, blue: 0.02, alpha: 1.0)
    )
    private let approvedCard = DashboardStatCardView(
        title: "Approved Authors",
        icon: "checkmark.circle.fill",
        accentColor: UIColor(red: 0.0, green: 0.82, blue: 0.66, alpha: 1.0),
        iconBackground: UIColor(red: 0.0, green: 0.30, blue: 0.24, alpha: 1.0)
    )
    private let rejectedCard = DashboardStatCardView(
        title: "Rejected Applications",
        icon: "xmark.circle.fill",
        accentColor: UIColor(red: 1.0, green: 0.35, blue: 0.35, alpha: 1.0),
        iconBackground: UIColor(red: 0.35, green: 0.08, blue: 0.10, alpha: 1.0)
    )

    private let pendingSectionCard = UIView()
    private let pendingHeaderLabel = UILabel()
    private let pendingCountPill = UILabel()
    private let pendingRowsStack = UIStackView()
    private let reviewApplicationsButton = UIButton(type: .system)

    private let weeklyTitleLabel = UILabel()
    private let weeklyCard = UIView()
    private let growthPill = UILabel()
    private let chartPlaceholderLabel = UILabel()
    private let approvalRateValueLabel = UILabel()
    private let avgReviewValueLabel = UILabel()

    // MARK: - State

    private var pendingRequests: [VerificationRequest] = []

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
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
        navigationController?.setNavigationBarHidden(true, animated: animated)
        styleTabBar()
        loadStats()
    }

    // MARK: - UI Setup

    private func setupUI() {
        view.backgroundColor = UIColor(red: 0.051, green: 0.067, blue: 0.090, alpha: 1.0)
        overrideUserInterfaceStyle = .dark

        scrollView.showsVerticalScrollIndicator = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        contentView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentView)

        contentStack.axis = .vertical
        contentStack.spacing = 20
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(contentStack)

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

            contentStack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 26),
            contentStack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            contentStack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            contentStack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -110)
        ])

        configureHeader()
        configureStats()
        configurePendingSection()
        configureWeeklyOverview()
    }

    private func configureHeader() {
        titleLabel.text = "Dashboard"
        titleLabel.textColor = .white
        titleLabel.font = UIFont.systemFont(ofSize: 48, weight: .bold)

        subtitleLabel.text = "Here's what needs your attention today"
        subtitleLabel.textColor = UIColor(white: 0.67, alpha: 1.0)
        subtitleLabel.font = UIFont.systemFont(ofSize: 17, weight: .regular)

        contentStack.addArrangedSubview(titleLabel)
        contentStack.addArrangedSubview(subtitleLabel)
        contentStack.setCustomSpacing(22, after: subtitleLabel)
    }

    private func configureStats() {
        let topRow = UIStackView(arrangedSubviews: [totalAuthorsCard, pendingCard])
        topRow.axis = .horizontal
        topRow.spacing = 12
        topRow.distribution = .fillEqually

        let bottomRow = UIStackView(arrangedSubviews: [approvedCard, rejectedCard])
        bottomRow.axis = .horizontal
        bottomRow.spacing = 12
        bottomRow.distribution = .fillEqually

        contentStack.addArrangedSubview(topRow)
        contentStack.addArrangedSubview(bottomRow)
        contentStack.setCustomSpacing(26, after: bottomRow)
    }

    private func configurePendingSection() {
        pendingSectionCard.backgroundColor = UIColor(red: 0.15, green: 0.18, blue: 0.24, alpha: 0.82)
        pendingSectionCard.layer.cornerRadius = 16

        let pendingSectionStack = UIStackView()
        pendingSectionStack.axis = .vertical
        pendingSectionStack.spacing = 12
        pendingSectionStack.translatesAutoresizingMaskIntoConstraints = false
        pendingSectionCard.addSubview(pendingSectionStack)

        NSLayoutConstraint.activate([
            pendingSectionStack.topAnchor.constraint(equalTo: pendingSectionCard.topAnchor, constant: 16),
            pendingSectionStack.leadingAnchor.constraint(equalTo: pendingSectionCard.leadingAnchor, constant: 16),
            pendingSectionStack.trailingAnchor.constraint(equalTo: pendingSectionCard.trailingAnchor, constant: -16),
            pendingSectionStack.bottomAnchor.constraint(equalTo: pendingSectionCard.bottomAnchor, constant: -16)
        ])

        let headerRow = UIStackView()
        headerRow.axis = .horizontal
        headerRow.alignment = .center

        pendingHeaderLabel.text = "Pending Reviews"
        pendingHeaderLabel.font = UIFont.systemFont(ofSize: 20, weight: .bold)
        pendingHeaderLabel.textColor = .white

        pendingCountPill.font = UIFont.systemFont(ofSize: 16, weight: .semibold)
        pendingCountPill.textColor = UIColor(red: 1.0, green: 0.69, blue: 0.05, alpha: 1.0)
        pendingCountPill.backgroundColor = UIColor(red: 0.33, green: 0.23, blue: 0.02, alpha: 1.0)
        pendingCountPill.layer.cornerRadius = 18
        pendingCountPill.clipsToBounds = true
        pendingCountPill.textAlignment = .center
        pendingCountPill.setContentCompressionResistancePriority(.required, for: .horizontal)
        pendingCountPill.widthAnchor.constraint(greaterThanOrEqualToConstant: 120).isActive = true
        pendingCountPill.heightAnchor.constraint(equalToConstant: 36).isActive = true

        headerRow.addArrangedSubview(pendingHeaderLabel)
        headerRow.addArrangedSubview(UIView())
        headerRow.addArrangedSubview(pendingCountPill)

        pendingRowsStack.axis = .vertical
        pendingRowsStack.spacing = 10

        reviewApplicationsButton.setTitle("Review Applications", for: .normal)
        reviewApplicationsButton.setTitleColor(.white, for: .normal)
        reviewApplicationsButton.titleLabel?.font = UIFont.systemFont(ofSize: 18, weight: .bold)
        reviewApplicationsButton.backgroundColor = UIColor(red: 0.0, green: 0.82, blue: 0.47, alpha: 1.0)
        reviewApplicationsButton.layer.cornerRadius = 16
        reviewApplicationsButton.heightAnchor.constraint(equalToConstant: 62).isActive = true
        reviewApplicationsButton.addTarget(self, action: #selector(reviewApplicationsTapped), for: .touchUpInside)

        pendingSectionStack.addArrangedSubview(headerRow)
        pendingSectionStack.addArrangedSubview(pendingRowsStack)
        pendingSectionStack.addArrangedSubview(reviewApplicationsButton)

        contentStack.addArrangedSubview(pendingSectionCard)
        contentStack.setCustomSpacing(26, after: pendingSectionCard)
    }

    private func configureWeeklyOverview() {
        weeklyTitleLabel.text = "Weekly Overview"
        weeklyTitleLabel.textColor = .white
        weeklyTitleLabel.font = UIFont.systemFont(ofSize: 44, weight: .bold)
        contentStack.addArrangedSubview(weeklyTitleLabel)

        weeklyCard.backgroundColor = UIColor(red: 0.15, green: 0.18, blue: 0.24, alpha: 0.82)
        weeklyCard.layer.cornerRadius = 20

        let weeklyStack = UIStackView()
        weeklyStack.axis = .vertical
        weeklyStack.spacing = 14
        weeklyStack.translatesAutoresizingMaskIntoConstraints = false
        weeklyCard.addSubview(weeklyStack)

        NSLayoutConstraint.activate([
            weeklyStack.topAnchor.constraint(equalTo: weeklyCard.topAnchor, constant: 18),
            weeklyStack.leadingAnchor.constraint(equalTo: weeklyCard.leadingAnchor, constant: 16),
            weeklyStack.trailingAnchor.constraint(equalTo: weeklyCard.trailingAnchor, constant: -16),
            weeklyStack.bottomAnchor.constraint(equalTo: weeklyCard.bottomAnchor, constant: -16),
            weeklyCard.heightAnchor.constraint(equalToConstant: 340)
        ])

        growthPill.text = "  Applications up this week  "
        growthPill.textColor = UIColor(red: 0.0, green: 0.82, blue: 0.66, alpha: 1.0)
        growthPill.backgroundColor = UIColor(red: 0.0, green: 0.30, blue: 0.24, alpha: 1.0)
        growthPill.font = UIFont.systemFont(ofSize: 14, weight: .semibold)
        growthPill.layer.cornerRadius = 16
        growthPill.clipsToBounds = true

        chartPlaceholderLabel.text = "[Chart Area]"
        chartPlaceholderLabel.textColor = UIColor(white: 0.5, alpha: 1.0)
        chartPlaceholderLabel.font = UIFont.systemFont(ofSize: 24, weight: .medium)
        chartPlaceholderLabel.textAlignment = .center
        chartPlaceholderLabel.heightAnchor.constraint(equalToConstant: 170).isActive = true

        let metricsRow = UIStackView()
        metricsRow.axis = .horizontal
        metricsRow.spacing = 12
        metricsRow.distribution = .fillEqually

        let approvalCard = makeMetricCard(title: "Approval Rate", valueLabel: approvalRateValueLabel)
        let avgCard = makeMetricCard(title: "Avg Review Time", valueLabel: avgReviewValueLabel)
        metricsRow.addArrangedSubview(approvalCard)
        metricsRow.addArrangedSubview(avgCard)

        weeklyStack.addArrangedSubview(growthPill)
        weeklyStack.addArrangedSubview(chartPlaceholderLabel)
        weeklyStack.addArrangedSubview(metricsRow)

        contentStack.addArrangedSubview(weeklyCard)
    }

    private func makeMetricCard(title: String, valueLabel: UILabel) -> UIView {
        let card = UIView()
        card.backgroundColor = UIColor(red: 0.20, green: 0.24, blue: 0.32, alpha: 0.9)
        card.layer.cornerRadius = 16

        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.textColor = UIColor(white: 0.64, alpha: 1.0)
        titleLabel.font = UIFont.systemFont(ofSize: 16, weight: .medium)

        valueLabel.textColor = UIColor(red: 0.0, green: 0.82, blue: 0.66, alpha: 1.0)
        valueLabel.font = UIFont.systemFont(ofSize: 24, weight: .bold)
        valueLabel.text = "—"

        let stack = UIStackView(arrangedSubviews: [titleLabel, valueLabel])
        stack.axis = .vertical
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14)
        ])

        return card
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

    private func loadStats() {
        Task {
            let allRequests: [VerificationRequest]
            do {
                allRequests = try await AdminDataModel.shared.getVerificationRequestsAsync()
            } catch {
                allRequests = AdminDataModel.shared.getVerificationRequests()
            }

            // Single source of truth: classify only the latest request per author.
            let latestPerAuthor = latestRequestPerAuthor(from: allRequests)
                .sorted { $0.submissionDate > $1.submissionDate }

            let pending = latestPerAuthor.filter { self.isPending($0.verificationStatus) }
            let approved = latestPerAuthor.filter {
                $0.verificationStatus == .verified || $0.verificationStatus == .adminReviewCompleted
            }
            let rejected = latestPerAuthor.filter { $0.verificationStatus == .rejected }

            let authorsCount: Int
            do {
                authorsCount = try await AuthorDataModelSupabase.shared.getAllAuthors().count
            } catch {
                authorsCount = Set(allRequests.map { $0.authorId }).count
            }

            let approvalRate = approved.count + rejected.count > 0
                ? Int(round((Double(approved.count) * 100.0) / Double(approved.count + rejected.count)))
                : 0

            let reviewDurations = allRequests.compactMap { request -> TimeInterval? in
                guard let reviewDate = request.adminReview?.reviewDate else { return nil }
                return reviewDate.timeIntervalSince(request.submissionDate)
            }
            let averageDays: String
            if reviewDurations.isEmpty {
                averageDays = "—"
            } else {
                let days = reviewDurations.reduce(0, +) / Double(reviewDurations.count) / 86_400.0
                averageDays = String(format: "%.1f days", days)
            }

            await MainActor.run {
                self.totalAuthorsCard.setValue("\(authorsCount)")
                self.pendingCard.setValue("\(pending.count)")
                self.approvedCard.setValue("\(approved.count)")
                self.rejectedCard.setValue("\(rejected.count)")

                self.pendingRequests = Array(pending.prefix(3))
                self.pendingCountPill.text = "  \(pending.count) Applications  "
                self.renderPendingRows()

                self.approvalRateValueLabel.text = approvalRate > 0 ? "\(approvalRate)%" : "—"
                self.avgReviewValueLabel.text = averageDays
            }
        }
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
        return Array(latestByAuthor.values)
    }

    private func renderPendingRows() {
        pendingRowsStack.arrangedSubviews.forEach { view in
            pendingRowsStack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }

        if pendingRequests.isEmpty {
            let emptyLabel = UILabel()
            emptyLabel.text = "No pending applications"
            emptyLabel.textColor = UIColor(white: 0.7, alpha: 1.0)
            emptyLabel.font = UIFont.systemFont(ofSize: 16, weight: .medium)
            emptyLabel.textAlignment = .center
            pendingRowsStack.addArrangedSubview(emptyLabel)
            return
        }

        for request in pendingRequests {
            let row = PendingQueueRowView()
            row.configure(
                name: request.authorName,
                subtitle: "Submitted \(relativeTimeString(from: request.submissionDate))",
                statusText: "Pending"
            )
            row.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(reviewApplicationsTapped)))
            pendingRowsStack.addArrangedSubview(row)
        }
    }

    private func isPending(_ status: AuthorVerificationStatus) -> Bool {
        switch status {
        case .documentsSubmitted, .aiAnalysisPending, .aiAnalysisCompleted, .adminReviewPending:
            return true
        default:
            return false
        }
    }

    private func relativeTimeString(from date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return formatter.localizedString(for: date, relativeTo: Date())
    }

    // MARK: - Actions

    @objc private func reviewApplicationsTapped() {
        guard let tabBar = tabBarController else {
            NotificationCenter.default.post(name: .adminQueueFocusPending, object: nil)
            return
        }

        tabBar.selectedIndex = 1

        if let nav = tabBar.viewControllers?[1] as? UINavigationController,
           let queueVC = nav.viewControllers.first as? AdminVerificationQueueViewController {
            queueVC.applyPendingPresetFromDashboard()
        } else {
            NotificationCenter.default.post(name: .adminQueueFocusPending, object: nil)
        }
    }

    @objc private func handleVerificationDecisionMade() {
        loadStats()
    }
}

// MARK: - Components

private final class DashboardStatCardView: UIView {
    private let valueLabel = UILabel()

    init(title: String, icon: String, accentColor: UIColor, iconBackground: UIColor) {
        super.init(frame: .zero)

        backgroundColor = UIColor(red: 0.15, green: 0.18, blue: 0.24, alpha: 0.9)
        layer.cornerRadius = 18

        let vertical = UIStackView()
        vertical.axis = .vertical
        vertical.alignment = .leading
        vertical.spacing = 10
        vertical.translatesAutoresizingMaskIntoConstraints = false
        addSubview(vertical)

        NSLayoutConstraint.activate([
            vertical.topAnchor.constraint(equalTo: topAnchor, constant: 16),
            vertical.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            vertical.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            vertical.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -16),
            heightAnchor.constraint(equalToConstant: 170)
        ])

        let iconWrap = UIView()
        iconWrap.backgroundColor = iconBackground
        iconWrap.layer.cornerRadius = 16
        iconWrap.translatesAutoresizingMaskIntoConstraints = false
        iconWrap.widthAnchor.constraint(equalToConstant: 68).isActive = true
        iconWrap.heightAnchor.constraint(equalToConstant: 68).isActive = true

        let iconView = UIImageView(image: UIImage(systemName: icon))
        iconView.tintColor = accentColor
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconWrap.addSubview(iconView)

        NSLayoutConstraint.activate([
            iconView.centerXAnchor.constraint(equalTo: iconWrap.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: iconWrap.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 24),
            iconView.heightAnchor.constraint(equalToConstant: 24)
        ])

        valueLabel.text = "—"
        valueLabel.font = UIFont.systemFont(ofSize: 30, weight: .bold)
        valueLabel.textColor = accentColor

        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = UIFont.systemFont(ofSize: 14, weight: .medium)
        titleLabel.textColor = UIColor(white: 0.66, alpha: 1.0)

        vertical.addArrangedSubview(iconWrap)
        vertical.addArrangedSubview(valueLabel)
        vertical.addArrangedSubview(titleLabel)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setValue(_ value: String) {
        valueLabel.text = value
    }
}

private final class PendingQueueRowView: UIView {
    private let avatarLabel = UILabel()
    private let nameLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let statusLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(red: 0.17, green: 0.21, blue: 0.29, alpha: 0.95)
        layer.cornerRadius = 16
        translatesAutoresizingMaskIntoConstraints = false
        heightAnchor.constraint(equalToConstant: 88).isActive = true

        avatarLabel.backgroundColor = UIColor(red: 0.0, green: 0.82, blue: 0.66, alpha: 1.0)
        avatarLabel.textColor = .white
        avatarLabel.font = UIFont.systemFont(ofSize: 28, weight: .bold)
        avatarLabel.textAlignment = .center
        avatarLabel.layer.cornerRadius = 40 / 2
        avatarLabel.clipsToBounds = true
        avatarLabel.translatesAutoresizingMaskIntoConstraints = false

        nameLabel.textColor = .white
        nameLabel.font = UIFont.systemFont(ofSize: 17, weight: .bold)

        subtitleLabel.textColor = UIColor(white: 0.65, alpha: 1.0)
        subtitleLabel.font = UIFont.systemFont(ofSize: 13, weight: .medium)

        statusLabel.textColor = UIColor(red: 1.0, green: 0.69, blue: 0.05, alpha: 1.0)
        statusLabel.backgroundColor = UIColor(red: 0.33, green: 0.23, blue: 0.02, alpha: 1.0)
        statusLabel.font = UIFont.systemFont(ofSize: 15, weight: .semibold)
        statusLabel.textAlignment = .center
        statusLabel.layer.cornerRadius = 18
        statusLabel.clipsToBounds = true
        statusLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        statusLabel.translatesAutoresizingMaskIntoConstraints = false

        let textStack = UIStackView(arrangedSubviews: [nameLabel, subtitleLabel])
        textStack.axis = .vertical
        textStack.spacing = 3

        let rootStack = UIStackView(arrangedSubviews: [avatarLabel, textStack, statusLabel])
        rootStack.axis = .horizontal
        rootStack.spacing = 12
        rootStack.alignment = .center
        rootStack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(rootStack)

        NSLayoutConstraint.activate([
            rootStack.topAnchor.constraint(equalTo: topAnchor, constant: 14),
            rootStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            rootStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            rootStack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -14),

            avatarLabel.widthAnchor.constraint(equalToConstant: 40),
            avatarLabel.heightAnchor.constraint(equalToConstant: 40),
            statusLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 96),
            statusLabel.heightAnchor.constraint(equalToConstant: 36)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(name: String, subtitle: String, statusText: String) {
        let normalized = name.trimmingCharacters(in: .whitespacesAndNewlines)
        avatarLabel.text = String(normalized.first ?? "A").uppercased()
        nameLabel.text = normalized.isEmpty ? "Unknown Author" : normalized
        subtitleLabel.text = subtitle
        statusLabel.text = "  \(statusText)  "
    }
}
