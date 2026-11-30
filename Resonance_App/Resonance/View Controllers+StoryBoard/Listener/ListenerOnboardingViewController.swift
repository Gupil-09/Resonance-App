//
//  ListenerOnboardingViewController.swift
//  Resonance
//
//  Collects first-time listener profile info (age, country, city).
//  Shown once after a Listener logs in for the first time.
//

import UIKit

class ListenerOnboardingViewController: UIViewController {

    // MARK: - Public API
    var user: User?
    /// Called after the user saves their onboarding data so the caller can
    /// proceed to the main app (e.g. present the Listener tab bar).
    var onComplete: (() -> Void)?

    // MARK: - Constants
    private let bgColor   = UIColor(red: 11/255,  green: 17/255,  blue: 24/255,  alpha: 1)
    private let cardColor = UIColor(red: 20/255,  green: 28/255,  blue: 38/255,  alpha: 1)
    private let fieldBg   = UIColor(red: 30/255,  green: 40/255,  blue: 52/255,  alpha: 1)
    private let teal      = UIColor(red: 64/255,  green: 224/255, blue: 208/255, alpha: 1)
    private let textColor = UIColor.white
    private let subtleText = UIColor(red: 156/255, green: 163/255, blue: 175/255, alpha: 1)

    // MARK: - Country Data
    private let countries: [String] = [
        "Afghanistan", "Albania", "Algeria", "Andorra", "Angola", "Argentina", "Armenia",
        "Australia", "Austria", "Azerbaijan", "Bahamas", "Bahrain", "Bangladesh", "Belarus",
        "Belgium", "Belize", "Bolivia", "Bosnia and Herzegovina", "Botswana", "Brazil",
        "Brunei", "Bulgaria", "Cambodia", "Cameroon", "Canada", "Chile", "China", "Colombia",
        "Croatia", "Cuba", "Cyprus", "Czech Republic", "Denmark", "Ecuador", "Egypt",
        "Ethiopia", "Finland", "France", "Georgia", "Germany", "Ghana", "Greece", "Guatemala",
        "Honduras", "Hungary", "Iceland", "India", "Indonesia", "Iran", "Iraq", "Ireland",
        "Israel", "Italy", "Jamaica", "Japan", "Jordan", "Kazakhstan", "Kenya", "Kuwait",
        "Latvia", "Lebanon", "Lithuania", "Luxembourg", "Malaysia", "Mexico", "Moldova",
        "Mongolia", "Morocco", "Mozambique", "Myanmar", "Nepal", "Netherlands", "New Zealand",
        "Nicaragua", "Nigeria", "North Korea", "Norway", "Oman", "Pakistan", "Panama",
        "Paraguay", "Peru", "Philippines", "Poland", "Portugal", "Qatar", "Romania", "Russia",
        "Saudi Arabia", "Senegal", "Serbia", "Singapore", "Slovakia", "South Africa",
        "South Korea", "Spain", "Sri Lanka", "Sudan", "Sweden", "Switzerland", "Syria",
        "Taiwan", "Tanzania", "Thailand", "Tunisia", "Turkey", "Uganda", "Ukraine",
        "United Arab Emirates", "United Kingdom", "United States", "Uruguay", "Uzbekistan",
        "Venezuela", "Vietnam", "Yemen", "Zimbabwe"
    ]
    private var selectedCountry = "United States"
    private var countryPicker: UIPickerView!

    // MARK: - UI Views
    private let scrollView   = UIScrollView()
    private let contentView  = UIView()
    private let headphonesIcon = UIImageView()
    private let titleLabel   = UILabel()
    private let subtitleLabel = UILabel()
    private let cardView     = UIView()

    private let ageTitleLabel     = UILabel()
    private let ageField          = UITextField()
    private let countryTitleLabel = UILabel()
    private let countryField      = UITextField()
    private let cityTitleLabel    = UILabel()
    private let cityField         = UITextField()

    private let continueButton = UIButton(type: .system)
    private let skipButton     = UIButton(type: .system)

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        setupLayout()

        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillShow(_:)), name: UIResponder.keyboardWillShowNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillHide(_:)), name: UIResponder.keyboardWillHideNotification, object: nil)
    }

    deinit { NotificationCenter.default.removeObserver(self) }

    // MARK: - Build UI

    private func setupLayout() {
        view.backgroundColor = bgColor

        // ── ScrollView ──────────────────────────────────────────────────────
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.showsVerticalScrollIndicator = false
        view.addSubview(scrollView)

        contentView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentView)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentView.topAnchor.constraint(equalTo: scrollView.topAnchor),
            contentView.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor),
            contentView.widthAnchor.constraint(equalTo: scrollView.widthAnchor)
        ])

        // ── Header Icon ──────────────────────────────────────────────────────
        headphonesIcon.image = UIImage(systemName: "headphones.circle.fill")
        headphonesIcon.tintColor = teal
        headphonesIcon.contentMode = .scaleAspectFit
        headphonesIcon.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(headphonesIcon)

        // ── Title ────────────────────────────────────────────────────────────
        titleLabel.text = "Tell us about yourself"
        titleLabel.font = UIFont.boldSystemFont(ofSize: 26)
        titleLabel.textColor = textColor
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 0
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(titleLabel)

        // ── Subtitle ─────────────────────────────────────────────────────────
        subtitleLabel.text = "Help us personalise your listening experience"
        subtitleLabel.font = UIFont.systemFont(ofSize: 15)
        subtitleLabel.textColor = subtleText
        subtitleLabel.textAlignment = .center
        subtitleLabel.numberOfLines = 0
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(subtitleLabel)

        // ── Card ─────────────────────────────────────────────────────────────
        cardView.backgroundColor = cardColor
        cardView.layer.cornerRadius = 20
        cardView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(cardView)

        // ── Fields inside card ───────────────────────────────────────────────
        let fieldStack = UIStackView(arrangedSubviews: [
            makeSection(label: ageTitleLabel,     title: "Age",
                        field: ageField,           placeholder: "e.g. 24",
                        keyboard: .numberPad),
            makeSection(label: countryTitleLabel, title: "Country",
                        field: countryField,       placeholder: "Select your country",
                        keyboard: .default),
            makeSection(label: cityTitleLabel,    title: "City",
                        field: cityField,          placeholder: "e.g. New York",
                        keyboard: .default)
        ])
        fieldStack.axis = .vertical
        fieldStack.spacing = 20
        fieldStack.translatesAutoresizingMaskIntoConstraints = false
        cardView.addSubview(fieldStack)

        // Country uses a picker instead of keyboard
        setupCountryPicker()

        // ── Continue Button ──────────────────────────────────────────────────
        continueButton.setTitle("Continue", for: .normal)
        continueButton.backgroundColor = teal
        continueButton.setTitleColor(.black, for: .normal)
        continueButton.titleLabel?.font = UIFont.boldSystemFont(ofSize: 17)
        continueButton.layer.cornerRadius = 14
        continueButton.translatesAutoresizingMaskIntoConstraints = false
        continueButton.addTarget(self, action: #selector(continueTapped), for: .touchUpInside)
        contentView.addSubview(continueButton)

        // ── Skip Button ──────────────────────────────────────────────────────
        skipButton.setTitle("Skip for now", for: .normal)
        skipButton.setTitleColor(subtleText, for: .normal)
        skipButton.titleLabel?.font = UIFont.systemFont(ofSize: 14)
        skipButton.translatesAutoresizingMaskIntoConstraints = false
        skipButton.addTarget(self, action: #selector(skipTapped), for: .touchUpInside)
        contentView.addSubview(skipButton)

        // ── Auto-Layout ──────────────────────────────────────────────────────
        NSLayoutConstraint.activate([
            headphonesIcon.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 40),
            headphonesIcon.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            headphonesIcon.widthAnchor.constraint(equalToConstant: 70),
            headphonesIcon.heightAnchor.constraint(equalToConstant: 70),

            titleLabel.topAnchor.constraint(equalTo: headphonesIcon.bottomAnchor, constant: 16),
            titleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            titleLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),

            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 8),
            subtitleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            subtitleLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),

            cardView.topAnchor.constraint(equalTo: subtitleLabel.bottomAnchor, constant: 28),
            cardView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            cardView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),

            fieldStack.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 24),
            fieldStack.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 20),
            fieldStack.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -20),
            fieldStack.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -24),

            continueButton.topAnchor.constraint(equalTo: cardView.bottomAnchor, constant: 28),
            continueButton.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            continueButton.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            continueButton.heightAnchor.constraint(equalToConstant: 54),

            skipButton.topAnchor.constraint(equalTo: continueButton.bottomAnchor, constant: 12),
            skipButton.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            skipButton.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -32)
        ])

        // Dismiss keyboard on tap outside
        let tap = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        tap.cancelsTouchesInView = false
        view.addGestureRecognizer(tap)
    }

    /// Builds a labelled text-field section for the form card.
    private func makeSection(label: UILabel, title: String, field: UITextField,
                              placeholder: String, keyboard: UIKeyboardType) -> UIView {
        label.text = title
        label.font = UIFont.systemFont(ofSize: 13, weight: .semibold)
        label.textColor = subtleText
        label.translatesAutoresizingMaskIntoConstraints = false

        field.backgroundColor = fieldBg
        field.layer.cornerRadius = 10
        field.borderStyle = .none
        field.textColor = textColor
        field.keyboardType = keyboard
        field.autocapitalizationType = keyboard == .default ? .words : .none
        field.autocorrectionType = .no
        field.returnKeyType = .done
        field.delegate = self
        field.translatesAutoresizingMaskIntoConstraints = false
        field.heightAnchor.constraint(equalToConstant: 48).isActive = true

        // Left padding
        let pad = UIView(frame: CGRect(x: 0, y: 0, width: 14, height: 48))
        field.leftView = pad
        field.leftViewMode = .always

        // Placeholder color
        field.attributedPlaceholder = NSAttributedString(
            string: placeholder,
            attributes: [.foregroundColor: UIColor(white: 1, alpha: 0.3)]
        )

        let stack = UIStackView(arrangedSubviews: [label, field])
        stack.axis = .vertical
        stack.spacing = 7
        return stack
    }

    // MARK: - Country Picker

    private func setupCountryPicker() {
        countryPicker = UIPickerView()
        countryPicker.delegate   = self
        countryPicker.dataSource = self

        // Select default country
        if let idx = countries.firstIndex(of: selectedCountry) {
            countryPicker.selectRow(idx, inComponent: 0, animated: false)
        }

        // Toolbar with Done button
        let toolbar = UIToolbar()
        toolbar.sizeToFit()
        toolbar.barStyle = .black
        toolbar.tintColor = teal
        let done = UIBarButtonItem(title: "Done", style: .done, target: self, action: #selector(countryPickerDone))
        let flex = UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil)
        toolbar.setItems([flex, done], animated: false)

        countryField.inputView = countryPicker
        countryField.inputAccessoryView = toolbar
        countryField.text = selectedCountry

        // Chevron right accessory
        let chevron = UIImageView(image: UIImage(systemName: "chevron.down"))
        chevron.tintColor = subtleText
        chevron.frame = CGRect(x: 0, y: 0, width: 32, height: 20)
        chevron.contentMode = .scaleAspectFit
        countryField.rightView = chevron
        countryField.rightViewMode = .always
        countryField.tintColor = .clear // hide cursor
    }

    // MARK: - Actions

    @objc private func countryPickerDone() {
        view.endEditing(true)
    }

    @objc private func continueTapped() {
        guard let ageText = ageField.text?.trimmingCharacters(in: .whitespaces),
              let age = Int(ageText), age >= 10, age <= 120 else {
            shake(continueButton)
            showValidationAlert(message: "Please enter a valid age (10–120).")
            return
        }

        let city = cityField.text?.trimmingCharacters(in: .whitespaces) ?? ""
        saveOnboardingData(age: age, country: selectedCountry, city: city)
        finishOnboarding()
    }

    @objc private func skipTapped() {
        if let uid = user?.id.uuidString {
            UserDefaults.standard.set(true, forKey: "listener_onboarding_completed_\(uid)")
        }
        finishOnboarding()
    }

    @objc private func dismissKeyboard() {
        view.endEditing(true)
    }

    // MARK: - Persistence

    private func saveOnboardingData(age: Int, country: String, city: String) {
        guard let uid = user?.id.uuidString else { return }
        let defaults = UserDefaults.standard
        defaults.set(true,    forKey: "listener_onboarding_completed_\(uid)")
        defaults.set(age,     forKey: "listener_onboarding_age_\(uid)")
        defaults.set(country, forKey: "listener_onboarding_country_\(uid)")
        defaults.set(city,    forKey: "listener_onboarding_city_\(uid)")

        // Save to Supabase for analytics
        guard let userId = user?.id else { return }
        Task {
            do {
                try await SupabaseDataService.shared.updateListenerProfile(
                    userId: userId, age: age, country: country, city: city
                )
            } catch {
            }
        }
    }

    // MARK: - Navigation

    private func finishOnboarding() {
        // Dismiss or call completion
        dismiss(animated: true) { [weak self] in
            self?.onComplete?()
        }
    }

    // MARK: - Helpers

    private func shake(_ view: UIView) {
        let animation = CAKeyframeAnimation(keyPath: "transform.translation.x")
        animation.timingFunction = CAMediaTimingFunction(name: .linear)
        animation.duration = 0.4
        animation.values = [-8, 8, -6, 6, -4, 4, 0]
        view.layer.add(animation, forKey: "shake")
    }

    private func showValidationAlert(message: String) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }

    // MARK: - Keyboard Handling

    @objc private func keyboardWillShow(_ notification: Notification) {
        guard let info = notification.userInfo,
              let kbFrame = (info[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue else { return }
        let inset = kbFrame.height - view.safeAreaInsets.bottom + 16
        scrollView.contentInset.bottom = inset
        scrollView.verticalScrollIndicatorInsets.bottom = inset
    }

    @objc private func keyboardWillHide(_ notification: Notification) {
        scrollView.contentInset.bottom = 0
        scrollView.verticalScrollIndicatorInsets.bottom = 0
    }
}

// MARK: - UITextFieldDelegate

extension ListenerOnboardingViewController: UITextFieldDelegate {
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        if textField == cityField {
            textField.resignFirstResponder()
        } else {
            textField.resignFirstResponder()
        }
        return true
    }
}

// MARK: - UIPickerViewDataSource / Delegate

extension ListenerOnboardingViewController: UIPickerViewDataSource, UIPickerViewDelegate {

    func numberOfComponents(in pickerView: UIPickerView) -> Int { 1 }

    func pickerView(_ pickerView: UIPickerView, numberOfRowsInComponent component: Int) -> Int {
        countries.count
    }

    func pickerView(_ pickerView: UIPickerView, titleForRow row: Int, forComponent component: Int) -> String? {
        countries[row]
    }

    func pickerView(_ pickerView: UIPickerView, didSelectRow row: Int, inComponent component: Int) {
        selectedCountry = countries[row]
        countryField.text = selectedCountry
    }

    func pickerView(_ pickerView: UIPickerView, attributedTitleForRow row: Int, forComponent component: Int) -> NSAttributedString? {
        NSAttributedString(string: countries[row],
                           attributes: [.foregroundColor: UIColor.white])
    }
}

// MARK: - Static Helper

extension ListenerOnboardingViewController {

    /// Returns true if the given user has already completed onboarding.
    static func hasCompletedOnboarding(for user: User) -> Bool {
        UserDefaults.standard.bool(forKey: "listener_onboarding_completed_\(user.id.uuidString)")
    }
}
