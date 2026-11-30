//
//  IdentityVerificationViewController.swift
//  Gupil's Screens
//
//  Created by Gupil  on 20/11/25.
//

import UIKit
import PhotosUI

// MARK: - Protocol for Data Storage (Dependency Injection)

protocol IdentityDataStorage {
    func saveIdentityData(fullName: String, penName: String, country: String, dateOfBirth: Date, photo: UIImage) -> Bool
}

// MARK: - View Controller

class IdentityVerificationViewController: UITableViewController {
    
    // MARK: - Dependencies (Injected)
    var dataStorage: IdentityDataStorage?
    var isFromListenerSwitchFlow: Bool = false
    /// When true, identity capture is treated as a one-time login gate and
    /// the flow dismisses instead of continuing to Book Ownership.
    var shouldDismissAfterIdentityCapture: Bool = false
    
    // MARK: - Outlets
    @IBOutlet weak var fullNameTextField: UITextField!
    @IBOutlet weak var penNameTextField: UITextField!  // New: Pen name field
    @IBOutlet weak var dateOfBirthLabel: UILabel!
    @IBOutlet weak var datePicker: UIDatePicker!
    @IBOutlet weak var datePickerCell: UITableViewCell!
    @IBOutlet weak var countryButton: UIButton!
    @IBOutlet weak var continueButton: UIButton!
    
    // MARK: - Private Properties
    private var isDatePickerVisible = false
    private let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "dd/MM/yyyy"
        return formatter
    }()
    
    private let dateOfBirthRow = 4  // Updated: was 3, now 4 after adding pen name field
    private let datePickerRow = 5   // Updated: was 4, now 5 after adding pen name field
    private let datePickerHeight: CGFloat = 216
    
    private var selectedIDPhoto: UIImage?
    private var selectedCountry: String?
    private var selectedDateOfBirth: Date?
    private let identityPhotoRow = 6  // Updated: was 5, now 6 after adding pen name field

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupDatePicker()
        setupCountryMenu()
        setupKeyboardDismissal()
    }
    
    // MARK: - UI Setup (Separated from business logic)
    
    private func setupUI() {
        tableView.contentInset = UIEdgeInsets(top: -35, left: 0, bottom: 0, right: 0)
    }

    private func setupKeyboardDismissal() {
        fullNameTextField?.delegate = self
        penNameTextField?.delegate = self

        fullNameTextField?.returnKeyType = .next
        penNameTextField?.returnKeyType = .done

        tableView.keyboardDismissMode = .onDrag

        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        tapGesture.cancelsTouchesInView = false
        tableView.addGestureRecognizer(tapGesture)
    }

    @objc private func dismissKeyboard() {
        view.endEditing(true)
    }
    
    private func setupDatePicker() {
        // Set maximum date to 18 years ago (minimum age requirement)
        let eighteenYearsAgo = Calendar.current.date(byAdding: .year, value: -18, to: Date()) ?? Date()
        datePicker.maximumDate = eighteenYearsAgo
        
        datePicker.setValue(UIColor.white, forKey: "textColor")
        datePicker.overrideUserInterfaceStyle = .dark
    }
    
    // MARK: - Date Picker Actions
    
    @IBAction func datePickerValueChanged(_ sender: UIDatePicker) {
        selectedDateOfBirth = sender.date
        dateOfBirthLabel.text = dateFormatter.string(from: sender.date)
        dateOfBirthLabel.textColor = .white
    }
    
    // MARK: - Country Dropdown Setup
    
    private func setupCountryMenu() {
        let countries = getCountryList()
        let menuActions = countries.map { country in
            createCountryAction(code: country.code, name: country.name)
        }
        countryButton.menu = UIMenu(title: "Select Country", children: menuActions)
    }
    
    private func getCountryList() -> [(code: String, name: String)] {
        let regionCodes: [String]
        if #available(iOS 16.0, *) {
            regionCodes = Locale.Region.isoRegions.map(\.identifier)
        } else {
            regionCodes = Locale.isoRegionCodes
        }

        return regionCodes.compactMap { code in
            guard let name = Locale.current.localizedString(forRegionCode: code) else { return nil }
            return (code: code, name: name)
        }.sorted { $0.name < $1.name }
    }
    
    private func createCountryAction(code: String, name: String) -> UIAction {
        let flag = flagEmoji(for: code)
        return UIAction(title: "\(flag) \(name)") { [weak self] _ in
            self?.selectCountry(code: code, name: name)
        }
    }
    
    private func flagEmoji(for countryCode: String) -> String {
        return countryCode.unicodeScalars
            .compactMap { UnicodeScalar(127397 + $0.value) }
            .map { String($0) }
            .joined()
    }
    
    private func selectCountry(code: String, name: String) {
        selectedCountry = name
        let displayText = "\(flagEmoji(for: code)) \(name)"
        countryButton.setTitle(displayText, for: .normal)
        countryButton.setTitleColor(.white, for: .normal)
    }
    
    private func toggleDatePicker() {
        isDatePickerVisible.toggle()
        tableView.beginUpdates()
        datePickerCell?.isHidden = !isDatePickerVisible
        tableView.endUpdates()
    }
    
    // MARK: - Validation (Business Logic)
    
    private func validateAllFields() -> ValidationResult {
        var missingFields: [String] = []
        
        if fullNameTextField?.text?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty != false {
            missingFields.append("Full Name")
        }
        
        if penNameTextField?.text?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty != false {
            missingFields.append("Pen Name")
        }
        
        if selectedCountry?.isEmpty != false {
            missingFields.append("Country")
        }
        
        if selectedDateOfBirth == nil {
            missingFields.append("Date of Birth")
        } else if let dob = selectedDateOfBirth {
            // Validate age is at least 18 years
            let calendar = Calendar.current
            let ageComponents = calendar.dateComponents([.year], from: dob, to: Date())
            if let age = ageComponents.year, age < 18 {
                missingFields.append("You must be at least 18 years old")
            }
        }
        
        if selectedIDPhoto == nil {
            missingFields.append("Identity Photo")
        }
        
        return ValidationResult(isValid: missingFields.isEmpty, missingFields: missingFields)
    }
    
    private struct ValidationResult {
        let isValid: Bool
        let missingFields: [String]
    }
    
    private func showValidationError(missingFields: [String]) {
        let message = "Please complete the following fields:\n\n• " + missingFields.joined(separator: "\n• ")
        showAlert(title: "Missing Information", message: message)
    }
    
    // MARK: - Continue Action
    
    @IBAction func continueButtonTapped(_ sender: UIButton) {
        let validation = validateAllFields()
        
        if validation.isValid {
            saveDataAndProceed()
        } else {
            showValidationError(missingFields: validation.missingFields)
        }
    }
    
    private func saveDataAndProceed() {
        guard let fullName = fullNameTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines),
              let country = selectedCountry,
              let dob = selectedDateOfBirth,
              let idPhoto = selectedIDPhoto else { return }
        
        // Get pen name from text field or from UserDefaults (if set via alert)
        var penName = penNameTextField?.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        
        if penName.isEmpty, let user = UserDataModel.shared.getCurrentUser() {
            penName = UserDefaults.standard.string(forKey: "author_pen_name_\(user.id.uuidString)") ?? fullName
        }
        
        if penName.isEmpty {
            penName = fullName // Last resort fallback
        }
        
        // Save identity photo to file system
        let idFilename = "identity_photo_\(UUID().uuidString)"
        
        guard let idPhotoPath = FileStorageManager.shared.saveImage(idPhoto, withName: idFilename) else {
            showAlert(title: "Error", message: "Failed to save your photo. Please try again.")
            return
        }
        
        
        // Save pen name to UserDefaults for author creation
        if let user = UserDataModel.shared.getCurrentUser() {
            UserDefaults.standard.set(penName, forKey: "author_pen_name_\(user.id.uuidString)")
            UserDefaults.standard.set(idPhotoPath, forKey: "author_identity_photo_path_\(user.id.uuidString)")
        }
        
        // Use injected dependency if available
        if let storage = dataStorage {
            _ = storage.saveIdentityData(fullName: fullName, penName: penName, country: country, dateOfBirth: dob, photo: idPhoto)
        }

        if shouldDismissAfterIdentityCapture {
            let alert = UIAlertController(
                title: "Identity Saved",
                message: "Your identity is verified for this account. You can now submit books for admin approval.",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "Continue", style: .default) { [weak self] _ in
                self?.dismiss(animated: true)
            })
            present(alert, animated: true)
            return
        }

        // Pass identity photo path to next screen
        performSegue(withIdentifier: "showBookOwnership", sender: [idPhotoPath])
    }
    
    // MARK: - Navigation
    
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        if segue.identifier == "showBookOwnership",
           let bookOwnershipVC = segue.destination as? BookOwnershipViewController,
           let identityPhotoPaths = sender as? [String],
           !identityPhotoPaths.isEmpty {
            bookOwnershipVC.identityPhotoPaths = identityPhotoPaths
            bookOwnershipVC.isFromListenerSwitch = isFromListenerSwitchFlow
        }
    }
    
    // MARK: - Button Actions
    
    @IBAction func chooseFileButtonTapped(_ sender: UIButton) {
        showPhotoSourceActionSheet(allowsDocumentPicker: true)
    }
    
    // MARK: - Photo Selection
    
    private func showPhotoSourceActionSheet(allowsDocumentPicker: Bool) {
        let actionSheet = UIAlertController(title: "Select Photo", message: "Choose a source", preferredStyle: .actionSheet)
        
        if UIImagePickerController.isSourceTypeAvailable(.camera) {
            actionSheet.addAction(UIAlertAction(title: "Camera", style: .default) { [weak self] _ in
                self?.presentCamera()
            })
        }
        
        actionSheet.addAction(UIAlertAction(title: "Photo Library", style: .default) { [weak self] _ in
            self?.presentPhotoLibrary()
        })
        
        if allowsDocumentPicker {
            actionSheet.addAction(UIAlertAction(title: "Browse Files", style: .default) { [weak self] _ in
                self?.presentDocumentPicker()
            })
        }
        
        actionSheet.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        configurePopoverIfNeeded(for: actionSheet)
        present(actionSheet, animated: true)
    }
    
    private func configurePopoverIfNeeded(for controller: UIAlertController) {
        if let popover = controller.popoverPresentationController {
            popover.sourceView = view
            popover.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 0, height: 0)
            popover.permittedArrowDirections = []
        }
    }
    
    private func presentCamera() {
        let imagePicker = UIImagePickerController()
        imagePicker.delegate = self
        imagePicker.sourceType = .camera
        imagePicker.allowsEditing = true
        imagePicker.cameraDevice = .rear
        present(imagePicker, animated: true)
    }
    
    private func presentPhotoLibrary() {
        var configuration = PHPickerConfiguration()
        configuration.filter = .images
        configuration.selectionLimit = 1
        
        let picker = PHPickerViewController(configuration: configuration)
        picker.delegate = self
        present(picker, animated: true)
    }
    
    private func presentDocumentPicker() {
        let documentPicker = UIDocumentPickerViewController(forOpeningContentTypes: [.image, .pdf])
        documentPicker.delegate = self
        documentPicker.allowsMultipleSelection = false
        present(documentPicker, animated: true)
    }
    
    // MARK: - Handle Selected Image
    
    private func handleSelectedImage(_ image: UIImage) {
        selectedIDPhoto = image
        showAlert(title: "Success", message: "Photo uploaded successfully!")
        updateIdentityPhotoButtonTitle(" Photo Uploaded")
    }
    
    private func updateIdentityPhotoButtonTitle(_ title: String) {
        guard let cell = tableView.cellForRow(at: IndexPath(row: identityPhotoRow, section: 0)),
              let button = cell.contentView.subviews.first(where: { $0 is UIButton }) as? UIButton else { return }
        
        button.setTitle(title, for: .normal)
        button.tintColor = .systemGreen
    }
    
    private func showAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
    
    // MARK: - UITableViewDelegate
    
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        dismissKeyboard()
        
        // Date of Birth cell tapped
        if indexPath.row == dateOfBirthRow {
            toggleDatePicker()
        }
    }
    
    override func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        // Date picker cell
        if indexPath.row == datePickerRow {
            if isDatePickerVisible {
                return datePickerHeight
            } else {
                return 0
            }
        }
        
        return super.tableView(tableView, heightForRowAt: indexPath)
    }
}

// MARK: - UIImagePickerControllerDelegate & UINavigationControllerDelegate

extension IdentityVerificationViewController: UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    
    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
        picker.dismiss(animated: true, completion: nil)
        
        if let editedImage = info[.editedImage] as? UIImage {
            handleSelectedImage(editedImage)
        } else if let originalImage = info[.originalImage] as? UIImage {
            handleSelectedImage(originalImage)
        }
    }
    
    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true, completion: nil)
    }
}

// MARK: - PHPickerViewControllerDelegate

extension IdentityVerificationViewController: PHPickerViewControllerDelegate {
    
    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true, completion: nil)
        
        guard let result = results.first else { return }
        
        result.itemProvider.loadObject(ofClass: UIImage.self) { [weak self] (object, error) in
            if let image = object as? UIImage {
                DispatchQueue.main.async {
                    self?.handleSelectedImage(image)
                }
            }
        }
    }
}

// MARK: - UIDocumentPickerDelegate

extension IdentityVerificationViewController: UIDocumentPickerDelegate {
    
    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard let url = urls.first else { return }
        
        guard url.startAccessingSecurityScopedResource() else { return }
        defer { url.stopAccessingSecurityScopedResource() }
        
        if let image = UIImage(contentsOfFile: url.path) {
            handleSelectedImage(image)
        } else if let data = try? Data(contentsOf: url), let image = UIImage(data: data) {
            handleSelectedImage(image)
        }
    }
    
    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        controller.dismiss(animated: true)
    }
}

// MARK: - Default Implementation of IdentityDataStorage

extension AuthorDataModel: IdentityDataStorage {
    func saveIdentityData(fullName: String, penName: String, country: String, dateOfBirth: Date, photo: UIImage) -> Bool {
        guard var currentUser = UserDataModel.shared.getCurrentUser() else {
            return false
        }

        currentUser.fullName = fullName
        if currentUser.role != .admin {
            currentUser.role = .author
        }
        currentUser.hasCompletedAuthorVerification = true
        UserDataModel.shared.updateUser(currentUser)
        UserDataModelSupabase.shared.setCurrentUser(currentUser)
        AppLaunchPreferences.savePreferredRole(.author)

        // Persist identity metadata for future verification submissions.
        let userKey = currentUser.id.uuidString
        UserDefaults.standard.set(country, forKey: "author_identity_country_\(userKey)")
        UserDefaults.standard.set(dateOfBirth.timeIntervalSince1970, forKey: "author_identity_dob_\(userKey)")
        UserDefaults.standard.set(penName, forKey: "author_pen_name_\(userKey)")

        Task {
            var patchedUser = currentUser

            do {
                let imageURL = try await SupabaseDataService.shared.uploadProfileImage(photo, userId: currentUser.id)
                patchedUser.profileImageURL = imageURL
            } catch {
            }

            do {
                try await UserDataModelSupabase.shared.updateUser(patchedUser)
                UserDataModel.shared.updateUser(patchedUser)
                UserDataModelSupabase.shared.setCurrentUser(patchedUser)
            } catch {
            }

            do {
                var localAuthor = AuthorDataModel.shared.getAuthor(for: currentUser.id)
                    ?? Author(userId: currentUser.id, penName: penName, bio: nil, genres: [])
                localAuthor.penName = penName
                localAuthor.profileImageURL = patchedUser.profileImageURL

                if AuthorDataModel.shared.getAuthorById(localAuthor.id) != nil {
                    AuthorDataModel.shared.updateAuthor(localAuthor)
                } else {
                    AuthorDataModel.shared.createAuthor(localAuthor)
                }

                // Resolve existing author row (or create once), then update profile fields.
                guard var syncedAuthor = try await AuthorDataModelSupabase.shared.resolveBestAuthorMatch(
                    for: patchedUser,
                    localAuthor: localAuthor,
                    allowCreate: true
                ) else {
                    throw NSError(
                        domain: "IdentityVerification",
                        code: -1,
                        userInfo: [NSLocalizedDescriptionKey: "Could not resolve author row in Supabase"]
                    )
                }

                syncedAuthor.penName = penName
                syncedAuthor.profileImageURL = patchedUser.profileImageURL

                try await SupabaseDataService.shared.updateAuthor(syncedAuthor)
                AuthorDataModel.shared.replaceLocalAuthor(for: patchedUser.id, with: syncedAuthor)
            } catch {
            }
        }

        return true
    }
}

// MARK: - UITextFieldDelegate

extension IdentityVerificationViewController: UITextFieldDelegate {
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        if textField == fullNameTextField {
            penNameTextField?.becomeFirstResponder()
        } else {
            textField.resignFirstResponder()
        }
        return true
    }
}
