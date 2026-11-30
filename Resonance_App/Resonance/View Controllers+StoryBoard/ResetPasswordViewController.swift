//
//  ResetPasswordViewController.swift
//  Resonance
//
//  Presented when the user taps the password-reset link in their email.
//  The Supabase session is already exchanged in SceneDelegate before this
//  screen appears.  All this VC does is call auth.updateUser(password:).
//

import UIKit
import Supabase

class ResetPasswordViewController: UIViewController {

    // MARK: - UI

    private let scrollView = UIScrollView()
    private let contentView = UIView()
    private let cardView = UIView()

    private let iconView: UIView = {
        let v = UIView()
        v.backgroundColor = UIColor(red: 0.10, green: 0.16, blue: 0.22, alpha: 1.0)
        v.layer.cornerRadius = 20
        v.translatesAutoresizingMaskIntoConstraints = false
        return v
    }()

    private let lockIcon: UIImageView = {
        let iv = UIImageView(image: UIImage(systemName: "lock.fill"))
        iv.tintColor = UIColor(red: 0.12, green: 0.82, blue: 0.74, alpha: 1)
        iv.contentMode = .scaleAspectFit
        iv.translatesAutoresizingMaskIntoConstraints = false
        return iv
    }()

    private let titleLabel: UILabel = {
        let l = UILabel()
        l.text = "Set New Password"
        l.textColor = UIColor(red: 0.12, green: 0.82, blue: 0.74, alpha: 1)
        l.font = UIFont.systemFont(ofSize: 26, weight: .bold)
        l.textAlignment = .center
        l.adjustsFontForContentSizeCategory = true
        return l
    }()

    private let subtitleLabel: UILabel = {
        let l = UILabel()
        l.text = "Choose a strong password to secure your account."
        l.textColor = UIColor.white.withAlphaComponent(0.68)
        l.font = UIFont.systemFont(ofSize: 15, weight: .medium)
        l.textAlignment = .center
        l.numberOfLines = 0
        l.adjustsFontForContentSizeCategory = true
        return l
    }()

    private lazy var newPasswordField: UITextField = makeField(placeholder: "New Password", secure: true)
    private lazy var confirmPasswordField: UITextField = makeField(placeholder: "Confirm Password", secure: true)

    private let requirementsLabel: UILabel = {
        let l = UILabel()
        l.attributedText = requirementsText(completed: false)
        l.numberOfLines = 0
        return l
    }()

    private lazy var updateButton: UIButton = {
        let b = UIButton(type: .system)
        b.setTitle("Update Password", for: .normal)
        b.titleLabel?.font = UIFont.systemFont(ofSize: 17, weight: .semibold)
        b.setTitleColor(.black, for: .normal)
        b.backgroundColor = UIColor(red: 0.10, green: 0.82, blue: 0.74, alpha: 1)
        b.layer.cornerRadius = 14
        b.heightAnchor.constraint(equalToConstant: 54).isActive = true
        b.addTarget(self, action: #selector(updateTapped), for: .touchUpInside)
        return b
    }()

    private let activityIndicator: UIActivityIndicatorView = {
        let a = UIActivityIndicatorView(style: .medium)
        a.color = .black
        a.hidesWhenStopped = true
        return a
    }()

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.075, green: 0.11, blue: 0.157, alpha: 1)
        buildLayout()
        addPasswordToggles()
        addKeyboardObservers()

        let tap = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        view.addGestureRecognizer(tap)
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: - Layout

    private func buildLayout() {
        // ScrollView
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        contentView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)
        scrollView.addSubview(contentView)

        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: safe.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            contentView.topAnchor.constraint(equalTo: scrollView.topAnchor),
            contentView.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor),
            contentView.widthAnchor.constraint(equalTo: scrollView.widthAnchor)
        ])

        // Card
        cardView.translatesAutoresizingMaskIntoConstraints = false
        cardView.backgroundColor = UIColor(red: 0.08, green: 0.11, blue: 0.17, alpha: 0.96)
        cardView.layer.cornerRadius = 28
        cardView.layer.masksToBounds = false
        cardView.layer.shadowColor = UIColor.black.cgColor
        cardView.layer.shadowOpacity = 0.35
        cardView.layer.shadowRadius = 18
        cardView.layer.shadowOffset = CGSize(width: 0, height: 10)
        cardView.layoutMargins = UIEdgeInsets(top: 32, left: 24, bottom: 32, right: 24)
        contentView.addSubview(cardView)

        // Icon — centered wrapper so it doesn't stretch full-width in the stack
        iconView.addSubview(lockIcon)
        NSLayoutConstraint.activate([
            lockIcon.centerXAnchor.constraint(equalTo: iconView.centerXAnchor),
            lockIcon.centerYAnchor.constraint(equalTo: iconView.centerYAnchor),
            lockIcon.widthAnchor.constraint(equalToConstant: 36),
            lockIcon.heightAnchor.constraint(equalToConstant: 36),
            iconView.widthAnchor.constraint(equalToConstant: 80),
            iconView.heightAnchor.constraint(equalToConstant: 80)
        ])

        let iconWrapper = UIView()
        iconWrapper.translatesAutoresizingMaskIntoConstraints = false
        iconWrapper.addSubview(iconView)
        NSLayoutConstraint.activate([
            iconView.centerXAnchor.constraint(equalTo: iconWrapper.centerXAnchor),
            iconView.topAnchor.constraint(equalTo: iconWrapper.topAnchor),
            iconView.bottomAnchor.constraint(equalTo: iconWrapper.bottomAnchor)
        ])

        // Stack inside card
        let stack = UIStackView(arrangedSubviews: [
            iconWrapper,
            titleLabel,
            subtitleLabel,
            labeledField(title: "New Password", field: newPasswordField),
            labeledField(title: "Confirm Password", field: confirmPasswordField),
            requirementsContainer(),
            updateButton
        ])
        stack.axis = .vertical
        stack.spacing = 20
        stack.setCustomSpacing(16, after: iconWrapper)
        stack.setCustomSpacing(6, after: titleLabel)
        stack.setCustomSpacing(24, after: subtitleLabel)
        stack.setCustomSpacing(28, after: requirementsLabel)
        stack.alignment = .fill
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.isUserInteractionEnabled = true
        stack.isLayoutMarginsRelativeArrangement = true
        stack.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0)

        cardView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: cardView.layoutMarginsGuide.topAnchor),
            stack.leadingAnchor.constraint(equalTo: cardView.layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: cardView.layoutMarginsGuide.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: cardView.layoutMarginsGuide.bottomAnchor)
        ])

        // Vertically center the card, but allow scrolling when keyboard appears
        let centerY = cardView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor)
        centerY.priority = .defaultLow
        NSLayoutConstraint.activate([
            contentView.heightAnchor.constraint(greaterThanOrEqualTo: scrollView.heightAnchor),
            cardView.topAnchor.constraint(greaterThanOrEqualTo: contentView.topAnchor, constant: 120),
            cardView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            cardView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            cardView.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -28),
            cardView.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            cardView.widthAnchor.constraint(lessThanOrEqualToConstant: 520),
            centerY
        ])

        // Activity indicator on top of card
        activityIndicator.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(activityIndicator)
        NSLayoutConstraint.activate([
            activityIndicator.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            activityIndicator.centerYAnchor.constraint(equalTo: updateButton.centerYAnchor)
        ])
    }

    // Wraps a text field with a floating label above it
    private func labeledField(title: String, field: UITextField) -> UIStackView {
        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = UIFont.systemFont(ofSize: 15, weight: .semibold)
        titleLabel.textColor = UIColor.white.withAlphaComponent(0.9)

        let container = UIStackView(arrangedSubviews: [titleLabel, field])
        container.axis = .vertical
        container.spacing = 6
        return container
    }

    private func makeField(placeholder: String, secure: Bool) -> UITextField {
        let tf = UITextField()
        tf.placeholder = placeholder
        tf.isSecureTextEntry = secure
        tf.textColor = .white
        tf.font = UIFont.systemFont(ofSize: 16)
        tf.backgroundColor = UIColor(red: 0.07, green: 0.10, blue: 0.15, alpha: 1)
        tf.layer.cornerRadius = 14
        tf.layer.borderWidth = 1.0
        tf.layer.borderColor = UIColor.white.withAlphaComponent(0.12).cgColor
        tf.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 16, height: 0))
        tf.leftViewMode = .always
        tf.rightView = UIView(frame: CGRect(x: 0, y: 0, width: 48, height: 0))
        tf.rightViewMode = .always
        tf.heightAnchor.constraint(equalToConstant: 54).isActive = true
        tf.attributedPlaceholder = NSAttributedString(
            string: placeholder,
            attributes: [.foregroundColor: UIColor.white.withAlphaComponent(0.35)]
        )
        tf.autocorrectionType = .no
        tf.autocapitalizationType = .none
        tf.textContentType = .oneTimeCode
        return tf
    }

    private func addPasswordToggles() {
        addToggle(to: newPasswordField)
        addToggle(to: confirmPasswordField)
    }

    private func addToggle(to field: UITextField) {
        let btn = UIButton(type: .custom)
        btn.setImage(UIImage(systemName: "eye"), for: .normal)
        btn.setImage(UIImage(systemName: "eye.slash"), for: .selected)
        btn.tintColor = UIColor.white.withAlphaComponent(0.55)
        btn.frame = CGRect(x: 0, y: 0, width: 40, height: 52)
        btn.addTarget(self, action: #selector(toggleSecure(_:)), for: .touchUpInside)
        btn.tag = field === newPasswordField ? 1 : 2
        let wrapper = UIView(frame: CGRect(x: 0, y: 0, width: 48, height: 52))
        btn.center = CGPoint(x: 20, y: 26)
        wrapper.addSubview(btn)
        field.rightView = wrapper
        field.rightViewMode = .always
    }

    // Requirements box
    private func requirementsContainer() -> UIView {
        let box = UIView()
        box.backgroundColor = UIColor(red: 0.07, green: 0.10, blue: 0.15, alpha: 0.8)
        box.layer.cornerRadius = 18
        box.layer.borderWidth = 1.0
        box.layer.borderColor = UIColor.white.withAlphaComponent(0.12).cgColor
        box.translatesAutoresizingMaskIntoConstraints = false

        requirementsLabel.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(requirementsLabel)
        NSLayoutConstraint.activate([
            requirementsLabel.topAnchor.constraint(equalTo: box.topAnchor, constant: 14),
            requirementsLabel.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 16),
            requirementsLabel.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -16),
            requirementsLabel.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -14)
        ])
        return box
    }

    private static func requirementsText(completed: Bool) -> NSAttributedString {
        let items = [
            "At least 8 characters",
            "Contains an uppercase letter",
            "Contains a number"
        ]
        let symbol = completed ? "checkmark.circle.fill" : "xmark.circle"
        let color = completed ? UIColor(red: 0.12, green: 0.82, blue: 0.74, alpha: 1) : UIColor.white.withAlphaComponent(0.5)

        let result = NSMutableAttributedString()
        for (idx, text) in items.enumerated() {
            let attachment = NSTextAttachment()
            let config = UIImage.SymbolConfiguration(pointSize: 15, weight: .medium)
            attachment.image = UIImage(systemName: symbol, withConfiguration: config)?.withTintColor(color, renderingMode: .alwaysOriginal)
            let icon = NSAttributedString(attachment: attachment)

            let line = NSMutableAttributedString()
            line.append(icon)
            line.append(NSAttributedString(string: "  \(text)", attributes: [
                .foregroundColor: UIColor.white.withAlphaComponent(0.75),
                .font: UIFont.systemFont(ofSize: 15, weight: .medium)
            ]))
            result.append(line)
            if idx < items.count - 1 { result.append(NSAttributedString(string: "\n")) }
        }
        return result
    }

    // MARK: - Actions

    @objc private func toggleSecure(_ sender: UIButton) {
        sender.isSelected.toggle()
        let field = sender.tag == 1 ? newPasswordField : confirmPasswordField
        field.isSecureTextEntry = !sender.isSelected
    }

    @objc private func dismissKeyboard() { view.endEditing(true) }

    @objc private func updateTapped() {
        guard let newPW = newPasswordField.text, !newPW.isEmpty,
              let confirmPW = confirmPasswordField.text, !confirmPW.isEmpty else {
            showAlert("Please fill in both password fields.")
            return
        }
        guard newPW == confirmPW else {
            showAlert("Passwords do not match. Please try again.")
            confirmPasswordField.text = ""
            confirmPasswordField.becomeFirstResponder()
            return
        }
        guard newPW.count >= 8 else {
            showAlert("Password must be at least 8 characters long.")
            return
        }
        guard newPW.rangeOfCharacter(from: .uppercaseLetters) != nil else {
            showAlert("Password must contain at least one uppercase letter.")
            return
        }
        guard newPW.rangeOfCharacter(from: .decimalDigits) != nil else {
            showAlert("Password must contain at least one number.")
            return
        }

        setLoading(true)
        Task {
            do {
                try await SupabaseAuthService.shared.updatePassword(newPassword: newPW)
                await MainActor.run {
                    self.setLoading(false)
                    self.showSuccess()
                }
            } catch {
                await MainActor.run {
                    self.setLoading(false)
                    self.showAlert("Failed to update password: \(error.localizedDescription)")
                }
            }
        }
    }

    private func setLoading(_ loading: Bool) {
        updateButton.isEnabled = !loading
        updateButton.setTitle(loading ? "" : "Update Password", for: .normal)
        loading ? activityIndicator.startAnimating() : activityIndicator.stopAnimating()
    }

    private func showSuccess() {
        let alert = UIAlertController(
            title: "Password Updated ✓",
            message: "Your password has been changed successfully. Please log in with your new password.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Log In", style: .default) { [weak self] _ in
            self?.navigateToLogin()
        })
        present(alert, animated: true)
    }

    private func navigateToLogin() {
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = windowScene.windows.first else { return }

        // Sign out the temporary recovery session so the next cold launch
        // doesn't auto-navigate to the tab bar before the user logs in.
        Task {
            try? await SupabaseManager.shared.client.auth.signOut()
        }

        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        let loginVC = storyboard.instantiateInitialViewController()!
        window.rootViewController = loginVC
        UIView.transition(with: window, duration: 0.4, options: .transitionCrossDissolve, animations: nil)
    }

    private func showAlert(_ message: String) {
        let a = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "OK", style: .default))
        present(a, animated: true)
    }

    // MARK: - Keyboard

    private func addKeyboardObservers() {
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillShow(_:)),
                                               name: UIResponder.keyboardWillShowNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillHide(_:)),
                                               name: UIResponder.keyboardWillHideNotification, object: nil)
    }

    @objc private func keyboardWillShow(_ n: Notification) {
        guard let info = n.userInfo,
              let kbFrame = (info[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue else { return }
        scrollView.contentInset.bottom = kbFrame.height + 16
        scrollView.verticalScrollIndicatorInsets.bottom = kbFrame.height
    }

    @objc private func keyboardWillHide(_ n: Notification) {
        scrollView.contentInset.bottom = 0
        scrollView.verticalScrollIndicatorInsets.bottom = 0
    }
}
