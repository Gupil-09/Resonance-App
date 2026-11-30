
import UIKit

class ChangePasswordViewController: UIViewController {

    private let scrollView: UIScrollView = {
        let sv = UIScrollView()
        sv.alwaysBounceVertical = true
        sv.translatesAutoresizingMaskIntoConstraints = false
        return sv
    }()

    private let contentView: UIView = {
        let view = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()

    private let currentPasswordField = SettingsTextField(placeholder: "Current Password", isSecure: true)
    private let newPasswordField = SettingsTextField(placeholder: "New Password", isSecure: true)
    private let confirmPasswordField = SettingsTextField(placeholder: "Confirm New Password", isSecure: true)

    private let saveButton: UIButton = {
        let button = UIButton(type: .system)
        button.setTitle("Save Changes", for: .normal)
        button.backgroundColor = UIColor(red: 0/255, green: 182/255, blue: 147/255, alpha: 1.0) // #00B693
        button.setTitleColor(.white, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 15, weight: .bold)
        button.layer.cornerRadius = 12
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }()

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        navigationItem.largeTitleDisplayMode = .never
        navigationItem.leftBarButtonItem = UIBarButtonItem(
            title: "Back",
            style: .plain,
            target: self,
            action: #selector(backTapped)
        )
        navigationItem.leftBarButtonItem?.tintColor = .white
    }

    private func setupUI() {
        view.backgroundColor = UIColor(red: 18/255, green: 28/255, blue: 42/255, alpha: 1)
        
        setupCustomNavigationTitle("Change Password")
        
        view.addSubview(scrollView)
        scrollView.addSubview(contentView)
        
        contentView.addSubview(currentPasswordField)
        contentView.addSubview(newPasswordField)
        contentView.addSubview(confirmPasswordField)
        contentView.addSubview(saveButton)
        
        saveButton.addTarget(self, action: #selector(saveTapped), for: .touchUpInside)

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
            
            currentPasswordField.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 40),
            currentPasswordField.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            currentPasswordField.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            currentPasswordField.heightAnchor.constraint(equalToConstant: 50),
            
            newPasswordField.topAnchor.constraint(equalTo: currentPasswordField.bottomAnchor, constant: 20),
            newPasswordField.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            newPasswordField.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            newPasswordField.heightAnchor.constraint(equalToConstant: 50),
            
            confirmPasswordField.topAnchor.constraint(equalTo: newPasswordField.bottomAnchor, constant: 20),
            confirmPasswordField.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            confirmPasswordField.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            confirmPasswordField.heightAnchor.constraint(equalToConstant: 50),
            
            saveButton.topAnchor.constraint(equalTo: confirmPasswordField.bottomAnchor, constant: 40),
            saveButton.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            saveButton.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            saveButton.heightAnchor.constraint(equalToConstant: 50),
            saveButton.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -40)
        ])
    }

    @objc private func saveTapped() {
        let current = (currentPasswordField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let newPassword = (newPasswordField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let confirm = (confirmPasswordField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

        guard !current.isEmpty else {
            showAlert(title: "Current Password Needed", message: "Enter your existing password to continue.")
            return
        }
        guard !newPassword.isEmpty else {
            showAlert(title: "New Password Needed", message: "Enter a new password.")
            return
        }
        guard newPassword.count >= 8 else {
            showAlert(title: "Password Too Short", message: "Use at least 8 characters.")
            return
        }
        guard newPassword == confirm else {
            showAlert(title: "Passwords Don't Match", message: "Confirm password must match the new password.")
            return
        }

        setSaving(true)

        Task { [weak self] in
            do {
                #if DEBUG
                print("[ChangePasswordDebug][VC] save tapped")
                #endif

                // Re-authenticate with the currently logged-in Supabase account.
                try await SupabaseAuthService.shared.verifyCurrentPassword(current)

                try await SupabaseAuthService.shared.updatePassword(newPassword: newPassword)

                await MainActor.run {
                    self?.setSaving(false)
                    self?.showAlert(title: "Success", message: "Password updated successfully.") {
                        self?.navigationController?.popViewController(animated: true)
                    }
                }
            } catch {
                let rawMessage = error.localizedDescription
                let normalized = rawMessage.lowercased()
                let isWrongCurrentPassword = normalized.contains("invalid login credentials")
                    || normalized.contains("invalid_credentials")
                    || normalized.contains("invalid credentials")

                #if DEBUG
                print("[ChangePasswordDebug][VC] save failed error=\(rawMessage)")
                #endif

                await MainActor.run {
                    self?.setSaving(false)
                    self?.showAlert(
                        title: "Error",
                        message: isWrongCurrentPassword
                            ? "Current password is incorrect."
                            : rawMessage
                    )
                }
            }
        }
    }

    @objc private func backTapped() {
        navigationController?.popViewController(animated: true)
    }

    private func setSaving(_ saving: Bool) {
        saveButton.isEnabled = !saving
        saveButton.alpha = saving ? 0.6 : 1.0
    }

    private func showAlert(title: String, message: String, completion: (() -> Void)? = nil) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completion?() })
        present(alert, animated: true)
    }
}

// Reusable TextField for profile screens
class SettingsTextField: UIView {
    private let textField = UITextField()
    private let isSecureField: Bool
    private var toggleButton: UIButton?
    
    init(placeholder: String, isSecure: Bool = false) {
        self.isSecureField = isSecure
        super.init(frame: .zero)
        setupUI(placeholder: placeholder, isSecure: isSecure)
    }
    
    required init?(coder: NSCoder) { fatalError() }
    
    private func setupUI(placeholder: String, isSecure: Bool) {
        backgroundColor = UIColor(white: 1.0, alpha: 0.05)
        layer.cornerRadius = 12
        translatesAutoresizingMaskIntoConstraints = false
        
        textField.font = .systemFont(ofSize: 15)
        textField.placeholder = placeholder
        textField.isSecureTextEntry = isSecure
        textField.textColor = .white
        textField.attributedPlaceholder = NSAttributedString(
            string: placeholder,
            attributes: [NSAttributedString.Key.foregroundColor: UIColor.gray]
        )
        textField.translatesAutoresizingMaskIntoConstraints = false
        addSubview(textField)

        var constraints: [NSLayoutConstraint] = [
            textField.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            textField.topAnchor.constraint(equalTo: topAnchor),
            textField.bottomAnchor.constraint(equalTo: bottomAnchor)
        ]

        if isSecureField {
            let toggle = UIButton(type: .system)
            toggle.translatesAutoresizingMaskIntoConstraints = false
            toggle.tintColor = .lightGray
            toggle.setImage(UIImage(systemName: "eye.slash"), for: .normal)
            toggle.addTarget(self, action: #selector(toggleSecureVisibility), for: .touchUpInside)
            addSubview(toggle)
            toggleButton = toggle

            constraints.append(contentsOf: [
                toggle.centerYAnchor.constraint(equalTo: centerYAnchor),
                toggle.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
                toggle.widthAnchor.constraint(equalToConstant: 28),
                toggle.heightAnchor.constraint(equalToConstant: 24),
                textField.trailingAnchor.constraint(equalTo: toggle.leadingAnchor, constant: -10)
            ])
        } else {
            constraints.append(
                textField.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16)
            )
        }
        
        NSLayoutConstraint.activate(constraints)
    }
    
    var text: String? {
        return textField.text
    }

    @objc private func toggleSecureVisibility() {
        textField.isSecureTextEntry.toggle()
        let icon = textField.isSecureTextEntry ? "eye.slash" : "eye"
        toggleButton?.setImage(UIImage(systemName: icon), for: .normal)
    }
}
