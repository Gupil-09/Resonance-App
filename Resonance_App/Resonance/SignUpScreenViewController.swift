import UIKit

class SignUpViewController: UIViewController, UITextFieldDelegate, UIGestureRecognizerDelegate {
    
    // MARK: - IBOutlets
    @IBOutlet weak var logoImageView: UIImageView!
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var subtitleLabel: UILabel!
    @IBOutlet weak var cardView: UIView!
    @IBOutlet weak var formStackView: UIStackView!
    @IBOutlet weak var fullNameTextField: UITextField!
    @IBOutlet weak var emailTextField: UITextField!
    @IBOutlet weak var passwordTextField: UITextField!
    @IBOutlet weak var confirmPasswordTextField: UITextField!
    @IBOutlet weak var passwordRequirementsLabel: UILabel!
    @IBOutlet weak var roleSegmentedControl: UISegmentedControl!
    @IBOutlet weak var createAccountButton: UIButton!
    @IBOutlet weak var loginButton: UIButton!
    
    private var keyboardShift: CGFloat = 0
    private var originalTransform: CGAffineTransform = .identity
    private let darkFieldColor = UIColor(red: 30/255, green: 40/255, blue: 45/255, alpha: 1.0)
    private let activityIndicator = UIActivityIndicatorView(style: .large)
    
    // MARK: - Lifecycle
       override func viewDidLoad() {
           super.viewDidLoad()
           setupUI()
           setupTextFields()
           addPasswordToggleButtons()
           addDismissKeyboardGesture()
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
        [fullNameTextField, emailTextField, passwordTextField, confirmPasswordTextField].forEach { field in
            guard let field else { return }
            enforceDarkTextFieldAppearance(field)
        }
    }
       
       // MARK: - UI Setup
       private func setupUI() {
           navigationItem.title = "Create Account"
           logoImageView.image = UIImage(systemName: "headphones.circle.fill")
           logoImageView.tintColor = UIColor(red: 64/255, green: 224/255, blue: 208/255, alpha: 1.0)
           logoImageView.contentMode = .scaleAspectFit
           titleLabel.text = "Create Account"
           titleLabel.textColor = UIColor(red: 64/255, green: 224/255, blue: 208/255, alpha: 1.0)
           subtitleLabel.textColor = UIColor(red: 156/255, green: 163/255, blue: 175/255, alpha: 1.0)
           cardView.layer.cornerRadius = 16
           cardView.layer.shadowColor = UIColor.black.cgColor
           cardView.layer.shadowOpacity = 0.3
           cardView.layer.shadowOffset = CGSize(width: 0, height: 4)
           cardView.layer.shadowRadius = 12
           createAccountButton.backgroundColor = UIColor(red: 64/255, green: 224/255, blue: 208/255, alpha: 1.0)
           createAccountButton.setTitleColor(.black, for: .normal)
           createAccountButton.layer.cornerRadius = 12
           createAccountButton.titleLabel?.font = UIFont.boldSystemFont(ofSize: 17)
           loginButton.setTitleColor(UIColor(red: 64/255, green: 224/255, blue: 208/255, alpha: 1.0), for: .normal)
           loginButton.titleLabel?.font = UIFont.systemFont(ofSize: 16, weight: .semibold)
           if #available(iOS 15.0, *) {
               var config = loginButton.configuration ?? UIButton.Configuration.plain()
               config.baseForegroundColor = UIColor(red: 64/255, green: 224/255, blue: 208/255, alpha: 1.0)
               config.background.backgroundColor = .clear
               config.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 0, bottom: 12, trailing: 0)
               loginButton.configuration = config
           } else {
               loginButton.contentEdgeInsets = UIEdgeInsets(top: 12, left: 0, bottom: 12, right: 0)
           }
           loginButton.backgroundColor = .clear
           passwordRequirementsLabel.textColor = UIColor(red: 156/255, green: 163/255, blue: 175/255, alpha: 1.0)           
           // Setup role segmented control
           roleSegmentedControl?.selectedSegmentIndex = 0 // Default to Listener
           roleSegmentedControl?.setTitleTextAttributes([.foregroundColor: UIColor.white], for: .normal)
           roleSegmentedControl?.setTitleTextAttributes([.foregroundColor: UIColor.black], for: .selected)
           activityIndicator.hidesWhenStopped = true
           activityIndicator.translatesAutoresizingMaskIntoConstraints = false
           view.addSubview(activityIndicator)
           NSLayoutConstraint.activate([
               activityIndicator.centerXAnchor.constraint(equalTo: view.centerXAnchor),
               activityIndicator.centerYAnchor.constraint(equalTo: view.centerYAnchor)
           ])
       }
       
       private func setupTextFields() {
           let textFields = [fullNameTextField, emailTextField, passwordTextField, confirmPasswordTextField]
           for textField in textFields {
               guard let tf = textField else { continue }
               tf.backgroundColor = darkFieldColor
               tf.layer.backgroundColor = darkFieldColor.cgColor
               tf.layer.cornerRadius = 10
               tf.borderStyle = .none
               tf.textColor = .white
               tf.autocorrectionType = .no
               tf.autocapitalizationType = .none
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
           confirmPasswordTextField.isSecureTextEntry = true
           confirmPasswordTextField.textContentType = .oneTimeCode
           fullNameTextField.textContentType = .name
           
           // Set delegates
           let allFields = [fullNameTextField, emailTextField, passwordTextField, confirmPasswordTextField]
           allFields.forEach { $0?.delegate = self }
           
           // Set return keys
           allFields.forEach { $0?.returnKeyType = .done }
           
           // Set tags
           passwordTextField.tag = 1
           confirmPasswordTextField.tag = 2
       }
       
       private func addPasswordToggleButtons() {
           addPasswordToggle(to: passwordTextField)
           addPasswordToggle(to: confirmPasswordTextField)
       }
       
       private func addPasswordToggle(to textField: UITextField?) {
           guard let textField = textField else { return }
           let button = UIButton(type: .custom)
           button.setImage(UIImage(systemName: "eye.fill"), for: .normal)
           button.setImage(UIImage(systemName: "eye.slash.fill"), for: .selected)
           button.tintColor = UIColor(red: 156/255, green: 163/255, blue: 175/255, alpha: 0.7)
           button.frame = CGRect(x: 0, y: 0, width: 40, height: 30)
           button.addTarget(self, action: #selector(togglePasswordVisibility(_:)), for: .touchUpInside)
           button.tag = textField.tag
           let containerView = UIView(frame: CGRect(x: 0, y: 0, width: 50, height: 30))
           button.center = containerView.center
           containerView.addSubview(button)
           textField.rightView = containerView
           textField.rightViewMode = .always
       }
       
       @objc private func togglePasswordVisibility(_ sender: UIButton) {
           sender.isSelected.toggle()
           let textField: UITextField?
           if sender.tag == passwordTextField.tag {
               textField = passwordTextField
           } else if sender.tag == confirmPasswordTextField.tag {
               textField = confirmPasswordTextField
           } else {
               textField = nil
           }
           
           if let tf = textField {
               setPasswordVisibility(visible: sender.isSelected, for: tf)
           }
       }
   
       private func setPasswordVisibility(visible: Bool, for textField: UITextField) {
           textField.isSecureTextEntry = !visible
           
           // Update the button state if it exists
           if let rightView = textField.rightView {
               for subview in rightView.subviews {
                   if let button = subview as? UIButton {
                       button.isSelected = visible
                   }
               }
           }
       }
   
       // MARK: - UITextFieldDelegate
       func textField(_ textField: UITextField, shouldChangeCharactersIn range: NSRange, replacementString string: String) -> Bool {
           return true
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
       
       // MARK: - Actions
        @IBAction func createAccountTapped(_ sender: UIButton) {
            guard let fullName = fullNameTextField.text, !fullName.isEmpty,
                  let email = emailTextField.text, !email.isEmpty,
                  let password = passwordTextField.text, !password.isEmpty,
                  let confirmPassword = confirmPasswordTextField.text, !confirmPassword.isEmpty else {
                showAlert(message: "Please fill in all fields")
                return
            }
            
            if !isValidName(fullName) {
                showAlert(message: "Invalid Name. Please do not use special characters or numbers.")
                return
            }
            
            if !isValidEmail(email) {
                showAlert(message: "Invalid Email. Please check the format (e.g., user@example.com).")
                return
            }

            guard password == confirmPassword else {
                showAlert(message: "Passwords do not match")
                return
            }
            
            // Check password requirements with detailed message
            if let errorMessage = validatePasswordWithMessage(password) {
                showAlert(message: errorMessage)
                return
            }
            // Determine selected role from segmented control
            let selectedRole: UserRole = roleSegmentedControl.selectedSegmentIndex == 0 ? .listener : .author
            
            // Disable button to prevent double-tap
            setLoading(true)
            
            // Sign up via Supabase Auth
            Task {
                do {
                    _ = try await SupabaseAuthService.shared.signUp(
                        email: email,
                        password: password,
                        fullName: fullName,
                        role: selectedRole
                    )

                    // Auto sign-in immediately after successful sign-up so the
                    // user does not need to manually log in again.
                    let signedInUser = try await SupabaseAuthService.shared.signIn(
                        email: email,
                        password: password
                    )
                    UserDataModelSupabase.shared.setCurrentUser(signedInUser)

                    await MainActor.run {
                        self.setLoading(false)
                        self.performSegue(withIdentifier: "showLogin", sender: self)
                    }
                } catch {
                    await MainActor.run {
                        self.setLoading(false)
                        self.showAlert(message: "Sign-up failed: \(error.localizedDescription)")
                    }
                }
            }
        }
       
       @IBAction func loginButtonTapped(_ sender: UIButton) {
           // Segue is handled by storyboard
       }
       
       @IBAction func unwindToSignUp(_ unwindSegue: UIStoryboardSegue) {
           // Handle returning from Login screen
       }
    
        private func isValidName(_ name: String) -> Bool {
            let nameRegEx = "^[A-Za-z\\s]+$"
            let namePred = NSPredicate(format:"SELF MATCHES %@", nameRegEx)
            return namePred.evaluate(with: name)
        }
        
        private func isValidEmail(_ email: String) -> Bool {
            let emailRegEx = "[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,64}"
            let emailPred = NSPredicate(format:"SELF MATCHES %@", emailRegEx)
            return emailPred.evaluate(with: email)
        }

        private func isValidPassword(_ password: String) -> Bool {
           let hasMinimumLength = password.count >= 8
           let hasUppercase = password.range(of: "[A-Z]", options: .regularExpression) != nil
           let hasNumber = password.range(of: "[0-9]", options: .regularExpression) != nil
           
           return hasMinimumLength && hasUppercase && hasNumber
       }
       
       private func validatePasswordWithMessage(_ password: String) -> String? {
           var issues: [String] = []
           
           if password.count < 8 {
               issues.append("At least 8 characters (you have \(password.count))")
           }
           if password.range(of: "[A-Z]", options: .regularExpression) == nil {
               issues.append("One uppercase letter (A-Z)")
           }
           if password.range(of: "[0-9]", options: .regularExpression) == nil {
               issues.append("One number (0-9)")
           }
           
           if issues.isEmpty {
               return nil
           } else {
               return "Password needs:\n• " + issues.joined(separator: "\n• ")
           }
       }
       
       private func showAlert(message: String, completion: (() -> Void)? = nil) {
           let alert = UIAlertController(title: "Info", message: message, preferredStyle: .alert)
           alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in
               completion?()
           })
           present(alert, animated: true)
       }
    
    // MARK: - Keyboard handling
    @objc private func handleKeyboardWillShow(_ notification: Notification) {
        guard let info = notification.userInfo,
              let frameValue = info[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue else { return }
        
        let keyboardFrameInView = view.convert(frameValue.cgRectValue, from: nil)
        let responderView: UIView = findFirstResponder(in: view) ?? createAccountButton ?? view
        let responderFrame = responderView.convert(responderView.bounds, to: view)
        
        let overlap = responderFrame.maxY - keyboardFrameInView.origin.y + 16 // padding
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
    
    // MARK: - Dismiss keyboard helpers
    private func addDismissKeyboardGesture() {
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        tapGesture.cancelsTouchesInView = false
        tapGesture.delegate = self
        view.addGestureRecognizer(tapGesture)
    }
    
    @objc private func dismissKeyboard() {
        view.endEditing(true)
    }
    
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesBegan(touches, with: event)
        view.endEditing(true)
    }
    
    // MARK: - UITextFieldDelegate
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }
    
    // MARK: - UIGestureRecognizerDelegate
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        return !(touch.view is UIButton || touch.view is UITextField)
    }
    
    private func setLoading(_ isLoading: Bool) {
        createAccountButton.isEnabled = !isLoading
        view.isUserInteractionEnabled = !isLoading
        if isLoading {
            activityIndicator.startAnimating()
        } else {
            activityIndicator.stopAnimating()
        }
    }
       
}
