//
//  BookOwnershipViewController.swift
//  Gupil's Screens
//
//  Created by Gupil  on 21/11/25.
//

import UIKit
import PhotosUI
import UniformTypeIdentifiers

class BookOwnershipViewController: UITableViewController, UITextViewDelegate {
    
    @IBOutlet weak var declarationTextView: UITextView!
    @IBOutlet weak var checkboxButton: UIButton!
    @IBOutlet weak var continueButton: UIButton!
    
    var isCheckboxSelected = false
    
    /// Set to true when this screen is presented from the Listener "Switch to Author" flow.
    /// When true, tapping Continue will switch to the Author tab bar instead of going to BookDetails.
    var isFromListenerSwitch: Bool = false
    
    // Placeholder handling
    var placeholderColor = UIColor(red: 0.6, green: 0.6, blue: 0.6, alpha: 1.0)
    var isPlaceholderShowing = true
    let placeholderText = "Explain why you're submitting this book and confirm ownership..."
    
    // Track uploaded documents
    enum DocumentType: Int {
        case proofOfOwnership = 0
        case bookCover = 1
        case copyrightPage = 2
    }
    
    var uploadedDocuments: [DocumentType: UIImage] = [:]
    var savedDocumentPaths: [DocumentType: String] = [:] // Saved file paths
    var currentDocumentType: DocumentType?
    
    // Identity photo paths passed from previous screen
    var identityPhotoPaths: [String] = []
    var ownershipDeclarationText: String?
    
    override func viewDidLoad() {
        super.viewDidLoad()

        if identityPhotoPaths.isEmpty,
           let user = UserDataModel.shared.getCurrentUser(),
           let savedIdentityPhotoPath = UserDefaults.standard.string(forKey: "author_identity_photo_path_\(user.id.uuidString)"),
           !savedIdentityPhotoPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            identityPhotoPaths = [savedIdentityPhotoPath]
        }
        
        // Set up text view delegate
        declarationTextView.delegate = self
        
        // Show a custom back button so the user can go back to the listener side
        if isFromListenerSwitch {
            let backButton = UIButton(type: .system)
            backButton.frame = CGRect(x: 0, y: 0, width: 36, height: 36)
            
            // Dark circular background
            backButton.backgroundColor = UIColor(red: 0.13, green: 0.16, blue: 0.22, alpha: 1.0)
            backButton.layer.cornerRadius = 18
            backButton.clipsToBounds = true
            
            // Chevron icon
            let config = UIImage.SymbolConfiguration(pointSize: 14, weight: .semibold)
            let chevron = UIImage(systemName: "chevron.left", withConfiguration: config)
            backButton.setImage(chevron, for: .normal)
            backButton.tintColor = .white
            
            backButton.addTarget(self, action: #selector(cancelTapped), for: .touchUpInside)
            
            navigationItem.leftBarButtonItem = UIBarButtonItem(customView: backButton)
        }
    }
    
    @objc private func cancelTapped() {
        // Slide back left-to-right (like a pop)
        let transition = CATransition()
        transition.duration = 0.35
        transition.type = .push
        transition.subtype = .fromLeft
        transition.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        view.window?.layer.add(transition, forKey: kCATransition)
        dismiss(animated: false)
    }
    
    // MARK: - UITextViewDelegate
    
    func textViewDidBeginEditing(_ textView: UITextView) {
        if isPlaceholderShowing {
            textView.text = ""
            textView.textColor = UIColor.white
            isPlaceholderShowing = false
        }
    }
    
    func textViewDidEndEditing(_ textView: UITextView) {
        if textView.text.isEmpty || textView.text == "" {
            textView.text = placeholderText
            textView.textColor = placeholderColor
            isPlaceholderShowing = true
        }
    }
    
    @IBAction func checkboxTapped(_ sender: UIButton) {
        isCheckboxSelected.toggle()
        checkboxButton.isSelected = isCheckboxSelected
    }
    
    @IBAction func continueTapped(_ sender: UIButton) {
        // Check if all documents are uploaded
        guard uploadedDocuments.count == 3 else {
            let alert = UIAlertController(
                title: "Missing Documents",
                message: "Please upload all required documents before continuing.",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            present(alert, animated: true)
            return
        }
        
        // Check if declaration is filled
        guard !isPlaceholderShowing && !declarationTextView.text.isEmpty else {
            let alert = UIAlertController(
                title: "Declaration Required",
                message: "Please provide a declaration explaining your ownership.",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            present(alert, animated: true)
            return
        }
        
        // Check if checkbox is selected
        guard isCheckboxSelected else {
            let alert = UIAlertController(
                title: "Confirmation Required",
                message: "Please confirm that you have the legal right to upload these documents.",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            present(alert, animated: true)
            return
        }
        
        // All validations passed
        ownershipDeclarationText = declarationTextView.text.trimmingCharacters(in: .whitespacesAndNewlines)

        if isFromListenerSwitch {
            // Identity must be completed once before switching to author mode.
            if var user = UserDataModel.shared.getCurrentUser() {
                guard user.hasCompletedAuthorVerification else {
                    let alert = UIAlertController(
                        title: "Identity Verification Required",
                        message: "Please complete your identity verification first.",
                        preferredStyle: .alert
                    )
                    alert.addAction(UIAlertAction(title: "OK", style: .default))
                    present(alert, animated: true)
                    return
                }
                user.role = .author
                UserDataModel.shared.updateUser(user)
                AppLaunchPreferences.savePreferredRole(.author, for: user.id)
            }
        }

        // Always open BookDetails next so every new author flow captures book metadata
        // before admin verification is submitted. Use explicit push to avoid
        // storyboard segue misfires that can skip this screen.
        pushBookDetailsScreen()
    }
    
    // MARK: - Switch to Author Tab Bar
    
    private func switchToAuthorTabBar() {
        // Coming from listener flow: close playback/miniplayer before role switch.
        AudioPlayerManager.shared.clearPlayback()

        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        guard let authorTabBar = storyboard.instantiateViewController(withIdentifier: "AuthorTabBarController") as? AuthorTabBarController else { return }
        
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = windowScene.windows.first {
            window.rootViewController = authorTabBar
            UIView.transition(with: window, duration: 0.3, options: .transitionCrossDissolve, animations: nil)
        }
    }

    private func pushBookDetailsScreen() {
        guard let storyboard = self.storyboard else {
            return
        }

        guard let bookDetailsVC = storyboard.instantiateViewController(withIdentifier: "BookDetailsViewController") as? BookDetailsViewController else {
            return
        }

        // Pass collected verification payload to Book Details.
        bookDetailsVC.ownershipDocumentPaths = savedDocumentPaths
        bookDetailsVC.identityPhotoPaths = identityPhotoPaths
        bookDetailsVC.ownershipDeclarationText = ownershipDeclarationText
        bookDetailsVC.isFromListenerSwitchFlow = isFromListenerSwitch

        navigationController?.pushViewController(bookDetailsVC, animated: true)
    }
    
    // MARK: - Navigation
    
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        if segue.identifier == "showBookDetails",
           let bookDetailsVC = segue.destination as? BookDetailsViewController {
            // Pass the saved document paths
            bookDetailsVC.ownershipDocumentPaths = savedDocumentPaths
            // Pass identity photo paths
            bookDetailsVC.identityPhotoPaths = identityPhotoPaths
            bookDetailsVC.ownershipDeclarationText = ownershipDeclarationText
            bookDetailsVC.isFromListenerSwitchFlow = isFromListenerSwitch
        }
    }
    
    @IBAction func uploadFileTapped(_ sender: UIButton) {
        // Find the parent cell by traversing up the view hierarchy
        var view: UIView? = sender
        while view != nil && !(view is UITableViewCell) {
            view = view?.superview
        }
        
        guard let cell = view as? UITableViewCell,
              let indexPath = tableView.indexPath(for: cell) else {
            return
        }
        
        // Map cell index to document type
        switch indexPath.row {
        case 1:
            currentDocumentType = .proofOfOwnership
        case 2:
            currentDocumentType = .bookCover
        case 3:
            currentDocumentType = .copyrightPage
        default:
            return
        }
        
        showUploadOptions()
    }
    
    // MARK: - Upload Options
    
    func showUploadOptions() {
        let actionSheet = UIAlertController(
            title: "Upload Document",
            message: "Choose a source",
            preferredStyle: .actionSheet
        )
        
        // Camera option
        if UIImagePickerController.isSourceTypeAvailable(.camera) {
            actionSheet.addAction(UIAlertAction(title: "Take Photo", style: .default) { [weak self] _ in
                self?.presentCamera()
            })
        }
        
        // Photo Library option
        actionSheet.addAction(UIAlertAction(title: "Photo Library", style: .default) { [weak self] _ in
            self?.presentPhotoLibrary()
        })
        
        // Document picker option
        actionSheet.addAction(UIAlertAction(title: "Browse Files", style: .default) { [weak self] _ in
            self?.presentDocumentPicker()
        })
        
        // Cancel option
        actionSheet.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        // For iPad
        if let popoverController = actionSheet.popoverPresentationController {
            popoverController.sourceView = self.view
            popoverController.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 0, height: 0)
            popoverController.permittedArrowDirections = []
        }
        
        present(actionSheet, animated: true)
    }
    
    func presentCamera() {
        let imagePicker = UIImagePickerController()
        imagePicker.delegate = self
        imagePicker.sourceType = .camera
        imagePicker.allowsEditing = true
        present(imagePicker, animated: true)
    }
    
    func presentPhotoLibrary() {
        var configuration = PHPickerConfiguration()
        configuration.filter = .images
        configuration.selectionLimit = 1
        
        let picker = PHPickerViewController(configuration: configuration)
        picker.delegate = self
        present(picker, animated: true)
    }
    
    func presentDocumentPicker() {
        let documentPicker = UIDocumentPickerViewController(
            forOpeningContentTypes: [.image, .pdf],
            asCopy: true
        )
        documentPicker.delegate = self
        documentPicker.allowsMultipleSelection = false
        present(documentPicker, animated: true)
    }
    
    // MARK: - Handle Uploaded Document
    
    func handleUploadedDocument(_ image: UIImage) {
        guard let documentType = currentDocumentType else { return }
        
        uploadedDocuments[documentType] = image
        
        // Save image to disk using FileStorageManager
        let filename = "\(getDocumentName(for: documentType).replacingOccurrences(of: " ", with: "_"))_\(UUID().uuidString)"
        if let savedPath = FileStorageManager.shared.saveImage(image, withName: filename) {
            savedDocumentPaths[documentType] = savedPath
        }
        
        // Update button to show success
        let rowIndex = documentType.rawValue + 1
        if let cell = tableView.cellForRow(at: IndexPath(row: rowIndex, section: 0)) {
            if let button = findUploadButton(in: cell) {
                button.setTitle(" Uploaded", for: .normal)
            }
        }
        
        // Show success message
        let documentName = getDocumentName(for: documentType)
        let alert = UIAlertController(
            title: "Success",
            message: "\(documentName) uploaded successfully!",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
    
    func findUploadButton(in cell: UITableViewCell) -> UIButton? {
        for subview in cell.contentView.subviews {
            let containerView = subview
            for innerSubview in containerView.subviews {
                if let button = innerSubview as? UIButton {
                    return button
                }
            }
        }
        return nil
    }
    
    func getDocumentName(for type: DocumentType) -> String {
        switch type {
        case .proofOfOwnership:
            return "Proof of Ownership"
        case .bookCover:
            return "Book Cover"
        case .copyrightPage:
            return "Copyright Page"
        }
    }
}

// MARK: - UIImagePickerControllerDelegate & UINavigationControllerDelegate

extension BookOwnershipViewController: UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    
    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
        picker.dismiss(animated: true)
        
        if let editedImage = info[.editedImage] as? UIImage {
            handleUploadedDocument(editedImage)
        } else if let originalImage = info[.originalImage] as? UIImage {
            handleUploadedDocument(originalImage)
        }
    }
    
    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true)
    }
}

// MARK: - PHPickerViewControllerDelegate

extension BookOwnershipViewController: PHPickerViewControllerDelegate {
    
    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        
        guard let result = results.first else { return }
        
        result.itemProvider.loadObject(ofClass: UIImage.self) { [weak self] (object, error) in
            if let image = object as? UIImage {
                DispatchQueue.main.async {
                    self?.handleUploadedDocument(image)
                }
            }
        }
    }
}

// MARK: - UIDocumentPickerDelegate

extension BookOwnershipViewController: UIDocumentPickerDelegate {
    
    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard let url = urls.first else { return }
        
        guard url.startAccessingSecurityScopedResource() else { return }
        defer { url.stopAccessingSecurityScopedResource() }
        
        if let image = UIImage(contentsOfFile: url.path) {
            handleUploadedDocument(image)
        } else if let data = try? Data(contentsOf: url), let image = UIImage(data: data) {
            handleUploadedDocument(image)
        }
    }
    
    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        controller.dismiss(animated: true)
    }
}
