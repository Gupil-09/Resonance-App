// UIKit
//
//class ListenerProfileTableViewController: UITableViewController {
//    
//    // MARK: - Data Model Properties
//    var currentUser: User?
//    var currentListener: Listener?
//    
//    // Menu items
//    private var menuItems: [ListenerMenuItem] = []
//    
//    override func viewDidLoad() {
//        super.viewDidLoad()
////        ListenerDataModel.shared.clearAllData()
//       
//        loadUserData()
//        setupMenuItems()
//    }
//    
//    // MARK: - Load Real User + Listener Data
//    private func loadUserData() {
//        
//        // 1. Fetch currently logged-in user
//        guard let user = UserDataModel.shared.getCurrentUser() else {
//            
//            return
//        }
//        
//        currentUser = user
//        
//        // 2. Try to load Listener for this user
//        if let listener = ListenerDataModel.shared.getListener(for: user.id) {
//            currentListener = listener
//        } else {
//            // 3. If listener doesn't exist → create a clean, empty one
//            let newListener = Listener(userId: user.id)
//            ListenerDataModel.shared.createListener(newListener)
//            currentListener = newListener
//        }
//    }
//    
//    // MARK: - Setup Menu Items
//    private func setupMenuItems() {
//        menuItems = [
//            ListenerMenuItem(title: "Settings", iconName: "gearshape.fill", type: .settings),
//            ListenerMenuItem(title: "Bookmarks", iconName: "bookmark.fill", type: .bookmarks),
//            ListenerMenuItem(title: "Downloads", iconName: "arrow.down.circle.fill", type: .downloads),
//            ListenerMenuItem(title: "Listening History", iconName: "clock.arrow.circlepath", type: .listeningHistory),
//            ListenerMenuItem(title: "Sign Out", iconName: "rectangle.portrait.and.arrow.right", type: .signOut)
//        ]
//    }
//    
//    
//    // MARK: - TableView Data Source
//    
//    override func numberOfSections(in tableView: UITableView) -> Int { return 1 }
//    
//    override func tableView(_ tableView: UITableView,
//                            numberOfRowsInSection section: Int) -> Int {
//        return 3 + menuItems.count   // Segment + Header + Stats + Menu
//    }
//    
//    
//    override func tableView(_ tableView: UITableView,
//                            cellForRowAt indexPath: IndexPath) -> UITableViewCell {
//        
//        switch indexPath.row {
//            
//        // MARK: - 0: User Role Segment Cell
//        case 0:
//            let cell = tableView.dequeueReusableCell(withIdentifier: "ListenerSegmentCell", for: indexPath) as! ListenerSegmentCell
//            
//            if let user = currentUser {
//                cell.updateSegment(for: user.role)
//            }
//            
//            cell.onRoleChanged = { [weak self] newRole in
//                guard let self, var user = self.currentUser else { return }
//                
//                user.role = newRole
//                UserDataModel.shared.updateUser(user)
//                self.currentUser = user
//                self.tableView.reloadData()
//            }
//            
//            return cell
//            
//            
//            
//        // MARK: - 1: Profile Header Cell
//        case 1:
//            let cell = tableView.dequeueReusableCell(withIdentifier: "ListenerProfileHeaderCell", for: indexPath) as! ListenerProfileHeaderCell
//            
//            if let user = currentUser {
//                cell.nameLabel.text = user.fullName
//                cell.emailLabel.text = user.email
//                
//                // Format date
//                let formatter = DateFormatter()
//                formatter.dateStyle = .medium
//                cell.memberSinceLabel.text = "Member since \(formatter.string(from: user.createdAt))"
//                
//                if let imageName = user.profileImageURL,
//                   let image = UIImage(named: imageName) {
//                    cell.profileImageView.image = image
//                } else {
//                    cell.profileImageView.image = UIImage(named: "profilePic")
//                }
//            }
//            return cell
//            
//            
//            
//        // MARK: - 2: Listener Stats Cell
//        case 2:
//            let cell = tableView.dequeueReusableCell(withIdentifier: "StatsRowCell", for: indexPath) as! StatsRowCell
//            
//            if let listener = currentListener {
//                cell.configure(with: listener.stats)
//            } else {
//                
//            }
//            return cell
//            
//            
//            
//        // MARK: - 3+ : Menu Items
//        default:
//            let cell = tableView.dequeueReusableCell(withIdentifier: "ListenerMenuCell", for: indexPath) as! ListenerMenuCell
//            
//            let menuIndex = indexPath.row - 3
//            if menuIndex >= 0 && menuIndex < menuItems.count {
//                cell.configure(with: menuItems[menuIndex])
//            }
//            return cell
//        }
//    }
//    
//    // MARK: - FIXED HEIGHTS
//    override func tableView(_ tableView: UITableView,
//                            heightForRowAt indexPath: IndexPath) -> CGFloat {
//        
//        switch indexPath.row {
//        case 0: return 80   // Segment Cell
//        case 1: return 120  // Profile Header Cell
//        case 2: return 140  // Stats Cell (custom layout)
//        default: return 75  // Menu Cells
//        }
//    }
//    
//    
//
//
//    
//    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
//        tableView.deselectRow(at: indexPath, animated: true)
//        
//        let menuIndex = indexPath.row - 3
//        if menuIndex < 0 || menuIndex >= menuItems.count { return }
//        
//        switch menuItems[menuIndex].type {
//        case .settings:
//            performSegue(withIdentifier: "goToSettings", sender: self)
//            
//        case .bookmarks:
//            performSegue(withIdentifier: "goToBookmarks", sender: self)
//            
//        case .downloads:
//            performSegue(withIdentifier: "goToDownloads", sender: self)
//            
//        case .listeningHistory:
//            performSegue(withIdentifier: "goToHistory", sender: self)
//            
////        case .signOut:
////            showSignOutAlert()
//            
//        default : break
//        }
//    }
//
//
//}


import UIKit

class ListenerProfileTableViewController: UITableViewController, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    
    // MARK: - Data Model Properties
    var currentUser: User?
    var currentListener: Listener?
    
    // Menu items
    private var menuItems: [ListenerMenuItem] = []
    
    override func viewDidLoad() {
        super.viewDidLoad()
//        ListenerDataModel.shared.clearAllData()
        applyTheme()
        setupMenuItems()
        Task { await loadUserData() }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        applyTheme()
        // Reload data every time view appears to sync with Library
        Task { await loadUserData() }
    }

    @available(iOS, introduced: 13.0, deprecated: 17.0)
    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        applyTheme()
    }

    private func applyTheme() {
        view.backgroundColor = AppTheme.primaryBackground
        tableView.backgroundColor = AppTheme.primaryBackground
        tableView.separatorStyle = .none

        let appearance = AppTheme.navigationAppearance()
        navigationItem.standardAppearance = appearance
        navigationItem.scrollEdgeAppearance = appearance
        navigationItem.compactAppearance = appearance
        navigationController?.navigationBar.tintColor = AppTheme.primaryText
    }

    private func reloadProfileTableIfVisible() {
        guard isViewLoaded, view.window != nil else { return }
        tableView.reloadData()
    }
    
    // MARK: - Load Real User + Listener Data
    private func loadUserData() async {
        
        // 1. Fetch currently logged-in user — prefer Supabase cache (set after login)
        let user: User?
        if let supabaseUser = UserDataModelSupabase.shared.cachedCurrentUser {
            user = supabaseUser
        } else {
            user = UserDataModel.shared.getCurrentUser()
        }
        guard let user else { return }
        
        await MainActor.run {
            self.currentUser = user
            self.setupMenuItems()
        }
        
        // 2. Try to load Listener (and latest stats) from Supabase
        do {
            if let remoteListener = try await ListenerDataModelSupabase.shared.getListener(for: user.id) {
                await MainActor.run {
                    self.currentListener = remoteListener
                    self.reloadProfileTableIfVisible()
                }
                return
            }
        } catch {
            // fallback to local
        }
        
        // 3. Fallback to local listener if Supabase is unavailable
        if let listener = ListenerDataModel.shared.getListener(for: user.id) {
            
            // Recalculate stats first to ensure they match library
            ListenerDataModel.shared.recalculateListenerStats(for: listener.id)
            
            // Fetch updated listener
            if let updatedListener = ListenerDataModel.shared.getListener(for: user.id) {
                await MainActor.run {
                    self.currentListener = updatedListener
                    self.reloadProfileTableIfVisible()
                }
            }
            
        } else {
            // 4. If listener doesn't exist → create a new one
            let newListener = Listener(userId: user.id)
            ListenerDataModel.shared.createListener(newListener)
            
            // Recalculate immediately so profile stats reflect real persisted library data.
            ListenerDataModel.shared.recalculateListenerStats(for: newListener.id)
            
            if let updatedListener = ListenerDataModel.shared.getListener(for: user.id) {
                 await MainActor.run {
                     self.currentListener = updatedListener
                     self.reloadProfileTableIfVisible()
                 }
            } else {
                 await MainActor.run {
                     self.currentListener = newListener
                     self.reloadProfileTableIfVisible()
                 }
            }
        }
    }
    
    // MARK: - Setup Menu Items
    private func setupMenuItems() {
        guard let user = currentUser else {
            menuItems = []
            return
        }
        
        if user.isGuest {
            // Guest users get minimal menu: only Log In
            // Guests cannot access Following, Bookmarks, Downloads, or History (data would be lost on logout)
            menuItems = [
                ListenerMenuItem(title: "Log In", iconName: "rectangle.portrait.and.arrow.right", type: .login)
            ]
        } else {
            // Regular users get full menu
            menuItems = [
                ListenerMenuItem(title: "Settings", iconName: "gearshape.fill", type: .settings),
                ListenerMenuItem(title: "Switch to Author", iconName: "arrow.left.arrow.right", type: .switchRole),
                ListenerMenuItem(title: "Following", iconName: "person.2.fill", type: .following),
                ListenerMenuItem(title: "Bookmarks", iconName: "bookmark.fill", type: .bookmarks),
                ListenerMenuItem(title: "Listening History", iconName: "clock.arrow.circlepath", type: .listeningHistory),
                ListenerMenuItem(title: "Sign Out", iconName: "rectangle.portrait.and.arrow.right", type: .signOut)
            ]
        }
    }
    
    
    // MARK: - TableView Data Source
    
    override func numberOfSections(in tableView: UITableView) -> Int { return 1 }
    
    override func tableView(_ tableView: UITableView,
                            numberOfRowsInSection section: Int) -> Int {
        return 2 + menuItems.count   // Header + Stats + Menu
    }
    
    
    override func tableView(_ tableView: UITableView,
                            cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        
        switch indexPath.row {
            
        // MARK: - 0: Profile Header Cell
        case 0:
            let cell = tableView.dequeueReusableCell(withIdentifier: "ListenerProfileHeaderCell", for: indexPath) as! ListenerProfileHeaderCell
            
            if let user = currentUser {
                // Use the cell's optimized configure method (with caching to prevent flickering)
                cell.configure(with: user)
            }
            
            //  CAMERA TAP HANDLER
            cell.onCameraTapped = { [weak self] in
                self?.showImageOptions()
            }
            
            return cell
            
            
            
        // MARK: - 1: Listener Stats Cell
        case 1:
            let cell = tableView.dequeueReusableCell(withIdentifier: "StatsRowCell", for: indexPath) as! StatsRowCell
            
            let dataModel = ListenerDataModel.shared
            let booksCompleted = dataModel.completedCount
            let listeningSeconds = dataModel.totalListeningTimeAllTime()
            let streakDays = dataModel.currentListeningStreakDays()
            cell.configure(booksCompleted: booksCompleted, listeningSeconds: listeningSeconds, streakDays: streakDays)
            return cell
            
            
            
        // MARK: - 2+ : Menu Items
        default:
            let cell = tableView.dequeueReusableCell(withIdentifier: "ListenerMenuCell", for: indexPath) as! ListenerMenuCell
            
            let menuIndex = indexPath.row - 2
            if menuIndex >= 0 && menuIndex < menuItems.count {
                cell.configure(with: menuItems[menuIndex])
            }
            return cell
        }
    }
    
    // MARK: - FIXED HEIGHTS
    override func tableView(_ tableView: UITableView,
                            heightForRowAt indexPath: IndexPath) -> CGFloat {
        
        switch indexPath.row {
        case 0: return 120  // Profile Header Cell
        case 1: return 160  // Stats Cell (custom layout)
        default: return 70  // Menu Cells
        }
    }
    
    


    
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        
        if indexPath.row == 0 {
            showEditProfilePopup()
            return
        }
        
        let menuIndex = indexPath.row - 2
        if menuIndex < 0 || menuIndex >= menuItems.count { return }
        
        switch menuItems[menuIndex].type {
        case .settings:
            performSegue(withIdentifier: "goToSettings", sender: self)
            
        case .switchRole:
            showRoleSwitchConfirmation()
            
        case .following:
            // Block guest users from accessing Following screen
            if let user = currentUser, user.isGuest {
                showGuestFollowingAlert()
                return
            }
            performSegue(withIdentifier: "goToFollowing", sender: self)
            
        case .bookmarks:
            // Block guest users from accessing Bookmarks screen
            if let user = currentUser, user.isGuest {
                showGuestFeatureAlert(feature: "Bookmarks")
                return
            }
            performSegue(withIdentifier: "goToBookmarks", sender: self)
            
        case .downloads:
            // Block guest users from accessing Downloads screen
            if let user = currentUser, user.isGuest {
                showGuestFeatureAlert(feature: "Downloads")
                return
            }
            performSegue(withIdentifier: "goToDownloads", sender: self)
            
        case .listeningHistory:
            // Block guest users from accessing Listening History screen
            if let user = currentUser, user.isGuest {
                showGuestFeatureAlert(feature: "Listening History")
                return
            }
            performSegue(withIdentifier: "goToHistory", sender: self)
            
        case .signOut:
            showSignOutAlert()
            
        case .login:
            // For guest users, "Log In" clears guest session and navigates to login
            UserDataModelSupabase.shared.clearGuestSession()
            GuestAccessManager.shared.clearGuestAccess()
            navigateToLogin()
        }
    }
    
    // MARK: - Sign Out
    private func showSignOutAlert() {
        let alert = UIAlertController(
            title: "Sign Out",
            message: "Are you sure?",
            preferredStyle: .alert
        )

        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Sign Out", style: .destructive) { [weak self] _ in
            UserDataModel.shared.signOut()
            self?.navigateToLogin()
        })

        present(alert, animated: true)
    }
    
    private func showGuestFollowingAlert() {
        let alert = UIAlertController(
            title: "Account Required",
            message: "Sign up or log in to follow authors and see your following list",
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
    
    private func showGuestFeatureAlert(feature: String) {
        let alert = UIAlertController(
            title: "Account Required",
            message: "\(feature) are not available for guest users. Sign up for free to access all features!",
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
    
    // MARK: - Role Switch Confirmation
    private func showRoleSwitchConfirmation() {
        // Block guest users from switching to author mode
        guard let user = currentUser else { return }
        
        if user.isGuest {
            let alert = UIAlertController(
                title: "Account Required",
                message: "Sign up or log in to become an author",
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
            return
        }
        
        // Show confirmation alert first
        let alert = UIAlertController(
            title: "Switch to Author",
            message: "Do you want to switch to Author mode?",
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "No", style: .cancel))
        alert.addAction(UIAlertAction(title: "Yes", style: .default) { [weak self] _ in
            guard let self = self else { return }
            self.startAuthorVerificationFlowIfNeeded()
        })
        
        present(alert, animated: true)
    }
    
    private func startAuthorVerificationFlowIfNeeded() {
        guard let user = currentUser else { return }

        if user.hasCompletedAuthorVerification {
            AppLaunchPreferences.savePreferredRole(.author)
            switchToTabBar(for: .author)
            return
        }

        let storyboard = UIStoryboard(name: "AuthorHome", bundle: nil)
        guard let identityVC = storyboard.instantiateViewController(
            withIdentifier: "IdentityVerificationViewController"
        ) as? IdentityVerificationViewController else {
            return
        }

        identityVC.dataStorage = AuthorDataModel.shared
        identityVC.isFromListenerSwitchFlow = true

        let navController = UINavigationController(rootViewController: identityVC)
        navController.modalPresentationStyle = .fullScreen
        present(navController, animated: true)
    }
    
    private func navigateToLogin() {
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        
        // Get the initial view controller (Login Screen)
        guard let loginVC = storyboard.instantiateInitialViewController() else {
            return
        }
        
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = windowScene.windows.first {
            window.rootViewController = loginVC
            UIView.transition(with: window, duration: 0.3, options: .transitionCrossDissolve, animations: nil)
        }
    }
    
    // MARK: - Role Switching
    private func switchToTabBar(for role: UserRole) {
        // Ensure mini player is closed when switching app roles.
        AudioPlayerManager.shared.clearPlayback()

        // Get the Main storyboard explicitly (not the current view controller's storyboard)
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        
        let newTabBarController: UITabBarController?
        
        switch role {
        case .author:
            // Switch to Author TabBar
            newTabBarController = storyboard.instantiateViewController(withIdentifier: "AuthorTabBarController") as? AuthorTabBarController
            
        case .listener:
            // Already in Listener TabBar, no need to switch
            return
            
        case .admin:
            // Admin has separate interface, no tab bar switch
            return
        }
        
        guard let tabBarController = newTabBarController else { return }
        
        // Select the profile tab (usually the last tab, index 3)
        tabBarController.selectedIndex = 3
        AppLaunchPreferences.savePreferredTabIndex(3, for: role)
        
        // Get the window and set the new root view controller
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = windowScene.windows.first {
            if #available(iOS 13.0, *) {
                window.overrideUserInterfaceStyle = .dark
                tabBarController.overrideUserInterfaceStyle = .dark
                tabBarController.tabBar.overrideUserInterfaceStyle = .dark
            }
            window.rootViewController = tabBarController
            
            // Add a smooth transition
            UIView.transition(with: window, duration: 0.3, options: .transitionCrossDissolve, animations: nil)
        }
    }

    // MARK: - Edit Profile Popup

    private func showEditProfilePopup() {
        // Block guest users from editing profile
        guard let user = currentUser, !user.isGuest else {
            return
        }
        
        let vc = EditProfileViewController()
        navigationController?.pushViewController(vc, animated: true)
    }

    // MARK: - Image Picker & Camera
    func showImageOptions() {
        // Block guest users from uploading profile photos
        guard let user = currentUser, !user.isGuest else {
            return
        }
        
        let alert = UIAlertController(title: "Profile Photo",
                                      message: "Choose option",
                                      preferredStyle: .actionSheet)

        if UIImagePickerController.isSourceTypeAvailable(.camera) {
            alert.addAction(UIAlertAction(title: "Take Photo", style: .default) { _ in
                self.openCamera()
            })
        }

        alert.addAction(UIAlertAction(title: "Choose from Gallery", style: .default) { _ in
            self.openGallery()
        })

        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))

        // Setup for iPad (popover) to avoid presentation crashes.
        if let popoverController = alert.popoverPresentationController {
            popoverController.sourceView = self.view
            popoverController.sourceRect = CGRect(
                x: self.view.bounds.midX,
                y: self.view.bounds.midY,
                width: 0,
                height: 0
            )
            popoverController.permittedArrowDirections = []
        }

        present(alert, animated: true)
    }

    func openCamera() {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = self
        picker.allowsEditing = true
        present(picker, animated: true)
    }

    func openGallery() {
        let picker = UIImagePickerController()
        picker.sourceType = .photoLibrary
        picker.delegate = self
        picker.allowsEditing = true
        present(picker, animated: true)
    }

    // MARK: - UIImagePickerControllerDelegate
    func imagePickerController(_ picker: UIImagePickerController,
                               didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {

        guard let image = info[.editedImage] as? UIImage ?? info[.originalImage] as? UIImage else {
            dismiss(animated: true)
            return
        }

        // Update UI immediately
        if let cell = tableView.cellForRow(at: IndexPath(row: 0, section: 0)) as? ListenerProfileHeaderCell {
            cell.profileImageView.image = image
        }

        dismiss(animated: true)

        // Upload to Supabase Storage and persist URL to DB
        guard let userId = currentUser?.id else { return }
        let previousImageURL = currentUser?.profileImageURL
        ListenerProfileHeaderCell.invalidateCachedImage(for: previousImageURL)
        Task { [weak self] in
            guard let self else { return }
            do {
                let publicURL = try await SupabaseDataService.shared.uploadProfileImage(image, userId: userId)
                // Patch only profile_image_url — avoids missing-column errors
                try await SupabaseDataService.shared.updateProfileImageURL(userId: userId, url: publicURL)
                // Update cached user so both Author and Listener profiles see the new photo
                if var user = self.currentUser {
                    user.profileImageURL = publicURL
                    UserDataModelSupabase.shared.setCurrentUser(user)
                    self.currentUser = user
                }
                // No need to reload row - image is already set above and will be cached
            } catch {
                await MainActor.run {
                    self.showProfileImageUpdateFailedAlert(message: error.localizedDescription)
                }
            }
        }
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        dismiss(animated: true)
    }

    private func showProfileImageUpdateFailedAlert(message: String) {
        let alert = UIAlertController(
            title: "Profile Photo Update Failed",
            message: message,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }

}
