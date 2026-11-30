//
//  AdminProfileViewController.swift
//  Resonance
//
//  Profile screen aligned with Admin Screens reference.
//

import UIKit

final class AdminProfileViewController: UIViewController {

    // MARK: - UI

    private let scrollView = UIScrollView()
    private let contentView = UIView()
    private let contentStack = UIStackView()

    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()

    private let nameLabel = UILabel()
    private let emailValueLabel = UILabel()
    private let roleValueLabel = UILabel()

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        bindAdminData()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
        styleTabBar()
    }

    // MARK: - Setup

    private func setupUI() {
        view.backgroundColor = UIColor(red: 0.051, green: 0.067, blue: 0.090, alpha: 1.0)
        overrideUserInterfaceStyle = .dark

        scrollView.showsVerticalScrollIndicator = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        contentView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentView)

        contentStack.axis = .vertical
        contentStack.spacing = 16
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

            contentStack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 18),
            contentStack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            contentStack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            contentStack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -120)
        ])

        titleLabel.text = "Profile"
        titleLabel.font = UIFont.systemFont(ofSize: 44, weight: .bold)
        titleLabel.textColor = .white
        contentStack.addArrangedSubview(titleLabel)

        subtitleLabel.text = "Manage your account"
        subtitleLabel.font = UIFont.systemFont(ofSize: 17, weight: .medium)
        subtitleLabel.textColor = UIColor(white: 0.65, alpha: 1.0)
        contentStack.addArrangedSubview(subtitleLabel)
        contentStack.setCustomSpacing(18, after: subtitleLabel)

        contentStack.addArrangedSubview(makeProfileCard())
        contentStack.setCustomSpacing(20, after: contentStack.arrangedSubviews.last!)

        let resetReviewsRow = makeActionRow(icon: "arrow.counterclockwise", title: "Refresh Reviews")

        let resetReviewsTap = UITapGestureRecognizer(target: self, action: #selector(resetReviewsTapped))
        resetReviewsRow.addGestureRecognizer(resetReviewsTap)
        resetReviewsRow.isUserInteractionEnabled = true

        contentStack.addArrangedSubview(resetReviewsRow)
        contentStack.setCustomSpacing(18, after: resetReviewsRow)

        let signOutButton = UIButton(type: .system)
        signOutButton.setTitle("  Sign Out", for: .normal)
        signOutButton.setImage(UIImage(systemName: "rectangle.portrait.and.arrow.right"), for: .normal)
        signOutButton.tintColor = UIColor(red: 1.0, green: 0.35, blue: 0.35, alpha: 1.0)
        signOutButton.setTitleColor(UIColor(red: 1.0, green: 0.35, blue: 0.35, alpha: 1.0), for: .normal)
        signOutButton.titleLabel?.font = UIFont.systemFont(ofSize: 22, weight: .bold)
        signOutButton.contentHorizontalAlignment = .leading
        signOutButton.backgroundColor = UIColor(red: 0.26, green: 0.09, blue: 0.11, alpha: 0.55)
        signOutButton.layer.cornerRadius = 16
        signOutButton.heightAnchor.constraint(equalToConstant: 74).isActive = true
        signOutButton.addTarget(self, action: #selector(signOutTapped), for: .touchUpInside)
        contentStack.addArrangedSubview(signOutButton)
    }

    private func makeProfileCard() -> UIView {
        let card = UIView()
        card.backgroundColor = UIColor(red: 0.15, green: 0.18, blue: 0.24, alpha: 0.92)
        card.layer.cornerRadius = 24

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 22),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -22)
        ])

        let avatarWrap = UIView()
        avatarWrap.translatesAutoresizingMaskIntoConstraints = false
        avatarWrap.heightAnchor.constraint(equalToConstant: 120).isActive = true

        let avatarCircle = UIView()
        avatarCircle.backgroundColor = UIColor(red: 0.0, green: 0.82, blue: 0.66, alpha: 1.0)
        avatarCircle.layer.cornerRadius = 60 / 2
        avatarCircle.translatesAutoresizingMaskIntoConstraints = false
        avatarWrap.addSubview(avatarCircle)

        let avatarIcon = UIImageView(image: UIImage(systemName: "person.fill"))
        avatarIcon.tintColor = UIColor(red: 0.05, green: 0.067, blue: 0.090, alpha: 1.0)
        avatarIcon.translatesAutoresizingMaskIntoConstraints = false
        avatarCircle.addSubview(avatarIcon)

        NSLayoutConstraint.activate([
            avatarCircle.centerXAnchor.constraint(equalTo: avatarWrap.centerXAnchor),
            avatarCircle.topAnchor.constraint(equalTo: avatarWrap.topAnchor, constant: 6),
            avatarCircle.widthAnchor.constraint(equalToConstant: 120),
            avatarCircle.heightAnchor.constraint(equalToConstant: 120),

            avatarIcon.centerXAnchor.constraint(equalTo: avatarCircle.centerXAnchor),
            avatarIcon.centerYAnchor.constraint(equalTo: avatarCircle.centerYAnchor),
            avatarIcon.widthAnchor.constraint(equalToConstant: 44),
            avatarIcon.heightAnchor.constraint(equalToConstant: 44)
        ])

        nameLabel.font = UIFont.systemFont(ofSize: 52, weight: .bold)
        nameLabel.textColor = .white
        nameLabel.textAlignment = .center
        nameLabel.text = "Admin"

        let badge = UILabel()
        badge.text = "  Super Admin  "
        badge.font = UIFont.systemFont(ofSize: 22, weight: .bold)
        badge.textColor = UIColor(red: 0.0, green: 0.82, blue: 0.66, alpha: 1.0)
        badge.backgroundColor = UIColor(red: 0.0, green: 0.30, blue: 0.24, alpha: 1.0)
        badge.layer.cornerRadius = 16
        badge.clipsToBounds = true
        badge.textAlignment = .center

        let emailCard = makeInfoCard(icon: "envelope.fill", title: "Email", valueLabel: emailValueLabel)
        let roleCard = makeInfoCard(icon: "shield.fill", title: "Role", valueLabel: roleValueLabel)
        emailValueLabel.text = "admin@email.com"
        roleValueLabel.text = "Administrator"

        stack.addArrangedSubview(avatarWrap)
        stack.addArrangedSubview(nameLabel)
        stack.addArrangedSubview(badge)
        stack.addArrangedSubview(emailCard)
        stack.addArrangedSubview(roleCard)

        return card
    }

    private func makeInfoCard(icon: String, title: String, valueLabel: UILabel) -> UIView {
        let card = UIView()
        card.backgroundColor = UIColor(red: 0.18, green: 0.22, blue: 0.30, alpha: 1.0)
        card.layer.cornerRadius = 18
        card.heightAnchor.constraint(equalToConstant: 94).isActive = true

        let iconWrap = UIView()
        iconWrap.backgroundColor = UIColor(red: 0.05, green: 0.067, blue: 0.090, alpha: 1.0)
        iconWrap.layer.cornerRadius = 14
        iconWrap.translatesAutoresizingMaskIntoConstraints = false

        let iconView = UIImageView(image: UIImage(systemName: icon))
        iconView.tintColor = UIColor(red: 0.0, green: 0.82, blue: 0.66, alpha: 1.0)
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconWrap.addSubview(iconView)

        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = UIFont.systemFont(ofSize: 17, weight: .medium)
        titleLabel.textColor = UIColor(white: 0.66, alpha: 1.0)

        valueLabel.font = UIFont.systemFont(ofSize: 22, weight: .bold)
        valueLabel.textColor = .white

        let textStack = UIStackView(arrangedSubviews: [titleLabel, valueLabel])
        textStack.axis = .vertical
        textStack.spacing = 4
        textStack.translatesAutoresizingMaskIntoConstraints = false

        card.addSubview(iconWrap)
        card.addSubview(textStack)

        NSLayoutConstraint.activate([
            iconWrap.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 12),
            iconWrap.centerYAnchor.constraint(equalTo: card.centerYAnchor),
            iconWrap.widthAnchor.constraint(equalToConstant: 58),
            iconWrap.heightAnchor.constraint(equalToConstant: 58),

            iconView.centerXAnchor.constraint(equalTo: iconWrap.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: iconWrap.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 22),
            iconView.heightAnchor.constraint(equalToConstant: 22),

            textStack.leadingAnchor.constraint(equalTo: iconWrap.trailingAnchor, constant: 14),
            textStack.centerYAnchor.constraint(equalTo: card.centerYAnchor),
            textStack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -12)
        ])

        return card
    }

    private func makeActionRow(icon: String, title: String) -> UIView {
        let row = UIView()
        row.backgroundColor = UIColor(red: 0.15, green: 0.18, blue: 0.24, alpha: 0.92)
        row.layer.cornerRadius = 16
        row.heightAnchor.constraint(equalToConstant: 86).isActive = true

        let iconView = UIImageView(image: UIImage(systemName: icon))
        iconView.tintColor = .white
        iconView.translatesAutoresizingMaskIntoConstraints = false

        let label = UILabel()
        label.text = title
        label.textColor = .white
        label.font = UIFont.systemFont(ofSize: 22, weight: .bold)
        label.translatesAutoresizingMaskIntoConstraints = false

        row.addSubview(iconView)
        row.addSubview(label)

        NSLayoutConstraint.activate([
            iconView.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 18),
            iconView.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 24),
            iconView.heightAnchor.constraint(equalToConstant: 24),

            label.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 16),
            label.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            label.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -16)
        ])

        return row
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

    private func bindAdminData() {
        let admin = AdminSessionManager.shared.currentAdmin()
        let adminName = admin?.fullName.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        nameLabel.text = adminName.isEmpty ? "Admin" : adminName

        let email = admin?.email.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        emailValueLabel.text = email.isEmpty ? "admin@email.com" : email

        roleValueLabel.text = "Administrator"
    }

    // MARK: - Actions

    @objc private func signOutTapped() {
        let alert = UIAlertController(
            title: "Sign Out",
            message: "Are you sure you want to sign out?",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Sign Out", style: .destructive) { [weak self] _ in
            self?.performSignOut()
        })
        present(alert, animated: true)
    }

    private func performSignOut() {
        AdminSessionManager.shared.logout()

        Task {
            try? await SupabaseAuthService.shared.signOut()
            await MainActor.run {
                if let sceneDelegate = UIApplication.shared.connectedScenes.first?.delegate as? SceneDelegate,
                   let window = sceneDelegate.window {
                    let storyboard = UIStoryboard(name: "Main", bundle: nil)
                    let root = storyboard.instantiateInitialViewController()
                    window.rootViewController = root
                    window.makeKeyAndVisible()
                }
            }
        }
    }

    @objc private func resetReviewsTapped() {
        let alert = UIAlertController(
            title: "Refresh Reviews",
            message: "Reload latest review data from Supabase and refresh the queues and dashboard.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Refresh", style: .default) { _ in
            Task {
                await AdminDataModel.shared.forceReloadReviews()
                await MainActor.run { self.showToast() }
            }
        })
        present(alert, animated: true)
    }

    private func showToast() {
        let toast = UILabel()
        toast.text = "Reviews refreshed"
        toast.textAlignment = .center
        toast.font = UIFont.systemFont(ofSize: 14, weight: .semibold)
        toast.textColor = .white
        toast.backgroundColor = UIColor(white: 0.1, alpha: 0.8)
        toast.layer.cornerRadius = 12
        toast.clipsToBounds = true
        toast.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(toast)

        NSLayoutConstraint.activate([
            toast.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            toast.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -20),
            toast.widthAnchor.constraint(lessThanOrEqualTo: view.widthAnchor, multiplier: 0.8),
            toast.heightAnchor.constraint(equalToConstant: 36)
        ])

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            UIView.animate(withDuration: 0.25, animations: {
                toast.alpha = 0
            }, completion: { _ in
                toast.removeFromSuperview()
            })
        }
    }
}
