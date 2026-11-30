//
//  OTPVerificationViewController.swift
//  Resonance
//
//  Presents a 6-digit OTP input screen for email verification during
//  sign-up. After creating an account, Supabase sends an OTP code to
//  the user's email. The user enters it here to confirm their email
//  address and complete registration.
//

import UIKit

/// Completion handler called when OTP verification succeeds.
/// The caller (SignUpScreenViewController) should navigate to the login screen.
typealias OTPVerificationCompletion = () -> Void

class OTPVerificationViewController: UIViewController {

    // MARK: - Public API (set before presenting)

    /// The email to verify (used in Supabase verifyOTP call).
    var email: String = ""

    /// Called when OTP is verified successfully.
    var onVerified: OTPVerificationCompletion?

    // MARK: - Constants

    private let tealColor = UIColor(red: 0.12, green: 0.82, blue: 0.74, alpha: 1)
    private let darkBg    = UIColor(red: 0.075, green: 0.11, blue: 0.157, alpha: 1)
    private let cardBg    = UIColor(red: 0.08, green: 0.11, blue: 0.17, alpha: 0.96)
    private let fieldBg   = UIColor(red: 0.07, green: 0.10, blue: 0.15, alpha: 1)

    // MARK: - UI Elements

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

    private let shieldIcon: UIImageView = {
        let iv = UIImageView(image: UIImage(systemName: "lock.shield.fill"))
        iv.tintColor = UIColor(red: 0.12, green: 0.82, blue: 0.74, alpha: 1)
        iv.contentMode = .scaleAspectFit
        iv.translatesAutoresizingMaskIntoConstraints = false
        return iv
    }()

    private let titleLabel: UILabel = {
        let l = UILabel()
        l.text = "Verify Your Email"
        l.textColor = UIColor(red: 0.12, green: 0.82, blue: 0.74, alpha: 1)
        l.font = UIFont.systemFont(ofSize: 26, weight: .bold)
        l.textAlignment = .center
        return l
    }()

    private let subtitleLabel: UILabel = {
        let l = UILabel()
        l.textColor = UIColor.white.withAlphaComponent(0.68)
        l.font = UIFont.systemFont(ofSize: 15, weight: .medium)
        l.textAlignment = .center
        l.numberOfLines = 0
        return l
    }()

    /// Six individual single-digit text fields for the OTP code.
    private var digitFields: [UITextField] = []

    private lazy var verifyButton: UIButton = {
        let b = UIButton(type: .system)
        b.setTitle("Verify Code", for: .normal)
        b.titleLabel?.font = UIFont.systemFont(ofSize: 17, weight: .semibold)
        b.setTitleColor(.black, for: .normal)
        b.backgroundColor = tealColor
        b.layer.cornerRadius = 14
        b.heightAnchor.constraint(equalToConstant: 54).isActive = true
        b.addTarget(self, action: #selector(verifyTapped), for: .touchUpInside)
        return b
    }()

    private lazy var resendButton: UIButton = {
        let b = UIButton(type: .system)
        b.setTitle("Resend Code", for: .normal)
        b.titleLabel?.font = UIFont.systemFont(ofSize: 15, weight: .medium)
        b.setTitleColor(tealColor, for: .normal)
        b.addTarget(self, action: #selector(resendTapped), for: .touchUpInside)
        return b
    }()

    private let activityIndicator: UIActivityIndicatorView = {
        let a = UIActivityIndicatorView(style: .medium)
        a.color = .black
        a.hidesWhenStopped = true
        return a
    }()

    private let errorLabel: UILabel = {
        let l = UILabel()
        l.textColor = UIColor(red: 1.0, green: 0.4, blue: 0.4, alpha: 1)
        l.font = UIFont.systemFont(ofSize: 14, weight: .medium)
        l.textAlignment = .center
        l.numberOfLines = 0
        l.isHidden = true
        return l
    }()

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = darkBg
        subtitleLabel.text = "We've sent a 6-digit verification code to\n\(maskedEmail(email))"
        buildLayout()
        addKeyboardObservers()

        let tap = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        view.addGestureRecognizer(tap)

        // Auto-focus first digit
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            self.digitFields.first?.becomeFirstResponder()
        }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: - Layout

    private func buildLayout() {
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
        cardView.backgroundColor = cardBg
        cardView.layer.cornerRadius = 28
        cardView.layer.masksToBounds = false
        cardView.layer.shadowColor = UIColor.black.cgColor
        cardView.layer.shadowOpacity = 0.35
        cardView.layer.shadowRadius = 18
        cardView.layer.shadowOffset = CGSize(width: 0, height: 10)
        cardView.layoutMargins = UIEdgeInsets(top: 32, left: 24, bottom: 32, right: 24)
        contentView.addSubview(cardView)

        // Icon
        iconView.addSubview(shieldIcon)
        NSLayoutConstraint.activate([
            shieldIcon.centerXAnchor.constraint(equalTo: iconView.centerXAnchor),
            shieldIcon.centerYAnchor.constraint(equalTo: iconView.centerYAnchor),
            shieldIcon.widthAnchor.constraint(equalToConstant: 36),
            shieldIcon.heightAnchor.constraint(equalToConstant: 36),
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

        // Digit fields row
        let digitsRow = makeDigitFieldsRow()

        // Stack
        let stack = UIStackView(arrangedSubviews: [
            iconWrapper,
            titleLabel,
            subtitleLabel,
            digitsRow,
            errorLabel,
            verifyButton,
            resendButton
        ])
        stack.axis = .vertical
        stack.spacing = 20
        stack.setCustomSpacing(16, after: iconWrapper)
        stack.setCustomSpacing(6, after: titleLabel)
        stack.setCustomSpacing(28, after: subtitleLabel)
        stack.setCustomSpacing(8, after: digitsRow)
        stack.setCustomSpacing(8, after: errorLabel)
        stack.setCustomSpacing(12, after: verifyButton)
        stack.alignment = .fill
        stack.translatesAutoresizingMaskIntoConstraints = false

        cardView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: cardView.layoutMarginsGuide.topAnchor),
            stack.leadingAnchor.constraint(equalTo: cardView.layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: cardView.layoutMarginsGuide.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: cardView.layoutMarginsGuide.bottomAnchor)
        ])

        // Center card vertically
        let centerY = cardView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor)
        centerY.priority = .defaultLow
        NSLayoutConstraint.activate([
            contentView.heightAnchor.constraint(greaterThanOrEqualTo: scrollView.heightAnchor),
            cardView.topAnchor.constraint(greaterThanOrEqualTo: contentView.topAnchor, constant: 60),
            cardView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            cardView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            cardView.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -28),
            cardView.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            cardView.widthAnchor.constraint(lessThanOrEqualToConstant: 520),
            centerY
        ])

        // Activity indicator
        activityIndicator.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(activityIndicator)
        NSLayoutConstraint.activate([
            activityIndicator.centerXAnchor.constraint(equalTo: verifyButton.centerXAnchor),
            activityIndicator.centerYAnchor.constraint(equalTo: verifyButton.centerYAnchor)
        ])
    }

    /// Creates 6 single-digit text fields in a horizontal stack.
    private func makeDigitFieldsRow() -> UIView {
        let hStack = UIStackView()
        hStack.axis = .horizontal
        hStack.spacing = 10
        hStack.distribution = .fillEqually
        hStack.alignment = .fill

        for i in 0..<6 {
            let tf = UITextField()
            tf.backgroundColor = fieldBg
            tf.textColor = .white
            tf.font = UIFont.monospacedDigitSystemFont(ofSize: 28, weight: .bold)
            tf.textAlignment = .center
            tf.keyboardType = .numberPad
            tf.layer.cornerRadius = 14
            tf.layer.borderWidth = 1.0
            tf.layer.borderColor = UIColor.white.withAlphaComponent(0.12).cgColor
            tf.delegate = self
            tf.tag = i
            tf.tintColor = tealColor
            tf.heightAnchor.constraint(equalToConstant: 56).isActive = true
            tf.addTarget(self, action: #selector(digitChanged(_:)), for: .editingChanged)

            digitFields.append(tf)
            hStack.addArrangedSubview(tf)
        }

        return hStack
    }

    // MARK: - Actions

    @objc private func verifyTapped() {
        let code = digitFields.map { $0.text ?? "" }.joined()
        guard code.count == 6 else {
            showError("Please enter all 6 digits.")
            shakeDigitFields()
            return
        }

        setLoading(true)
        errorLabel.isHidden = true

        Task {
            do {
                try await SupabaseAuthService.shared.verifyEmailOTP(email: email, token: code)
                await MainActor.run {
                    self.setLoading(false)
                    self.onVerified?()
                }
            } catch {
                await MainActor.run {
                    self.setLoading(false)
                    self.showError("Invalid or expired code. Please try again.")
                    self.shakeDigitFields()
                    self.clearDigitFields()
                }
            }
        }
    }

    @objc private func resendTapped() {
        resendButton.isEnabled = false
        resendButton.setTitle("Sending...", for: .normal)

        Task {
            do {
                try await SupabaseAuthService.shared.sendEmailOTP(email: email)
                await MainActor.run {
                    self.resendButton.setTitle("Code Sent!", for: .normal)
                    self.errorLabel.isHidden = true
                    // Re-enable after 30 seconds
                    DispatchQueue.main.asyncAfter(deadline: .now() + 30) {
                        self.resendButton.isEnabled = true
                        self.resendButton.setTitle("Resend Code", for: .normal)
                    }
                }
            } catch {
                await MainActor.run {
                    self.resendButton.isEnabled = true
                    self.resendButton.setTitle("Resend Code", for: .normal)
                    self.showError("Failed to resend code. Try again.")
                }
            }
        }
    }

    @objc private func dismissKeyboard() {
        view.endEditing(true)
    }

    @objc private func digitChanged(_ sender: UITextField) {
        guard let text = sender.text else { return }

        // Handle paste: if user pastes a 6-digit code into any field
        if text.count >= 6 {
            let digits = Array(text.prefix(6))
            for (i, field) in digitFields.enumerated() {
                field.text = String(digits[i])
                highlightField(field, active: false)
            }
            digitFields.last?.resignFirstResponder()
            // Auto-verify after paste
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                self.verifyTapped()
            }
            return
        }

        // Keep only the last character typed
        if text.count > 1 {
            sender.text = String(text.suffix(1))
        }

        // Move to next field
        if !text.isEmpty, sender.tag < 5 {
            let nextField = digitFields[sender.tag + 1]
            nextField.becomeFirstResponder()
            highlightField(sender, active: false)
            highlightField(nextField, active: true)
        }

        // Clear error when typing
        errorLabel.isHidden = true
    }

    // MARK: - Helpers

    private func setLoading(_ loading: Bool) {
        verifyButton.isEnabled = !loading
        verifyButton.setTitle(loading ? "" : "Verify Code", for: .normal)
        loading ? activityIndicator.startAnimating() : activityIndicator.stopAnimating()
        digitFields.forEach { $0.isEnabled = !loading }
    }

    private func showError(_ message: String) {
        errorLabel.text = message
        errorLabel.isHidden = false
    }

    private func clearDigitFields() {
        digitFields.forEach { $0.text = "" }
        digitFields.first?.becomeFirstResponder()
    }

    private func shakeDigitFields() {
        let animation = CAKeyframeAnimation(keyPath: "transform.translation.x")
        animation.timingFunction = CAMediaTimingFunction(name: .linear)
        animation.duration = 0.4
        animation.values = [-8, 8, -6, 6, -4, 4, 0]
        digitFields.forEach { $0.layer.add(animation, forKey: "shake") }
    }

    private func highlightField(_ field: UITextField, active: Bool) {
        UIView.animate(withDuration: 0.15) {
            field.layer.borderColor = active
                ? self.tealColor.cgColor
                : UIColor.white.withAlphaComponent(0.12).cgColor
            field.layer.borderWidth = active ? 2.0 : 1.0
        }
    }

    private func maskedEmail(_ email: String) -> String {
        let parts = email.components(separatedBy: "@")
        guard parts.count == 2 else { return email }
        let local = parts[0]
        let domain = parts[1]
        if local.count <= 2 {
            return "\(local)***@\(domain)"
        }
        let prefix = String(local.prefix(2))
        let suffix = String(local.suffix(1))
        return "\(prefix)***\(suffix)@\(domain)"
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

// MARK: - UITextFieldDelegate

extension OTPVerificationViewController: UITextFieldDelegate {

    func textField(_ textField: UITextField, shouldChangeCharactersIn range: NSRange, replacementString string: String) -> Bool {
        // Allow paste of 6+ digit string
        if string.count >= 6 {
            return true
        }

        // Only allow digits
        if !string.isEmpty && string.rangeOfCharacter(from: .decimalDigits) == nil {
            return false
        }

        // Handle backspace: move to previous field if current is empty
        if string.isEmpty {
            textField.text = ""
            if textField.tag > 0 {
                let prevField = digitFields[textField.tag - 1]
                prevField.becomeFirstResponder()
                highlightField(textField, active: false)
                highlightField(prevField, active: true)
            }
            return false
        }

        // If field already has text, move to next and put char there
        if let existing = textField.text, !existing.isEmpty, textField.tag < 5 {
            let nextField = digitFields[textField.tag + 1]
            nextField.text = string
            nextField.becomeFirstResponder()
            highlightField(textField, active: false)
            highlightField(nextField, active: true)
            return false
        }

        return true
    }

    func textFieldDidBeginEditing(_ textField: UITextField) {
        highlightField(textField, active: true)
    }

    func textFieldDidEndEditing(_ textField: UITextField) {
        highlightField(textField, active: false)
    }
}
