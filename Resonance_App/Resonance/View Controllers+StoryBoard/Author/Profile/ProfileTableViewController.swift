//import UIKit
//
//class ProfileTableViewController: UITableViewController {
//
//    // MARK: - Data
//    var currentUser: User?
//    var currentAuthor: Author?
//
//    private var menuItems: [MenuItem] = []
//
//    // MARK: - Lifecycle
//    override func viewDidLoad() {
//        super.viewDidLoad()
//
//        tableView.separatorStyle = .none
//        tableView.showsVerticalScrollIndicator = false
//        tableView.backgroundColor = UIColor(red: 11/255, green: 17/255, blue: 24/255, alpha: 1)
//
//        loadUserData()
//        setupMenuItems()
//    }
//
//    override func viewWillAppear(_ animated: Bool) {
//        super.viewWillAppear(animated)
//        loadUserData()
//        tableView.reloadData()
//    }
//
//    // MARK: - Data Loading
//    private func loadUserData() {
//        guard let user = UserDataModel.shared.getCurrentUser() else { return }
//        currentUser = user
//
//        if let author = AuthorDataModel.shared.getAuthor(for: user.id) {
//            currentAuthor = author
//        } else {
//            let newAuthor = Author(
//                userId: user.id,
//                penName: user.fullName,
//                bio: "",
//                genres: []
//            )
//            AuthorDataModel.shared.createAuthor(newAuthor)
//            currentAuthor = newAuthor
//        }
//    }
//
//    private func setupMenuItems() {
//        menuItems = [
//            MenuItem(title: "Settings", iconName: "gearshape.fill", type: .settings),
//            MenuItem(title: "My Books", iconName: "book.fill", type: .myBooks),
//            MenuItem(title: "Audience Insights", iconName: "chart.bar.fill", type: .audienceInsights),
//            MenuItem(title: "Sign Out", iconName: "rectangle.portrait.and.arrow.right.fill", type: .signOut)
//        ]
//    }
//
//    // MARK: - TableView DataSource
//    override func numberOfSections(in tableView: UITableView) -> Int {
//        return 1
//    }
//
//    override func tableView(_ tableView: UITableView,
//                            numberOfRowsInSection section: Int) -> Int {
//        return 3 + menuItems.count
//    }
//
//    override func tableView(_ tableView: UITableView,
//                            cellForRowAt indexPath: IndexPath) -> UITableViewCell {
//
//        switch indexPath.row {
//
//        case 0:
//            let cell = tableView.dequeueReusableCell(withIdentifier: "SegmentCell", for: indexPath) as! SegmentCell
//            if let user = currentUser {
//                cell.updateSegment(for: user.role)
//            }
//            
//            // Handle role switching
//            cell.onRoleChanged = { [weak self] newRole in
//                guard let self = self, var user = self.currentUser else { return }
//                
//                // Update user role
//                user.role = newRole
//                UserDataModel.shared.updateUser(user)
//                self.currentUser = user
//                
//                // Switch to appropriate tab bar
//                self.switchToTabBar(for: newRole)
//            }
//            
//            return cell
//
//        case 1:
//            let cell = tableView.dequeueReusableCell(withIdentifier: "ProfileHeaderCell", for: indexPath) as! ProfileHeaderCell
//            if let user = currentUser {
//                cell.nameLabel.text = user.fullName
//                cell.emailLabel.text = user.email
//            }
//            return cell
//
//        case 2:
//            let cell = tableView.dequeueReusableCell(withIdentifier: "AuthorStatsCell", for: indexPath) as! AuthorStatsCell
//            if let author = currentAuthor {
//                cell.configure(
//                    booksPublished: author.books.filter { $0.status == .published }.count,
//                    totalListeners: author.analytics?.totalListeners ?? 0,
//                    averageRating: author.analytics?.averageRating ?? 0
//                )
//            }
//            return cell
//
//        default:
//            let cell = tableView.dequeueReusableCell(withIdentifier: "MenuCell", for: indexPath) as! MenuCell
//            let menuIndex = indexPath.row - 3
//            cell.configure(with: menuItems[menuIndex])
//            return cell
//        }
//    }
//
//    // MARK: - Heights
//    override func tableView(_ tableView: UITableView,
//                            heightForRowAt indexPath: IndexPath) -> CGFloat {
//        switch indexPath.row {
//        case 0: return 80
//        case 1: return 140
//        case 2: return 160
//        default: return 70
//        }
//    }
//
//    // MARK: - Navigation (THIS IS THE KEY PART)
//    override func tableView(_ tableView: UITableView,
//                            didSelectRowAt indexPath: IndexPath) {
//
//        tableView.deselectRow(at: indexPath, animated: true)
//
//        let menuIndex = indexPath.row - 3
//        if menuIndex < 0 || menuIndex >= menuItems.count { return }
//
//        switch menuItems[menuIndex].type {
//
//        case .settings:
//            performSegue(withIdentifier: "goToSettings", sender: self)
//
//        case .myBooks:
//            performSegue(withIdentifier: "goToMyBooks", sender: self)
//
////        case .audienceInsights:
////            performSegue(withIdentifier: "goToInsights", sender: self)
//
//        case .signOut:
//            showSignOutAlert()
//
//        default:
//            break
//        }
//    }
//
//    // MARK: - Prepare
//    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
//
//        if segue.identifier == "goToMyBooks" {
//            let vc = segue.destination as! MyBooksTableViewController
//            //vc.author = currentAuthor
//        }
//    }
//
//    // MARK: - Sign Out
//    private func showSignOutAlert() {
//        let alert = UIAlertController(
//            title: "Sign Out",
//            message: "Are you sure?",
//            preferredStyle: .alert
//        )
//
//        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
//        alert.addAction(UIAlertAction(title: "Sign Out", style: .destructive) { _ in
//            UserDataModel.shared.signOut()
//        })
//
//        present(alert, animated: true)
//    }
//    
//    // MARK: - Role Switching
//    private func switchToTabBar(for role: UserRole) {
//        // Only switch if role is different
//        guard role != .author else { return }
//        
//        // Use the shared TabBarSwitcher utility
//        TabBarSwitcher.switchToTabBar(for: role, from: self, profileTabIndex: 3)
//    }
//}


import UIKit

class ProfileTableViewController: UITableViewController, UIImagePickerControllerDelegate, UINavigationControllerDelegate {

    // MARK: - Data
    var currentUser: User?
    var currentAuthor: Author?

    private var menuItems: [MenuItem] = []
    
    // Real-time analytics
    private var realFollowerCount: Int = 0
    private var realTotalListeners: Int = 0
    private var realAverageRating: Double = 0.0

    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()

        loadUserData()
        setupMenuItems()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        loadUserData()
        tableView.reloadData()
    }

    // MARK: - Data Loading
    private func loadUserData() {
        // Prefer Supabase-backed user (set after login); fall back to local model
        let user: User?
        if let supabaseUser = UserDataModelSupabase.shared.cachedCurrentUser {
            user = supabaseUser
        } else {
            user = UserDataModel.shared.getCurrentUser()
        }
        guard let user else { return }
        currentUser = user

        currentAuthor = AuthorDataModel.shared.getAuthor(for: user.id)

        Task {
            do {
                let supabaseAuthor = try await AuthorDataModelSupabase.shared.resolveBestAuthorMatch(
                    for: user,
                    localAuthor: self.currentAuthor,
                    allowCreate: false
                )
                if let supabaseAuthor {
                    AuthorDataModel.shared.replaceLocalAuthor(for: user.id, with: supabaseAuthor)
                    
                    // Fetch real-time analytics
                    self.realFollowerCount = try await AuthorDataModelSupabase.shared.getFollowerCount(authorId: supabaseAuthor.id)
                    self.realTotalListeners = try await AuthorDataModelSupabase.shared.getAuthorPublishedBookListenersTotal(authorId: supabaseAuthor.id)
                    
                    // Calculate average rating from published books
                    let books = try await AuthorDataModelSupabase.shared.getAllBooks(for: supabaseAuthor.id)
                    let publishedBooks = books.filter { $0.status == .published }
                    let ratedBooks = publishedBooks.filter { $0.averageRating > 0 }
                    self.realAverageRating = ratedBooks.isEmpty
                        ? 0.0
                        : ratedBooks.reduce(0.0) { $0 + $1.averageRating } / Double(ratedBooks.count)
                } else {
                }

                await MainActor.run {
                    self.currentAuthor = AuthorDataModel.shared.getAuthor(for: user.id)
                    self.refreshProfileRows()
                }
            } catch {
            }
        }
    }

    private func refreshProfileRows() {
        guard isViewLoaded, view.window != nil else { return }

        guard tableView.numberOfSections > 0 else {
            tableView.reloadData()
            return
        }

        let rowCount = tableView.numberOfRows(inSection: 0)
        guard rowCount >= 2 else {
            tableView.reloadData()
            return
        }

        tableView.reloadRows(at: [IndexPath(row: 0, section: 0), IndexPath(row: 1, section: 0)], with: .none)
    }

    private func setupMenuItems() {
        menuItems = [
            MenuItem(title: "Settings", iconName: "gearshape.fill", type: .settings),
            MenuItem(title: "Switch to Listener", iconName: "arrow.left.arrow.right", type: .switchRole),
            MenuItem(title: "My Books", iconName: "book.fill", type: .myBooks),
            MenuItem(title: "My Recordings", iconName: "mic.fill", type: .myRecordings),
            MenuItem(title: "My Followers", iconName: "person.2.fill", type: .followers),
            MenuItem(title: "Sign Out", iconName: "rectangle.portrait.and.arrow.right.fill", type: .signOut)
        ]
    }

    // MARK: - TableView DataSource
    override func numberOfSections(in tableView: UITableView) -> Int {
        return 1
    }

    override func tableView(_ tableView: UITableView,
                            numberOfRowsInSection section: Int) -> Int {
        return 2 + menuItems.count
    }

    override func tableView(_ tableView: UITableView,
                            cellForRowAt indexPath: IndexPath) -> UITableViewCell {

        switch indexPath.row {

        case 0:
            let cell = tableView.dequeueReusableCell(withIdentifier: "ProfileHeaderCell", for: indexPath) as! ProfileHeaderCell
            if let user = currentUser {
                // Use the cell's optimized configure method (with caching to prevent flickering)
                cell.configure(with: user)
            }
            
            // Allow programmatic tap handling since the cell might not have a closure
            cell.cameraButton.addTarget(self, action: #selector(cameraTapped(_:)), for: .touchUpInside)
            
            return cell

        case 1:
            let cell = tableView.dequeueReusableCell(withIdentifier: "AuthorStatsCell", for: indexPath) as! AuthorStatsCell
            if let author = currentAuthor {
                cell.configure(
                    booksPublished: author.books.filter { $0.status == .published }.count,
                    totalListeners: realTotalListeners,
                    averageRating: realAverageRating
                )
            } else {
                cell.applyLoadingDefaults()
            }
            return cell

        default:
            let cell = tableView.dequeueReusableCell(withIdentifier: "MenuCell", for: indexPath) as! MenuCell
            let menuIndex = indexPath.row - 2
            cell.configure(with: menuItems[menuIndex])
            return cell
        }
    }

    // MARK: - Heights
    override func tableView(_ tableView: UITableView,
                            heightForRowAt indexPath: IndexPath) -> CGFloat {
        switch indexPath.row {
        case 0: return 120
        case 1: return 160
        default: return 70
        }
    }

    // MARK: - Navigation (THIS IS THE KEY PART)
    override func tableView(_ tableView: UITableView,
                            didSelectRowAt indexPath: IndexPath) {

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

        case .myBooks:
            performSegue(withIdentifier: "goToMyBooks", sender: self)
            
        case .myRecordings:
            let recordingsVC = MyRecordingsViewController()
            navigationController?.pushViewController(recordingsVC, animated: true)
            
        case .followers:
            let followersVC = AuthorFollowersViewController()
            followersVC.authorIdOverride = currentAuthor?.id
            navigationController?.pushViewController(followersVC, animated: true)

        case .signOut:
            showSignOutAlert()

        default:
            break
        }
    }

    // MARK: - Prepare
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {

        if segue.identifier == "goToMyBooks" {
            //vc.author = currentAuthor
        }
    }

    // MARK: - Edit Profile Popup

    private func showEditProfilePopup() {
        let vc = EditProfileViewController()
        navigationController?.pushViewController(vc, animated: true)
    }

    private func saveProfileInfo(name: String, penName: String) {
        Task { [weak self] in
            guard let self else { return }
            do {
                if var user = self.currentUser {
                    user.fullName = name
                    try await UserDataModelSupabase.shared.updateUser(user)
                    self.currentUser = user
                    UserDataModelSupabase.shared.setCurrentUser(user)
                }
                if var author = self.currentAuthor {
                    author.penName = penName
                    try await AuthorDataModelSupabase.shared.updateAuthor(author)
                    self.currentAuthor = author
                }
                await MainActor.run { self.refreshProfileRows() }
            } catch {
            }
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
    
    // MARK: - Role Switch Confirmation
    private func showRoleSwitchConfirmation() {
        let alert = UIAlertController(
            title: "Switch to Listener",
            message: "Do you want to switch to Listener mode?",
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Switch", style: .default) { [weak self] _ in
            guard let self = self else { return }
            // UI mode switch only. Do not mutate persistent DB role.
            AppLaunchPreferences.savePreferredRole(.listener)

            // Switch to Listener tab bar
            self.switchToTabBar(for: .listener)
        })
        
        present(alert, animated: true)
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
        case .listener:
            // Switch to Listener TabBar
            newTabBarController = storyboard.instantiateViewController(withIdentifier: "ListenerTabBarController") as? ListenerTabBarController
            
        case .author:
            // Already in Author TabBar, no need to switch
            return
            
        case .admin:
            // Admin has separate interface, no tab bar switch
            return
        }
        
        guard let tabBarController = newTabBarController else { return }
        
        // Select the profile tab (usually the last tab, index 3)
        tabBarController.selectedIndex = 3
        
        // Get the window and set the new root view controller
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = windowScene.windows.first {
            window.rootViewController = tabBarController
            
            // Add a smooth transition
            UIView.transition(with: window, duration: 0.3, options: .transitionCrossDissolve, animations: nil)
        }
    }

    // MARK: - Image Picker & Camera
    
    @objc func cameraTapped(_ sender: UIButton) {
        showImageOptions()
    }
    
    func showImageOptions() {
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
        
        // Setup for iPad (popover)
        if let popoverController = alert.popoverPresentationController {
             // If triggered by button
             // popoverController.sourceView = sender as? UIView
             // popoverController.sourceRect = (sender as? UIView)?.bounds ?? CGRect.zero
            
             // Fallback to center of view
             popoverController.sourceView = self.view
             popoverController.sourceRect = CGRect(x: self.view.bounds.midX, y: self.view.bounds.midY, width: 0, height: 0)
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
        if let cell = tableView.cellForRow(at: IndexPath(row: 0, section: 0)) as? ProfileHeaderCell {
            cell.profileImageView.image = image
        }

        dismiss(animated: true)

        // Upload to Supabase Storage and persist URL to DB
        guard let userId = currentUser?.id else { return }
        let previousImageURL = currentUser?.profileImageURL
        ProfileHeaderCell.invalidateCachedImage(for: previousImageURL)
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
