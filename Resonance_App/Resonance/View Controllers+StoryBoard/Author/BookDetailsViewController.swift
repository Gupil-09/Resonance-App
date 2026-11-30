//
//  BookDetailsViewController.swift
//  Gupil's Screens
//
//  Created by Gupil  on 21/11/25.
//

import UIKit
import UniformTypeIdentifiers
import PhotosUI

class BookDetailsViewController: UITableViewController, UITextViewDelegate, UIDocumentPickerDelegate {
    
    @IBOutlet weak var titleTextField: UITextField!
    @IBOutlet weak var descriptionTextView: UITextView!
    @IBOutlet weak var charCounterLabel: UILabel!
    @IBOutlet weak var genreButton: UIButton!
    // Chapter inputs removed - chapters are auto-detected from PDF by backend
    @IBOutlet weak var uploadContainer: UIView!
    @IBOutlet weak var manuscriptStatusIconView: UIImageView!
    @IBOutlet weak var manuscriptStatusTitleLabel: UILabel!
    @IBOutlet weak var manuscriptStatusSubtitleLabel: UILabel!
    @IBOutlet weak var createButton: UIButton!
    
    var selectedGenre: String?
    var maxDescriptionLength = 500
    var placeholderColor = UIColor(red: 0.612, green: 0.639, blue: 0.686, alpha: 1.0)
    var isPlaceholderShowing = true
    
    // Ownership documents passed from previous screen
    var ownershipDocumentPaths: [BookOwnershipViewController.DocumentType: String] = [:]
    
    // Identity photo paths passed from verification flow
    var identityPhotoPaths: [String] = []
    var ownershipDeclarationText: String?
    var isFromListenerSwitchFlow: Bool = false
    
    // Cover image and manuscript for this screen
    var selectedCoverImage: UIImage?
    var selectedManuscriptURL: URL?
    
    private let submitButtonDefaultTitle = "Admin Approval"
    private var isSubmittingForApproval = false

    private func verificationDebugLog(_ message: String) {
#if DEBUG
        print("[VerificationEmailDebug][BookDetailsVC] \(message)")
#endif
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        createButton.setTitle(submitButtonDefaultTitle, for: .normal)
        updateManuscriptUploadUI()
    }

    private func updateManuscriptUploadUI() {
        let accentColor = UIColor(red: 64/255, green: 224/255, blue: 208/255, alpha: 1.0)
        let mutedTextColor = UIColor(red: 0.612, green: 0.639, blue: 0.686, alpha: 1.0)
        let defaultBorderColor = UIColor(red: 0.255, green: 0.298, blue: 0.380, alpha: 1.0)
        let successColor = UIColor(red: 0.216, green: 0.812, blue: 0.545, alpha: 1.0)

        if let selectedManuscriptURL {
            manuscriptStatusIconView.image = UIImage(systemName: "checkmark.circle.fill")
            manuscriptStatusIconView.tintColor = successColor
            manuscriptStatusTitleLabel.text = "Manuscript uploaded successfully"
            manuscriptStatusTitleLabel.textColor = .white
            manuscriptStatusSubtitleLabel.text = selectedManuscriptURL.lastPathComponent
            manuscriptStatusSubtitleLabel.textColor = successColor
            uploadContainer.layer.borderColor = successColor.cgColor
            return
        }

        manuscriptStatusIconView.image = UIImage(systemName: "bookmark")
        manuscriptStatusIconView.tintColor = accentColor
        manuscriptStatusTitleLabel.text = "Upload your manuscript"
        manuscriptStatusTitleLabel.textColor = mutedTextColor
        manuscriptStatusSubtitleLabel.text = "PDF, DOC, DOCX, or TXT files"
        manuscriptStatusSubtitleLabel.textColor = mutedTextColor
        uploadContainer.layer.borderColor = defaultBorderColor.cgColor
    }
    
    @IBAction func genreButtonTapped(_ sender: UIButton) {
        let alertController = UIAlertController(title: "Choose Your Genre", message: nil, preferredStyle: .actionSheet)
        
        let genres = ["Fiction", "Non-Fiction", "Mystery", "Romance", "Science Fiction", "Fantasy", "Biography", "Self-Help", "History", "Thriller"]
        
        var index = 0
        while index < genres.count {
            let genre = genres[index]
            let action = UIAlertAction(title: genre, style: .default) { _ in
                self.selectedGenre = genre
                self.genreButton.setTitle(genre, for: .normal)
                self.genreButton.setTitleColor(UIColor.white, for: .normal)
            }
            alertController.addAction(action)
            index = index + 1
        }
        
        let cancelAction = UIAlertAction(title: "Cancel", style: .cancel)
        alertController.addAction(cancelAction)
        
        if let popover = alertController.popoverPresentationController {
            popover.sourceView = sender
            popover.sourceRect = sender.bounds
        }
        
        present(alertController, animated: true)
    }
    
    @IBAction func uploadTapped(_ sender: UITapGestureRecognizer) {
        let alertController = UIAlertController(title: "Upload Options", message: "Choose what to upload", preferredStyle: .actionSheet)
        
        let coverImageAction = UIAlertAction(title: "Upload Book Cover", style: .default) { _ in
            self.presentImagePicker()
        }
        alertController.addAction(coverImageAction)
        
        let manuscriptAction = UIAlertAction(title: "Upload Manuscript (PDF/DOC)", style: .default) { _ in
            self.presentDocumentPicker()
        }
        alertController.addAction(manuscriptAction)
        
        let cancelAction = UIAlertAction(title: "Cancel", style: .cancel)
        alertController.addAction(cancelAction)
        
        if let popover = alertController.popoverPresentationController {
            popover.sourceView = self.uploadContainer
            popover.sourceRect = self.uploadContainer.bounds
        }
        
        present(alertController, animated: true)
    }
    
    func presentImagePicker() {
        var configuration = PHPickerConfiguration()
        configuration.filter = .images
        configuration.selectionLimit = 1
        
        let picker = PHPickerViewController(configuration: configuration)
        picker.delegate = self
        present(picker, animated: true)
    }
    
    func presentDocumentPicker() {
        let documentPicker = UIDocumentPickerViewController(forOpeningContentTypes: [.pdf, .plainText, .rtf, UTType(filenameExtension: "doc")!, UTType(filenameExtension: "docx")!], asCopy: true)
        documentPicker.delegate = self
        documentPicker.allowsMultipleSelection = false
        present(documentPicker, animated: true)
    }
    
    // Chapter input removed - backend auto-detects chapters from PDF using PyMuPDF
    // Old @IBAction func addChapterTapped has been removed
    
    // MARK: - Validation
    
    private struct ValidationResult {
        let isValid: Bool
        let missingFields: [String]
    }
    
    private func validateBookCreation() -> ValidationResult {
        var missingFields: [String] = []
        
        if titleTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty != false {
            missingFields.append("Book Title")
        }
        
        if selectedGenre == nil {
            missingFields.append("Genre")
        }
        
        if selectedManuscriptURL == nil {
            missingFields.append("Manuscript (PDF/DOC)")
        }
        
        return ValidationResult(isValid: missingFields.isEmpty, missingFields: missingFields)
    }
    
    private func showValidationError(missingFields: [String]) {
        let message = "Please complete the following:\n\n• " + missingFields.joined(separator: "\n• ")
        showAlert(message: message)
    }
    
    @IBAction func createBookTapped(_ sender: UIButton) {
        guard !isSubmittingForApproval else { return }
        
        // Validate all required fields
        let validation = validateBookCreation()
        if !validation.isValid {
            showValidationError(missingFields: validation.missingFields)
            return
        }
        
        guard let title = titleTextField.text, !title.isEmpty else {
            return
        }
        
        guard let genreString = selectedGenre else {
            return
        }
        
        
        var description = ""
        if !isPlaceholderShowing {
            description = descriptionTextView.text
        }
        
        // Convert genre string to AuthorGenre enum
        let genre: AuthorGenre
        switch genreString {
        case "Fiction": genre = .fiction
        case "Non-Fiction": genre = .nonFiction
        case "Mystery": genre = .mystery
        case "Romance": genre = .romance
        case "Science Fiction": genre = .sciFi
        case "Fantasy": genre = .fantasy
        case "Biography": genre = .biography
        case "Self-Help": genre = .selfHelp
        case "Thriller": genre = .thriller
        default: genre = .fiction
        }
        
        // Get current user
        guard let currentUser = UserDataModel.shared.getCurrentUser() else {
            showAlert(message: "Error: No user logged in")
            return
        }
        
        // Get or create author
        var author: Author
        if let existingAuthor = AuthorDataModel.shared.getAuthor(for: currentUser.id) {
            author = existingAuthor
        } else {
            let penName = UserDefaults.standard.string(forKey: "author_pen_name_\(currentUser.id.uuidString)") ?? currentUser.fullName
            author = Author(userId: currentUser.id, penName: penName, bio: nil, genres: [genre])
            AuthorDataModel.shared.createAuthor(author)
        }
        
        // Create new book
        var newBook = Book(
            authorId: author.id,
            title: title,
            description: description,
            genre: genre,
            status: .pendingApproval
        )
        newBook.awaitingVerification = true
        
        //  Chapters will be AUTO-DETECTED from PDF by backend
        // Backend uses PyMuPDF to detect chapter headings by font size + regex patterns
        // Chapters are populated when generation completes via GenerationStatusTracker
        newBook.chapters = []  // Empty - backend populates from PDF
        
        // Save cover image locally AND upload to Supabase immediately
        if let coverImage = selectedCoverImage {
            let coverFilename = "cover_\(newBook.id.uuidString)"
            
            // Save locally for backup
            if let coverPath = FileStorageManager.shared.saveImage(coverImage, withName: coverFilename) {
                newBook.coverImagePath = coverPath
            }
            
            // Upload to Supabase storage immediately and get URL
            Task { [bookId = newBook.id] in
                do {
                    let supabaseURL = try await AuthorDataModelSupabase.shared.uploadCoverImage(coverImage, for: bookId)
                    
                    // Update the book with Supabase URL
                    if let updatedAuthor = AuthorDataModel.shared.getAuthorById(author.id),
                       var bookToUpdate = updatedAuthor.books.first(where: { $0.id == bookId }) {
                        bookToUpdate.coverImageURL = supabaseURL
                        _ = AuthorDataModel.shared.updateBook(bookToUpdate, for: author.id)
                        
                        // Sync to Supabase immediately
                        try? await AuthorDataModelSupabase.shared.updateBook(bookToUpdate)
                    }
                } catch {
                }
            }
        }
        
        // Save manuscript locally AND upload to Supabase
        if let manuscriptURL = selectedManuscriptURL {
            let manuscriptFilename = "manuscript_\(newBook.id.uuidString).\(manuscriptURL.pathExtension)"
            
            // Save locally
            if let manuscriptPath = FileStorageManager.shared.saveDocument(from: manuscriptURL, withName: manuscriptFilename) {
                newBook.manuscriptPath = manuscriptPath
            }
            
            // Upload to Supabase storage
            Task { [bookId = newBook.id, manuscriptURL] in
                do {
                    let supabaseURL = try await AuthorDataModelSupabase.shared.uploadManuscript(manuscriptURL, for: bookId)
                    
                    // Persist cloud manuscript URL for cross-device generation.
                    if let updatedAuthor = AuthorDataModel.shared.getAuthorById(author.id),
                       var bookToUpdate = updatedAuthor.books.first(where: { $0.id == bookId }) {
                        bookToUpdate.manuscriptPath = supabaseURL
                        _ = AuthorDataModel.shared.updateBook(bookToUpdate, for: author.id)
                        try? await AuthorDataModelSupabase.shared.updateBook(bookToUpdate)
                    }
                } catch {
                }
            }
        }
        
        // Add ownership document paths from previous screen
        var ownershipPaths: [String] = []
        if let proofPath = ownershipDocumentPaths[.proofOfOwnership] {
            ownershipPaths.append(proofPath)
        }
        if let copyrightPath = ownershipDocumentPaths[.copyrightPage] {
            ownershipPaths.append(copyrightPath)
        }
        newBook.ownershipDocumentPaths = ownershipPaths
        
        // Add book cover from ownership screen if it was uploaded there
        if newBook.coverImagePath == nil, let bookCoverPath = ownershipDocumentPaths[.bookCover] {
            newBook.coverImagePath = bookCoverPath
            
            // Also upload this cover to Supabase
            Task { [bookId = newBook.id, coverPath = bookCoverPath] in
                let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                let imageURL = documentsURL.appendingPathComponent(coverPath)
                
                if FileManager.default.fileExists(atPath: imageURL.path),
                   let imageData = try? Data(contentsOf: imageURL),
                   let image = UIImage(data: imageData) {
                    do {
                        let supabaseURL = try await AuthorDataModelSupabase.shared.uploadCoverImage(image, for: bookId)
                        
                        // Update book with Supabase URL
                        if let updatedAuthor = AuthorDataModel.shared.getAuthorById(author.id),
                           var bookToUpdate = updatedAuthor.books.first(where: { $0.id == bookId }) {
                            bookToUpdate.coverImageURL = supabaseURL
                            _ = AuthorDataModel.shared.updateBook(bookToUpdate, for: author.id)
                            try? await AuthorDataModelSupabase.shared.updateBook(bookToUpdate)
                        }
                    } catch {
                    }
                }
            }
        }
        
        // Get voice sample path from author if available
        if let voicePath = author.voiceSamplePath {
            newBook.voiceSamplePath = voicePath
        }
        
        // Log final book state before saving
        
        // Store identity document paths in book
        newBook.identityDocumentPaths = identityPhotoPaths
        
        // Save book
        let success = AuthorDataModel.shared.addBook(newBook, to: author.id)
        
        if success {
            setSubmissionState(isSubmitting: true)
            
            
            // Verify the book was saved
            if let savedAuthor = AuthorDataModel.shared.getAuthor(for: author.userId) {
                
                // Verify the specific book we just added
                _ = savedAuthor.books.first(where: { $0.id == newBook.id })
            } else {
            }
            
            // Force reload from disk to verify persistence
            AuthorDataModel.shared.reloadFromDisk()
            
            if let diskAuthor = AuthorDataModel.shared.getAuthor(for: author.userId),
               diskAuthor.books.first(where: { $0.id == newBook.id }) != nil {
            } else {
            }
            
            
            // Every created book now goes through admin approval before generation.
            Task { [weak self] in
                guard let self else { return }
                self.verificationDebugLog("submission task started localBookId=\(newBook.id.uuidString) title=\(title)")
                let synced = await self.createVerificationRequest(for: author, book: newBook)
                self.verificationDebugLog("submission task completed syncedToSupabase=\(synced)")
                await MainActor.run {
                    self.setSubmissionState(isSubmitting: false)
                    self.presentSubmissionResultAlert(forTitle: title, syncedToSupabase: synced)
                }
            }
        } else {
            showAlert(message: "Failed to create book. Please try again.")
        }
    }
    
    func navigateToDraftTab() {
        if isFromListenerSwitchFlow {
            switchToAuthorDraftTab()
            return
        }

        // Find the tab bar controller and switch to Draft tab (index 1)
        if let tabBarController = self.tabBarController as? AuthorTabBarController {
            tabBarController.selectedIndex = 1 // Draft tab
        }
        
        // Pop to root to go back to Draft screen
        navigationController?.popToRootViewController(animated: true)
    }

    private func switchToAuthorDraftTab() {
        // Coming from listener role-switch flow: close playback/miniplayer before root swap.
        AudioPlayerManager.shared.clearPlayback()

        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        guard let authorTabBar = storyboard.instantiateViewController(withIdentifier: "AuthorTabBarController") as? AuthorTabBarController else {
            return
        }

        authorTabBar.selectedIndex = 1
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = windowScene.windows.first {
            window.rootViewController = authorTabBar
            UIView.transition(with: window, duration: 0.3, options: .transitionCrossDissolve, animations: nil)
        }
    }
    
    @MainActor
    private func setSubmissionState(isSubmitting: Bool) {
        isSubmittingForApproval = isSubmitting
        createButton.isEnabled = !isSubmitting
        createButton.alpha = isSubmitting ? 0.7 : 1.0
        let title = isSubmitting ? "Submitting..." : submitButtonDefaultTitle
        createButton.setTitle(title, for: .normal)
    }

    private func presentSubmissionResultAlert(forTitle title: String, syncedToSupabase: Bool) {
        guard viewIfLoaded?.window != nil else {
            navigateToDraftTab()
            return
        }

        let message: String
        if syncedToSupabase {
            message = "Your book '\(title)' is saved in drafts and sent for admin approval.\n\nYou can generate the audiobook after approval."
        } else {
            message = "Your book '\(title)' is saved locally, but cloud submission failed.\n\nPlease open Drafts and try again with network enabled."
        }

        let alert = UIAlertController(
            title: syncedToSupabase ? "Submitted for Admin Approval" : "Saved Locally",
            message: message,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "View in Drafts", style: .default) { [weak self] _ in
            self?.navigateToDraftTab()
        })
        present(alert, animated: true)
    }
    
    func showAlert(message: String) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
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
            textView.text = "Describe your book..."
            textView.textColor = placeholderColor
            isPlaceholderShowing = true
        }
    }
    
    func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
        let currentText = textView.text
        if currentText == nil {
            return true
        }
        
        let newLength = currentText!.count + text.count - range.length
        
        charCounterLabel.text = "\(newLength)/\(maxDescriptionLength) characters"
        
        if newLength <= maxDescriptionLength {
            return true
        } else {
            return false
        }
    }
    
    // MARK: - UIDocumentPickerDelegate
    
    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        if urls.count > 0 {
            let url = urls[0]
            selectedManuscriptURL = url
            updateManuscriptUploadUI()
        }
    }
    
    // MARK: - Verification Request Creation
    
    @discardableResult
    private func createVerificationRequest(for author: Author, book: Book) async -> Bool {
        guard let currentUser = UserDataModel.shared.getCurrentUser() else {
            verificationDebugLog("abort: current user missing")
            return false
        }

        verificationDebugLog(
            "start createVerificationRequest localAuthorId=\(author.id.uuidString) localBookId=\(book.id.uuidString) " +
            "email=\(currentUser.email) identityPhotos=\(identityPhotoPaths.count)"
        )

        // Build a local request payload for AI scoring.
        var localDocuments: [VerificationDocument] = []
        for (index, photoPath) in identityPhotoPaths.enumerated() {
            localDocuments.append(
                VerificationDocument(
                    documentType: .identityCard,
                    documentPath: photoPath,
                    description: index == 0 ? "Identity Photo" : "Additional Identity Photo \(index + 1)"
                )
            )
        }
        if let proofPath = ownershipDocumentPaths[.proofOfOwnership] {
            localDocuments.append(VerificationDocument(documentType: .ownershipDocument, documentPath: proofPath, description: "Proof of Ownership"))
        }
        if let copyrightPath = ownershipDocumentPaths[.copyrightPage] {
            localDocuments.append(VerificationDocument(documentType: .copyrightPage, documentPath: copyrightPath, description: "Copyright Page"))
        }
        if let coverPath = ownershipDocumentPaths[.bookCover] ?? book.coverImagePath {
            localDocuments.append(VerificationDocument(documentType: .bookCover, documentPath: coverPath, description: "Book Cover"))
        }

        let localRequest = VerificationRequest(
            authorId: author.id,
            authorName: author.listenerDisplayName,
            email: currentUser.email,
            documents: localDocuments
        )
        let aiResult = AIVerificationService.shared.analyzeVerificationRequest(localRequest)

        let userKey = currentUser.id.uuidString
        let identityCountry = UserDefaults.standard.string(forKey: "author_identity_country_\(userKey)") ?? "Unknown"
        let identityDobTimestamp = UserDefaults.standard.double(forKey: "author_identity_dob_\(userKey)")
        let identityDOB = identityDobTimestamp > 0
            ? Date(timeIntervalSince1970: identityDobTimestamp)
            : Calendar.current.date(byAdding: .year, value: -18, to: Date()) ?? Date()
        let fullName = currentUser.fullName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? author.listenerDisplayName
            : currentUser.fullName
        let ownershipDeclaration = ownershipDeclarationText?.trimmingCharacters(in: .whitespacesAndNewlines)

        do {
            guard let resolvedAuthor = try await AuthorDataModelSupabase.shared.resolveBestAuthorMatch(
                for: currentUser,
                localAuthor: AuthorDataModel.shared.getAuthorById(author.id) ?? author,
                allowCreate: true
            ) else {
                verificationDebugLog("abort: resolveBestAuthorMatch returned nil")
                return false
            }

            let remoteAuthorId = resolvedAuthor.id
            let remotePenName = resolvedAuthor.penName
            verificationDebugLog("resolved remoteAuthorId=\(remoteAuthorId.uuidString) penName=\(remotePenName)")
            var remoteBook = alignedBook(book, toAuthorId: remoteAuthorId)
            remoteBook.awaitingVerification = true
            remoteBook.status = .pendingApproval

            var remoteBookSynced = false
            var verificationBookId: UUID? = remoteBook.id

            do {
                // Best-effort: verification request can still be created without a linked book row.
                try await upsertBookInSupabase(remoteBook)
                remoteBookSynced = true
                verificationDebugLog("book upsert success remoteBookId=\(remoteBook.id.uuidString)")
            } catch {
                verificationBookId = nil
                verificationDebugLog("book upsert failed; creating verification without book_id error=\(error.localizedDescription)")
            }

            let verificationId = try await SupabaseDataService.shared.createVerificationRequest(
                authorId: remoteAuthorId,
                authorName: author.listenerDisplayName,
                authorEmail: currentUser.email,
                bookId: verificationBookId,
                bookTitle: remoteBook.title,
                bookDescription: remoteBook.description,
                bookGenre: remoteBook.genre.rawValue,
                fullName: fullName,
                penName: remotePenName,
                country: identityCountry,
                dateOfBirth: identityDOB,
                ownershipDeclaration: ownershipDeclaration
            )
            verificationDebugLog(
                "verification row created verificationId=\(verificationId.uuidString) linkedBookId=\(verificationBookId?.uuidString ?? "nil")"
            )

#if DEBUG
            Task.detached { [verificationId] in
                if let serverRow = try? await SupabaseDataService.shared.getVerificationRequest(byId: verificationId) {
                    print(
                        "[VerificationEmailDebug][BookDetailsVC] server confirm id=\(serverRow.id.uuidString) " +
                        "status=\(serverRow.verificationStatus) bookId=\(serverRow.bookId?.uuidString ?? "nil") " +
                        "authorEmail=\(serverRow.authorEmail ?? "nil")"
                    )
                } else {
                    print("[VerificationEmailDebug][BookDetailsVC] server confirm failed: getVerificationRequest returned nil")
                }
            }
#endif

            // If the request was created without book_id (for example due to a transient
            // book upsert failure), try to backfill the link so admin decisions can unlock
            // this draft reliably.
            if verificationBookId == nil {
                do {
                    let remoteCandidates = try await AuthorDataModelSupabase.shared.getAllBooks(for: remoteAuthorId)
                    let normalizedTitle = remoteBook.title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                    let fallbackBookId = remoteCandidates
                        .filter { $0.title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == normalizedTitle }
                        .sorted { $0.updatedAt > $1.updatedAt }
                        .first?.id

                    if let fallbackBookId {
                        try await SupabaseDataService.shared.linkVerificationRequestToBook(
                            requestId: verificationId,
                            bookId: fallbackBookId
                        )
                        verificationDebugLog("backfill link success verificationId=\(verificationId.uuidString) bookId=\(fallbackBookId.uuidString)")
                    } else {
                        verificationDebugLog("backfill link skipped: no matching remote book by title")
                    }
                } catch {
                    verificationDebugLog("backfill link failed error=\(error.localizedDescription)")
                }
            }

            // Upload all verification documents and store metadata rows.
            for document in localDocuments {
                guard let documentData = self.localDocumentData(forRelativePath: document.documentPath) else {
                    throw NSError(
                        domain: "VerificationUpload",
                        code: -1,
                        userInfo: [NSLocalizedDescriptionKey: "Local verification document is missing: \(document.documentPath)"]
                    )
                }

                let uploadedURL = try await SupabaseDataService.shared.uploadVerificationDocument(
                    documentData,
                    requestId: verificationId,
                    documentType: document.documentType.rawValue,
                    sourcePath: document.documentPath
                )
                verificationDebugLog(
                    "upload success verificationId=\(verificationId.uuidString) type=\(document.documentType.rawValue) url=\(uploadedURL)"
                )

                let storagePath = verificationStoragePath(
                    fromPublicURL: uploadedURL,
                    bucket: "verification-documents"
                )

                try await SupabaseDataService.shared.addVerificationDocument(
                    requestId: verificationId,
                    documentType: document.documentType.rawValue,
                    filePath: storagePath,
                    fileURL: uploadedURL
                )
                verificationDebugLog(
                    "document row inserted verificationId=\(verificationId.uuidString) type=\(document.documentType.rawValue) path=\(storagePath)"
                )
            }

            do {
                try await SupabaseDataService.shared.addAIAnalysisResult(
                    requestId: verificationId,
                    overallScore: aiResult.overallScore,
                    confidenceLevel: aiResult.confidenceLevel.rawValue,
                    faceMatchScore: aiResult.faceMatchScore,
                    documentQualityScore: aiResult.documentQualityScore,
                    documentAuthenticityScore: aiResult.documentAuthenticityScore,
                    findings: aiResult.findings
                )
                verificationDebugLog("ai analysis inserted verificationId=\(verificationId.uuidString)")
            } catch {
                verificationDebugLog("ai analysis insert failed error=\(error.localizedDescription)")
            }

            do {
                try await SupabaseDataService.shared.updateAuthorVerificationStatus(
                    authorId: remoteAuthorId,
                    status: .adminReviewPending
                )
                verificationDebugLog("author verification status updated authorId=\(remoteAuthorId.uuidString) status=admin_review_pending")
            } catch {
                verificationDebugLog("author verification status update failed error=\(error.localizedDescription)")
            }

            if remoteBookSynced {
                remoteBook.verificationId = verificationId
                remoteBook.awaitingVerification = true
                remoteBook.status = .pendingApproval
                do {
                    try await AuthorDataModelSupabase.shared.updateBook(remoteBook)
                    verificationDebugLog("remote book updated with verification link bookId=\(remoteBook.id.uuidString)")
                } catch {
                    verificationDebugLog("remote book update failed error=\(error.localizedDescription)")
                }
            }

            await MainActor.run {
                self.markBookAsAwaitingApproval(bookId: book.id, authorId: author.id, verificationId: verificationId)
            }

            Task.detached {
                await AdminDataModel.shared.refreshFromSupabase()
            }
            verificationDebugLog("success flow complete verificationId=\(verificationId.uuidString)")
            return true
        } catch {
            let errorMessage = error.localizedDescription
            let normalized = errorMessage.lowercased()
            if normalized.contains("row-level security"),
               normalized.contains("author_verifications") {
            }
            verificationDebugLog("fatal failure error=\(errorMessage)")
            return false
        }
    }

    private func upsertBookInSupabase(_ book: Book) async throws {
        if try await AuthorDataModelSupabase.shared.getBook(bookId: book.id) != nil {
            try await AuthorDataModelSupabase.shared.updateBook(book)
        } else {
            try await AuthorDataModelSupabase.shared.addBook(book)
        }
    }

    private func alignedBook(_ book: Book, toAuthorId authorId: UUID) -> Book {
        guard book.authorId != authorId else { return book }

        var aligned = Book(
            id: book.id,
            authorId: authorId,
            title: book.title,
            description: book.description,
            genre: book.genre,
            status: book.status
        )
        aligned.chapters = book.chapters.map { chapter in
            var updatedChapter = chapter
            updatedChapter.bookId = book.id
            return updatedChapter
        }
        aligned.coverImageURL = book.coverImageURL
        aligned.wordCount = book.wordCount
        aligned.createdAt = book.createdAt
        aligned.updatedAt = book.updatedAt
        aligned.progress = book.progress
        aligned.publishedDate = book.publishedDate
        aligned.totalPlays = book.totalPlays
        aligned.totalListeners = book.totalListeners
        aligned.averageRating = book.averageRating
        aligned.audiobook = book.audiobook
        aligned.coverImagePath = book.coverImagePath
        aligned.manuscriptPath = book.manuscriptPath
        aligned.voiceSamplePath = book.voiceSamplePath
        aligned.identityDocumentPaths = book.identityDocumentPaths
        aligned.ownershipDocumentPaths = book.ownershipDocumentPaths
        aligned.audiobookPath = book.audiobookPath
        aligned.processingJobId = book.processingJobId
        aligned.awaitingVerification = book.awaitingVerification
        aligned.verificationId = book.verificationId
        return aligned
    }

    private func localDocumentData(forRelativePath relativePath: String) -> Data? {
        let trimmedPath = relativePath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedPath.isEmpty else { return nil }

        if let fileURL = URL(string: trimmedPath), fileURL.isFileURL {
            return try? Data(contentsOf: fileURL)
        }

        if trimmedPath.hasPrefix("/") {
            return try? Data(contentsOf: URL(fileURLWithPath: trimmedPath))
        }

        let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let fileURL = documentsURL.appendingPathComponent(trimmedPath)
        return try? Data(contentsOf: fileURL)
    }

    private func verificationStoragePath(fromPublicURL publicURL: String, bucket: String) -> String {
        guard let url = URL(string: publicURL) else { return publicURL }
        var path = url.path.removingPercentEncoding ?? url.path
        let marker = "/storage/v1/object/public/\(bucket)/"
        if let range = path.range(of: marker) {
            path = String(path[range.upperBound...])
        }
        path = path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if path.hasPrefix("\(bucket)/") {
            path.removeFirst(bucket.count + 1)
        }
        return path
    }

    @MainActor
    private func markBookAsAwaitingApproval(bookId: UUID, authorId: UUID, verificationId: UUID) {
        guard var updatedBook = AuthorDataModel.shared.getBookById(bookId, authorId: authorId) else {
            return
        }

        updatedBook.awaitingVerification = true
        updatedBook.status = .pendingApproval
        updatedBook.verificationId = verificationId
        _ = AuthorDataModel.shared.updateBook(updatedBook, for: authorId)

        if var updatedAuthor = AuthorDataModel.shared.getAuthorById(authorId) {
            updatedAuthor.verificationStatus = .adminReviewPending
            AuthorDataModel.shared.updateAuthor(updatedAuthor)
        }
    }
}

// MARK: - PHPickerViewControllerDelegate

extension BookDetailsViewController: PHPickerViewControllerDelegate {
    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        
        guard let result = results.first else { return }
        
        result.itemProvider.loadObject(ofClass: UIImage.self) { [weak self] (object, error) in
            if let image = object as? UIImage {
                DispatchQueue.main.async {
                    self?.selectedCoverImage = image
                    self?.showAlert(message: "Book cover image selected successfully!")
                }
            }
        }
    }
}
