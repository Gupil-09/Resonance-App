import UIKit

class LoginViewController: UIViewController, UITextFieldDelegate, UIGestureRecognizerDelegate {
    
    // MARK: - IBOutlets
    @IBOutlet weak var logoImageView: UIImageView!
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var subtitleLabel: UILabel!
    @IBOutlet weak var cardView: UIView!
    @IBOutlet weak var formStackView: UIStackView!
    @IBOutlet weak var emailTextField: UITextField!
    @IBOutlet weak var passwordTextField: UITextField!
    @IBOutlet weak var loginButton: UIButton!
    @IBOutlet weak var signUpButton: UIButton!
    @IBOutlet weak var forgotPasswordButton: UIButton!
    
    // Guest button (created programmatically)
    private var continueAsGuestButton: UIButton!
    
    private var keyboardShift: CGFloat = 0
    private var originalTransform: CGAffineTransform = .identity
    private let darkFieldColor = UIColor(red: 30/255, green: 40/255, blue: 45/255, alpha: 1.0)
    private let accentColor = UIColor(red: 64/255, green: 224/255, blue: 208/255, alpha: 1.0)
    private let activityIndicator = UIActivityIndicatorView(style: .large)

    private func styleLinkActionButton(_ button: UIButton) {
        button.backgroundColor = .clear
        button.setTitleColor(accentColor, for: .normal)
        button.titleLabel?.font = UIFont.systemFont(ofSize: 15, weight: .semibold)
        button.layer.cornerRadius = 0
        button.layer.borderWidth = 0
        button.layer.borderColor = UIColor.clear.cgColor
        if #available(iOS 15.0, *) {
            var config = button.configuration ?? UIButton.Configuration.plain()
            config.baseForegroundColor = accentColor
            config.background.backgroundColor = .clear
            config.contentInsets = .zero
            button.configuration = config
        } else {
            button.contentEdgeInsets = .zero
        }
    }

    // MARK: - Lifecycle
        override func viewDidLoad() {
            super.viewDidLoad()
            setupUI()
            setupTextFields()
            addPasswordToggleButton()
            addDismissKeyboardGesture()
            setupGuestButton()
            originalTransform = view.transform
        }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        NotificationCenter.default.addObserver(self, selector: #selector(handleKeyboardWillShow(_:)), name: UIResponder.keyboardWillShowNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleKeyboardWillHide(_:)), name: UIResponder.keyboardWillHideNotification, object: nil)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        NotificationCenter.default.removeObserver(self, name: UIResponder.keyboardWillShowNotification, object: nil)
        NotificationCenter.default.removeObserver(self, name: UIResponder.keyboardWillHideNotification, object: nil)
        resetKeyboardShift(animated: false)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        [emailTextField, passwordTextField].forEach { field in
            guard let field else { return }
            enforceDarkTextFieldAppearance(field)
        }
    }
        
        private func addDismissKeyboardGesture() {
            let tapGesture = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
            tapGesture.cancelsTouchesInView = false // let buttons still receive touches
            tapGesture.delegate = self
            view.addGestureRecognizer(tapGesture)
        }
        
        private func setupUI() {
            logoImageView.image = UIImage(systemName: "headphones.circle.fill")
            logoImageView.tintColor = UIColor(red: 64/255, green: 224/255, blue: 208/255, alpha: 1.0)
            logoImageView.contentMode = .scaleAspectFit
            cardView.layer.cornerRadius = 16
            cardView.layer.shadowColor = UIColor.black.cgColor
            cardView.layer.shadowOpacity = 0.3
            cardView.layer.shadowOffset = CGSize(width: 0, height: 4)
            cardView.layer.shadowRadius = 12
            loginButton.backgroundColor = accentColor
            loginButton.setTitleColor(.black, for: .normal)
            loginButton.layer.cornerRadius = 12
            loginButton.titleLabel?.font = UIFont.boldSystemFont(ofSize: 17)
            signUpButton.setTitleColor(accentColor, for: .normal)
            signUpButton.backgroundColor = .clear
            styleLinkActionButton(forgotPasswordButton)
            activityIndicator.hidesWhenStopped = true
            activityIndicator.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(activityIndicator)
            NSLayoutConstraint.activate([
                activityIndicator.centerXAnchor.constraint(equalTo: view.centerXAnchor),
                activityIndicator.centerYAnchor.constraint(equalTo: view.centerYAnchor)
            ])
        }
        
        private func setupTextFields() {
            let textFields = [emailTextField, passwordTextField]
            for textField in textFields {
                guard let tf = textField else { continue }
                tf.backgroundColor = darkFieldColor
                tf.layer.backgroundColor = darkFieldColor.cgColor
                tf.layer.cornerRadius = 10
                tf.borderStyle = .none
                tf.textColor = .white
                tf.autocorrectionType = .no
                tf.autocapitalizationType = .none
                tf.delegate = self  // Set delegate
                tf.returnKeyType = .done  // Add done button on keyboard
                let paddingView = UIView(frame: CGRect(x: 0, y: 0, width: 16, height: tf.frame.height))
                tf.leftView = paddingView
                tf.leftViewMode = .always
                if let placeholder = tf.placeholder {
                    tf.attributedPlaceholder = NSAttributedString(
                        string: placeholder,
                        attributes: [.foregroundColor: UIColor(red: 156/255, green: 163/255, blue: 175/255, alpha: 0.7)]
                    )
                }
                tf.addTarget(self, action: #selector(textFieldEditingChanged(_:)), for: .editingChanged)
                enforceDarkTextFieldAppearance(tf)
            }
            emailTextField.keyboardType = .emailAddress
            emailTextField.textContentType = .emailAddress
            passwordTextField.isSecureTextEntry = true
            passwordTextField.textContentType = .oneTimeCode
        }

        func textFieldDidBeginEditing(_ textField: UITextField) {
            enforceDarkTextFieldAppearance(textField)
        }

        func textFieldDidEndEditing(_ textField: UITextField) {
            enforceDarkTextFieldAppearance(textField)
        }

        @objc private func textFieldEditingChanged(_ textField: UITextField) {
            enforceDarkTextFieldAppearance(textField)
            DispatchQueue.main.async { [weak self, weak textField] in
                guard let self, let textField else { return }
                self.enforceDarkTextFieldAppearance(textField)
            }
        }

        private func enforceDarkTextFieldAppearance(_ textField: UITextField) {
            textField.backgroundColor = darkFieldColor
            textField.layer.backgroundColor = darkFieldColor.cgColor
            textField.subviews.forEach { scrubAutofillBackground(from: $0) }
        }

        private func scrubAutofillBackground(from view: UIView) {
            let className = String(describing: type(of: view)).lowercased()
            if className.contains("background") || className.contains("fill") {
                view.backgroundColor = .clear
                view.layer.backgroundColor = UIColor.clear.cgColor
            }
            view.subviews.forEach { scrubAutofillBackground(from: $0) }
        }
        
        private func addPasswordToggleButton() {
            guard let passwordTextField = passwordTextField else { return }
            let button = UIButton(type: .custom)
            button.setImage(UIImage(systemName: "eye.fill"), for: .normal)
            button.setImage(UIImage(systemName: "eye.slash.fill"), for: .selected)
            button.tintColor = UIColor(red: 156/255, green: 163/255, blue: 175/255, alpha: 0.7)
            button.frame = CGRect(x: 0, y: 0, width: 40, height: 30)
            button.addTarget(self, action: #selector(togglePasswordVisibility(_:)), for: .touchUpInside)
            let containerView = UIView(frame: CGRect(x: 0, y: 0, width: 50, height: 30))
            button.center = containerView.center
            containerView.addSubview(button)
            passwordTextField.rightView = containerView
            passwordTextField.rightViewMode = .always
        }
        
        @objc private func togglePasswordVisibility(_ sender: UIButton) {
            sender.isSelected.toggle()
            passwordTextField.isSecureTextEntry.toggle()
        }
        
        private func setupGuestButton() {
            // Create "Continue as Guest" button
            continueAsGuestButton = UIButton(type: .system)
            continueAsGuestButton.setTitle("Continue as Guest", for: .normal)
            styleLinkActionButton(continueAsGuestButton)
            continueAsGuestButton.addTarget(self, action: #selector(continueAsGuestTapped), for: .touchUpInside)
            
            // Add to view hierarchy
            view.addSubview(continueAsGuestButton)
            continueAsGuestButton.translatesAutoresizingMaskIntoConstraints = false
            
            // Position below the signUpButton
            NSLayoutConstraint.activate([
                continueAsGuestButton.topAnchor.constraint(equalTo: signUpButton.bottomAnchor, constant: 12),
                continueAsGuestButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
                continueAsGuestButton.heightAnchor.constraint(equalToConstant: 44)
            ])
        }
        
        @objc private func continueAsGuestTapped() {
            loginAsGuest()
        }
        
        @objc private func dismissKeyboard() {
            view.endEditing(true)
        }
        
        // Extra safety: catch any tap that slips past the gesture recognizer
        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            super.touchesBegan(touches, with: event)
            view.endEditing(true)
        }

    // MARK: - Keyboard handling
    @objc private func handleKeyboardWillShow(_ notification: Notification) {
        guard let info = notification.userInfo,
              let frameValue = info[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue else { return }
        
        let keyboardFrameInView = view.convert(frameValue.cgRectValue, from: nil)
        let responderView: UIView = findFirstResponder(in: view) ?? loginButton ?? view
        let responderFrame = responderView.convert(responderView.bounds, to: view)
        
        let overlap = responderFrame.maxY - keyboardFrameInView.origin.y + 16 // add padding
        let neededShift = max(CGFloat(0), overlap)
        
        applyKeyboardShift(-neededShift, notification: notification)
    }
    
    @objc private func handleKeyboardWillHide(_ notification: Notification) {
        resetKeyboardShift(animated: true, notification: notification)
    }
    
    private func applyKeyboardShift(_ shift: CGFloat, notification: Notification) {
        guard keyboardShift != shift else { return }
        keyboardShift = shift
        
        let duration = (notification.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? NSNumber)?.doubleValue ?? 0.25
        let curveRaw = (notification.userInfo?[UIResponder.keyboardAnimationCurveUserInfoKey] as? NSNumber)?.intValue ?? UIView.AnimationCurve.easeInOut.rawValue
        let options = UIView.AnimationOptions(rawValue: UInt(curveRaw << 16))
        
        UIView.animate(withDuration: duration, delay: 0, options: options, animations: {
            self.view.transform = self.originalTransform.translatedBy(x: 0, y: shift)
        })
    }
    
    private func resetKeyboardShift(animated: Bool, notification: Notification? = nil) {
        keyboardShift = 0
        let duration = animated ? ((notification?.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? NSNumber)?.doubleValue ?? 0.2) : 0
        let curveRaw = (notification?.userInfo?[UIResponder.keyboardAnimationCurveUserInfoKey] as? NSNumber)?.intValue ?? UIView.AnimationCurve.easeInOut.rawValue
        let options = UIView.AnimationOptions(rawValue: UInt(curveRaw << 16))
        
        UIView.animate(withDuration: duration, delay: 0, options: options, animations: {
            self.view.transform = self.originalTransform
        })
    }
    
    private func findFirstResponder(in view: UIView) -> UIView? {
        if view.isFirstResponder { return view }
        for subview in view.subviews {
            if let responder = findFirstResponder(in: subview) {
                return responder
            }
        }
        return nil
    }
    
        // MARK: - UITextFieldDelegate
        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            textField.resignFirstResponder()
            return true
        }
        
        // MARK: - UIGestureRecognizerDelegate
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            // Allow gesture to work, but not on buttons or text fields
            return !(touch.view is UIButton || touch.view is UITextField)
        }
        
        
        // MARK: - Forgot Password
        
        @IBAction func forgotPasswordTapped(_ sender: UIButton) {
            let alert = UIAlertController(
                title: "Reset Password",
                message: "Enter your email address. We'll send you a link to reset your password.",
                preferredStyle: .alert
            )
            alert.addTextField { textField in
                textField.placeholder = "Email"
                textField.keyboardType = .emailAddress
                textField.autocapitalizationType = .none
                textField.autocorrectionType = .no
                textField.spellCheckingType = .no
                textField.textContentType = .emailAddress
                textField.text = self.emailTextField.text  // pre-fill if already typed
            }
            alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
            alert.addAction(UIAlertAction(title: "Send Reset Link", style: .default) { [weak self] _ in
                guard let email = alert.textFields?.first?.text, !email.isEmpty else {
                    self?.showAlert(message: "Please enter a valid email address.")
                    return
                }
                self?.sendPasswordReset(email: email)
            })
            present(alert, animated: true)
        }
        
        private func sendPasswordReset(email: String) {
            let normalizedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !normalizedEmail.isEmpty else {
                showAlert(message: "Please enter a valid email address.")
                return
            }

#if DEBUG
            print("[ForgotPasswordDebug][LoginVC] requested reset for email=\(normalizedEmail)")
#endif

            setLoading(true)
            Task {
                do {
                    let accountExists = try await SupabaseAuthService.shared.canResetPassword(for: normalizedEmail)
                    guard accountExists else {
#if DEBUG
                        print("[ForgotPasswordDebug][LoginVC] blocked reset, no account for email=\(normalizedEmail)")
#endif
                        await MainActor.run {
                            self.setLoading(false)
                            self.showAlert(message: "No account found with this email. Please sign up first.")
                        }
                        return
                    }

#if DEBUG
                    print("[ForgotPasswordDebug][LoginVC] account exists, sending reset email=\(normalizedEmail)")
#endif
                    try await SupabaseAuthService.shared.resetPassword(email: normalizedEmail)
                    await MainActor.run {
                        self.setLoading(false)
                        self.showAlert(message: "Password reset link sent! Check your email inbox (including spam folder).")
                    }
#if DEBUG
                    print("[ForgotPasswordDebug][LoginVC] reset link request completed email=\(normalizedEmail)")
#endif
                } catch {
#if DEBUG
                    print("[ForgotPasswordDebug][LoginVC] reset failed email=\(normalizedEmail) error=\(error.localizedDescription)")
#endif
                    await MainActor.run {
                        self.setLoading(false)
                        self.showAlert(message: "Failed to send reset link: \(error.localizedDescription)")
                    }
                }
            }
        }
        
        // MARK: - Actions
        @IBAction func loginTapped(_ sender: UIButton) {
            guard let email = emailTextField.text, !email.isEmpty,
                  let password = passwordTextField.text, !password.isEmpty else {
                showAlert(message: "Please fill in all fields")
                return
            }
            
        // Disable button to prevent double-tap
        setLoading(true)
        
        // Use Supabase Auth for all login flows
        Task {
            do {
                // Ensure stale session/account state from a previous user does not
                // survive a fresh login attempt.
                await UserDataModelSupabase.shared.signOut()

                let user = try await SupabaseAuthService.shared.signIn(email: email, password: password)
                UserDataModelSupabase.shared.setCurrentUser(user)
                let startupRole = await self.resolvedRoleAfterLogin(for: user)
                
                await MainActor.run {
                    self.setLoading(false)
                    self.navigateToTabBar(for: startupRole)
                }
            } catch {
                await MainActor.run {
                    self.setLoading(false)
                    // Show the actual Supabase error so we can diagnose it
                    self.showAlert(message: "Login failed: \(error.localizedDescription)")
                }
            }
        }
        }

        private func resolvedRoleAfterLogin(for user: User) async -> UserRole {
            // Guest users are always listeners with no role switching
            if user.isGuest {
                return .listener
            }
            
            if user.email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "iamramanjot444@gmail.com" {
                _ = await AdminDataModel.shared.ensureAdminRecordExists(for: user)
                return .admin
            }
            guard user.role != .admin else {
                _ = await AdminDataModel.shared.ensureAdminRecordExists(for: user)
                return .admin
            }

            let hasAuthorAccess: Bool
            if user.role == .author || user.hasCompletedAuthorVerification {
                hasAuthorAccess = true
            } else if let localAuthor = AuthorDataModel.shared.getAuthor(for: user.id),
                      localAuthor.userId == user.id {
                // Offline-safe fallback: if the local cache already contains an
                // owned author row for this user, keep author access.
                hasAuthorAccess = true
            } else if let author = try? await AuthorDataModelSupabase.shared.getAuthor(for: user.id),
                      author.userId == user.id {
                hasAuthorAccess = true
            } else {
                hasAuthorAccess = false
            }

            if hasAuthorAccess {
                if user.role == .author, !user.hasCompletedAuthorVerification {
                    return .author
                }
                let preferred = AppLaunchPreferences.preferredRole(for: user.id, fallback: .author)
                return preferred == .listener ? .listener : .author
            }

            return .listener
        }

        private func setLoading(_ isLoading: Bool) {
            loginButton.isEnabled = !isLoading
            forgotPasswordButton.isEnabled = !isLoading
            signUpButton.isEnabled = !isLoading
            continueAsGuestButton?.isEnabled = !isLoading
            view.isUserInteractionEnabled = !isLoading
            if isLoading {
                activityIndicator.startAnimating()
            } else {
                activityIndicator.stopAnimating()
            }
        }
        
        private func navigateToTabBar(for role: UserRole) {
            let storyboard = UIStoryboard(name: "Main", bundle: nil)

            switch role {
            case .author:
                guard let tabBar = storyboard.instantiateViewController(withIdentifier: "AuthorTabBarController") as? AuthorTabBarController,
                      let window = view.window else { return }
                let preferredIndex = AppLaunchPreferences.preferredTabIndex(for: .author, fallback: 0)
                let maxIndex = (tabBar.viewControllers?.count ?? 1) - 1
                tabBar.selectedIndex = min(max(preferredIndex, 0), max(maxIndex, 0))
                if #available(iOS 13.0, *) {
                    window.overrideUserInterfaceStyle = .dark
                    tabBar.overrideUserInterfaceStyle = .dark
                    tabBar.tabBar.overrideUserInterfaceStyle = .dark
                }
                window.rootViewController = tabBar
                UIView.transition(with: window, duration: 0.3, options: .transitionCrossDissolve, animations: nil)

            case .listener:
                guard let tabBar = storyboard.instantiateViewController(withIdentifier: "ListenerTabBarController") as? ListenerTabBarController,
                      let window = view.window else { return }
                let preferredIndex = AppLaunchPreferences.preferredTabIndex(for: .listener, fallback: 0)
                let maxIndex = (tabBar.viewControllers?.count ?? 1) - 1
                tabBar.selectedIndex = min(max(preferredIndex, 0), max(maxIndex, 0))
                if #available(iOS 13.0, *) {
                    window.overrideUserInterfaceStyle = .dark
                    tabBar.overrideUserInterfaceStyle = .dark
                    tabBar.tabBar.overrideUserInterfaceStyle = .dark
                }

                window.rootViewController = tabBar
                UIView.transition(with: window, duration: 0.3, options: .transitionCrossDissolve, animations: nil)

            case .admin:
                navigateToAdminDashboard()
            }
        }
        
        @IBAction func signUpButtonTapped(_ sender: UIButton) {
            // Unwind segue is handled by storyboard
        }
        
        // MARK: - Guest Login
        
        private func loginAsGuest() {
            
            // Create guest user
            let guestUser = User.createGuestUser()
            
            // Set as current user
            UserDataModelSupabase.shared.setGuestUser(guestUser)
            
            // Navigate directly to listener tab bar (skip onboarding for guests)
            navigateToTabBar(for: .listener)
            
        }
        
        private func showAlert(message: String) {
            let alert = UIAlertController(title: "Info", message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            present(alert, animated: true)
        }
        
        // MARK: - Admin Navigation
        private func navigateToAdminDashboard() {
            // Avoid crash if Admin storyboard isn't bundled yet.
            let adminStoryboardExists = Bundle.main.path(forResource: "admin", ofType: "storyboardc") != nil
            
            guard adminStoryboardExists else {
                // Fallback: keep user on listener tab bar and warn.
                showAlert(message: "Admin UI storyboard missing. Please add admin.Storyboard (ID: AdminTabBarController).")
                return
            }
            
            let adminStoryboard = UIStoryboard(name: "admin", bundle: nil)
            
            if let adminTab = adminStoryboard.instantiateViewController(withIdentifier: "AdminTabBarController") as? UITabBarController,
               let window = view.window {
                // Set up admin session
                if let resolvedAdmin = AdminDataModel.shared.getCurrentAdmin() {
                    AdminSessionManager.shared.login(admin: resolvedAdmin)
                } else if let user = UserDataModelSupabase.shared.cachedCurrentUser {
                    let fallbackAdmin = Admin(userId: user.id, email: user.email, fullName: user.fullName)
                    AdminSessionManager.shared.login(admin: fallbackAdmin)
                }
                window.rootViewController = adminTab
                UIView.transition(with: window, duration: 0.3, options: .transitionCrossDissolve, animations: nil)
            } else {
                showAlert(message: "Admin storyboard found but AdminTabBarController not wired.")
            }
        }
        
    }
