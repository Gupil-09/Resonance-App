
import UIKit

class SettingsViewController: UITableViewController {

    // MARK: - Data Model
    private var currentUser: User? {
        if let supabaseUser = UserDataModelSupabase.shared.cachedCurrentUser {
            return supabaseUser
        }
        return UserDataModel.shared.getCurrentUser()
    }
    

    // MARK: - Models and Cells
    
    struct SettingsItem {
        let title: String
        let iconName: String
        let iconColor: UIColor
        let type: SettingsItemType
    }

    enum SettingsItemType {
        case editProfile
        case deleteAccount
        case about
        case privacy
        case terms
        case support
        case signOut
    }

    private let accountItems: [SettingsItem] = [
        SettingsItem(title: "Edit Your Profile", iconName: "person.circle", iconColor: UIColor(red: 64/255, green: 224/255, blue: 208/255, alpha: 1.0), type: .editProfile),
        SettingsItem(title: "Delete Account", iconName: "trash", iconColor: .systemRed, type: .deleteAccount)
    ]
    
    private let appItems: [SettingsItem] = [
        SettingsItem(title: "About Resonance", iconName: "info.circle", iconColor: .systemBlue, type: .about),
        SettingsItem(title: "Privacy Policy", iconName: "hand.raised.fill", iconColor: .systemPurple, type: .privacy),
        SettingsItem(title: "Terms of Service", iconName: "doc.text.fill", iconColor: .systemTeal, type: .terms),
        SettingsItem(title: "Contact Support", iconName: "envelope.fill", iconColor: .systemGreen, type: .support)
    ]

    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
    }

    @available(iOS, introduced: 13.0, deprecated: 17.0)
    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        applyTheme()
        tableView.reloadData()
    }
    
    private func setupUI() {
        title = "Settings"
        navigationItem.largeTitleDisplayMode = .never

        applyTheme()
        // Register cell
        tableView.register(SettingsRowCell.self, forCellReuseIdentifier: "SettingsRowCell")
    }

    private func applyTheme() {
        let appearance = AppTheme.navigationAppearance()
        navigationItem.standardAppearance = appearance
        navigationItem.scrollEdgeAppearance = appearance
        navigationItem.compactAppearance = appearance
        navigationController?.navigationBar.tintColor = AppTheme.primaryText

        view.backgroundColor = AppTheme.primaryBackground
        tableView.backgroundColor = AppTheme.primaryBackground
        tableView.separatorStyle = .singleLine
        tableView.separatorColor = AppTheme.separator
    }
    
    
    private func createInfoLabel(text: String, icon: String) -> UIView {
        let view = UIView()
        let iconView = UIImageView(image: UIImage(systemName: icon))
        iconView.tintColor = UIColor(red: 64/255, green: 224/255, blue: 208/255, alpha: 1.0)
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false
        
        let label = UILabel()
        label.text = text
        label.font = .systemFont(ofSize: 14)
        label.textColor = .lightGray
        label.translatesAutoresizingMaskIntoConstraints = false
        
        view.addSubview(iconView)
        view.addSubview(label)
        
        NSLayoutConstraint.activate([
            iconView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            iconView.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 16),
            iconView.heightAnchor.constraint(equalToConstant: 16),
            
            label.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 8),
            label.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            label.topAnchor.constraint(equalTo: view.topAnchor),
            label.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        
        return view
    }
    

    // MARK: - Table view data source

    override func numberOfSections(in tableView: UITableView) -> Int {
        return 2
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return section == 0 ? accountItems.count : appItems.count
    }
    
    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        let view = UIView()
        let label = UILabel()
        label.text = section == 0 ? "Account" : "App"
        label.font = .systemFont(ofSize: 18, weight: .bold)
        label.textColor = AppTheme.secondaryText
        label.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            label.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -8)
        ])
        return view
    }
    
    override func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        return 40
    }


    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "SettingsRowCell", for: indexPath) as! SettingsRowCell
        let item = indexPath.section == 0 ? accountItems[indexPath.row] : appItems[indexPath.row]
        cell.configure(with: item)
        return cell
    }
    
    override func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        return 60
    }
    
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let item = indexPath.section == 0 ? accountItems[indexPath.row] : appItems[indexPath.row]
        
        switch item.type {
        case .editProfile:
            editProfileTapped()
        case .deleteAccount:
            showDeleteAccountAlert()
        case .about:
            let vc = LegalContentViewController()
            vc.pageTitle = "About Resonance"
            vc.contentText = "Resonance is an innovative platform for storytellers and listeners to connect through the power of voice. Our mission is to make literature more accessible and engaging through curated audio experiences."
            vc.highlights = [
                "High-quality voice narration",
                "Wide library of diverse stories",
                "Community of passionate storytellers",
                "Interactive listening experiences",
                "Seamless cross-device syncing"
            ]
            navigationController?.pushViewController(vc, animated: true)
        case .privacy:
            let vc = LegalDocumentViewController()
            vc.pageTitle = "Privacy Policy"
            vc.lastUpdated = "March 15, 2026"
            vc.sections = [
                LegalSection(title: "1. Information We Collect", content: "We collect information you provide directly to us, such as when you create an account, subscribe to our service, or communicate with us."),
                LegalSection(title: "2. How We Use Your Information", content: "We use the information we collect to provide, maintain, and improve our services, and to communicate with you about your account."),
                LegalSection(title: "3. Data Security", content: "We take reasonable measures to help protect information about you from loss, theft, misuse and unauthorized access."),
                LegalSection(title: "4. Your Choices", content: "You may update, correct or delete your account information at any time by logging into your online account.")
            ]
            navigationController?.pushViewController(vc, animated: true)
        case .terms:
            let vc = LegalDocumentViewController()
            vc.pageTitle = "Terms of Service"
            vc.lastUpdated = "March 15, 2026"
            vc.sections = [
                LegalSection(title: "1. Acceptance of Terms", content: "By accessing or using Resonance, you agree to be bound by these Terms of Service."),
                LegalSection(title: "2. Use of the Service", content: "You are responsible for your use of the service and for any content you provide, including compliance with applicable laws."),
                LegalSection(title: "3. Content Ownership", content: "You retain your rights to any content you submit, post or display on or through the service."),
                LegalSection(title: "4. Termination", content: "We may terminate or suspend your access to the service at any time, without prior notice or liability.")
            ]
            navigationController?.pushViewController(vc, animated: true)
        case .support:
            let vc = SupportViewController()
            navigationController?.pushViewController(vc, animated: true)
        case .signOut:
            signOutTapped()
        }
    }
    
    // MARK: - Actions
    
    @objc private func editProfileTapped() {
        if currentUser?.role == .author {
            showAuthorEditProfilePopup()
        } else {
            showListenerEditProfilePopup()
        }
    }
    
    private func showListenerEditProfilePopup() {
        let vc = EditProfileViewController()
        navigationController?.pushViewController(vc, animated: true)
    }
    
    private func showAuthorEditProfilePopup() {
        let vc = EditProfileViewController()
        navigationController?.pushViewController(vc, animated: true)
    }
    
    @objc private func signOutTapped() {
        let alert = UIAlertController(title: "Sign Out", message: "Are you sure?", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Sign Out", style: .destructive) { [weak self] _ in
            UserDataModel.shared.signOut()
            self?.navigateToLogin()
        })
        present(alert, animated: true)
    }
    
    private func showDeleteAccountAlert() {
        let alert = UIAlertController(
            title: "Delete Account",
            message: "Are you sure you want to delete your account? This action is permanent and cannot be undone. All your data will be lost.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Delete", style: .destructive) { [weak self] _ in
            self?.performDeleteAccount()
        })
        present(alert, animated: true)
    }

    private func performDeleteAccount() {
        let loadingAlert = UIAlertController(
            title: "Deleting Account",
            message: "Please wait...",
            preferredStyle: .alert
        )
        present(loadingAlert, animated: true)

        Task { [weak self] in
            guard let self else { return }
            do {
                try await SupabaseAuthService.shared.deleteCurrentAccount()
                await MainActor.run {
                    loadingAlert.dismiss(animated: true) { [weak self] in
                        self?.navigateToLogin()
                    }
                }
            } catch {
                let message = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
                await MainActor.run {
                    loadingAlert.dismiss(animated: true) { [weak self] in
                        self?.showDeleteErrorAlert(message: message)
                    }
                }
            }
        }
    }

    private func showDeleteErrorAlert(message: String) {
        let alert = UIAlertController(
            title: "Delete Account Failed",
            message: message,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
    
    private func navigateToLogin() {
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        guard let loginVC = storyboard.instantiateInitialViewController() else { return }
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = windowScene.windows.first {
            window.rootViewController = loginVC
            UIView.transition(with: window, duration: 0.3, options: .transitionCrossDissolve, animations: nil)
        }
    }
    
    // MARK: - Row Cell Implementation
    
    class SettingsRowCell: UITableViewCell {
        private let iconContainer = UIView()
        private let iconImageView = UIImageView()
        private let titleLabel = UILabel()
        private let chevronImageView = UIImageView()
        private var configuredIconColor: UIColor = AppTheme.accent
        
        override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
            super.init(style: style, reuseIdentifier: reuseIdentifier)
            setupUI()
        }
        
        required init?(coder: NSCoder) { fatalError() }

        @available(iOS, introduced: 13.0, deprecated: 17.0)
        override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
            super.traitCollectionDidChange(previousTraitCollection)
            applyTheme()
        }
        
        private func setupUI() {
            backgroundColor = .clear
            contentView.backgroundColor = .clear
            
            iconContainer.layer.cornerRadius = 10
            iconContainer.translatesAutoresizingMaskIntoConstraints = false
            contentView.addSubview(iconContainer)
            
            iconImageView.tintColor = .white
            iconImageView.contentMode = .scaleAspectFit
            iconImageView.translatesAutoresizingMaskIntoConstraints = false
            iconContainer.addSubview(iconImageView)
            
            titleLabel.font = .systemFont(ofSize: 16)
            titleLabel.textColor = .white
            titleLabel.translatesAutoresizingMaskIntoConstraints = false
            contentView.addSubview(titleLabel)
            
            chevronImageView.image = UIImage(systemName: "chevron.right")
            chevronImageView.tintColor = .gray
            chevronImageView.contentMode = .scaleAspectFit
            chevronImageView.translatesAutoresizingMaskIntoConstraints = false
            contentView.addSubview(chevronImageView)
            
            NSLayoutConstraint.activate([
                iconContainer.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
                iconContainer.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
                iconContainer.widthAnchor.constraint(equalToConstant: 36),
                iconContainer.heightAnchor.constraint(equalToConstant: 36),
                
                iconImageView.centerXAnchor.constraint(equalTo: iconContainer.centerXAnchor),
                iconImageView.centerYAnchor.constraint(equalTo: iconContainer.centerYAnchor),
                iconImageView.widthAnchor.constraint(equalToConstant: 20),
                iconImageView.heightAnchor.constraint(equalToConstant: 20),
                
                titleLabel.leadingAnchor.constraint(equalTo: iconContainer.trailingAnchor, constant: 16),
                titleLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
                
                chevronImageView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
                chevronImageView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
                chevronImageView.widthAnchor.constraint(equalToConstant: 14),
                chevronImageView.heightAnchor.constraint(equalToConstant: 14)
            ])

            applyTheme()
        }

        private func applyTheme() {
            backgroundColor = AppTheme.subtleCardBackground
            contentView.backgroundColor = .clear
            titleLabel.textColor = AppTheme.primaryText
            chevronImageView.tintColor = AppTheme.tertiaryText
            iconContainer.backgroundColor = configuredIconColor.withAlphaComponent(0.2)
            iconImageView.tintColor = configuredIconColor
        }
        
        func configure(with item: SettingsItem) {
            titleLabel.text = item.title
            configuredIconColor = item.iconColor
            iconImageView.image = UIImage(systemName: item.iconName)
            applyTheme()
        }
    }
}
