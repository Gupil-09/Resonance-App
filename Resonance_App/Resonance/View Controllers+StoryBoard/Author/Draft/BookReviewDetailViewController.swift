//
//  BookReviewDetailViewController.swift
//  Resonance
//
//  Created by Ramanjot Singh on 11/25/23.
//

import UIKit

final class BookReviewDetailViewController: UIViewController {

    private struct VoiceSampleOption {
        let displayName: String
        let value: String
        let createdAt: Date?
        let sourceKey: String?
        let isLocal: Bool
    }
    
    // MARK: - Outlets
    @IBOutlet private weak var coverImageView: UIImageView!
    @IBOutlet private weak var titleLabel: UILabel!
    @IBOutlet private weak var genreLabel: UILabel!
    @IBOutlet private weak var descriptionTextView: UITextView!
    @IBOutlet private weak var chapterCountLabel: UILabel!
    @IBOutlet private weak var manuscriptLabel: UILabel!
    @IBOutlet private weak var editButton: UIButton!
    @IBOutlet private weak var confirmButton: UIButton!
    @IBOutlet private weak var closeButton: UIButton!
    @IBOutlet private weak var chooseVoiceSampleButton: UIButton!
    
    // MARK: - Properties
    static let runpodEndpointId: String = {
        let value = (Bundle.main.object(forInfoDictionaryKey: "RUNPOD_ENDPOINT_ID") as? String ?? "mkepnp8kdamjdo")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? "mkepnp8kdamjdo" : value
    }()

    static let backendBaseURL = "https://api.runpod.ai/v2/\(runpodEndpointId)"

    static var runpodAuthorizationHeader: String? {
        let key = (Bundle.main.object(forInfoDictionaryKey: "RUNPOD_API_KEY") as? String ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return nil }
        return "Bearer \(key)"
    }
    
    var book: Book?
    var author: Author?
    var onBookUpdated: ((Book) -> Void)?
    private var isPublishing = false
    private let draftPreviewTag = AudioPlayerManager.draftPreviewTag
    private var cachedVoiceSampleOptions: [VoiceSampleOption] = []
    
    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        configureWithBook()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        refreshBookData()
        configureWithBook()
        refreshVoiceSampleDropdownMenu()
    }
    
    // MARK: - Setup
    private func setupUI() {
        overrideUserInterfaceStyle = .dark

        descriptionTextView.isEditable = false
        descriptionTextView.isScrollEnabled = true
        descriptionTextView.textContainerInset = UIEdgeInsets(top: 8, left: 4, bottom: 8, right: 4)
        coverImageView.contentMode = .scaleAspectFill
        coverImageView.clipsToBounds = true
        
        // Button targets
        closeButton.addTarget(self, action: #selector(closeButtonTapped), for: .touchUpInside)
        editButton.addTarget(self, action: #selector(editButtonTapped), for: .touchUpInside)
        confirmButton.addTarget(self, action: #selector(confirmButtonTapped), for: .touchUpInside)

        configureChooseVoiceSampleButton()
        configureEditButtonAppearance()
    }

    private func configureEditButtonAppearance() {
        editButton.setTitleColor(.white, for: .normal)
        editButton.titleLabel?.font = UIFont.systemFont(ofSize: 16, weight: .bold)
        editButton.backgroundColor = UIColor(red: 0.254, green: 0.309, blue: 0.388, alpha: 1.0)
        editButton.layer.cornerRadius = 12
        editButton.layer.borderWidth = 1
        editButton.layer.borderColor = UIColor(red: 62/255, green: 88/255, blue: 120/255, alpha: 1).cgColor
    }
    
    // MARK: - Data
    private func refreshBookData() {
        guard let currentAuthor = author, let bookId = book?.id else {
            return
        }
        
        guard let refreshedAuthor = AuthorDataModel.shared.getAuthorById(currentAuthor.id)
            ?? AuthorDataModel.shared.getAuthor(for: currentAuthor.userId)
            ?? AuthorDataModel.shared.getAuthorContainingBook(bookId) else {
            return
        }
        
        author = refreshedAuthor
        
        guard let updatedBook = refreshedAuthor.books.first(where: { $0.id == bookId }) else {
            return
        }
        
        book = updatedBook
    }
    
    private func configureWithBook() {
        guard isViewLoaded else {
            return
        }
        
        
        guard let book = book else {
            titleLabel.text = "Book unavailable"
            genreLabel.text = nil
            descriptionTextView.text = "We could not load the selected book."
            chapterCountLabel.text = nil
            manuscriptLabel.text = nil
            return
        }
        
        
        titleLabel.text = book.title
        genreLabel.text = book.genre.rawValue
        descriptionTextView.text = book.description.isEmpty ? "No description provided yet." : book.description
        
        let chapterCount = book.chapters.count
        if chapterCount > 0 {
            chapterCountLabel.isHidden = false
            chapterCountLabel.text = chapterCount == 1 ? "1 Chapter" : "\(chapterCount) Chapters"
        } else {
            chapterCountLabel.isHidden = true
            chapterCountLabel.text = nil
        }
        
        if let manuscriptPath = book.manuscriptPath, !manuscriptPath.isEmpty {
            manuscriptLabel.text = "Manuscript: Uploaded"
        } else {
            manuscriptLabel.text = "Manuscript: Not uploaded"
        }
        
        updateCoverImage(for: book)
        updateConfirmButton(for: book.status)
    }
    
    // MARK: - UI Helpers

    private func updateCoverImage(for book: Book) {
        let remoteURL = book.coverImageURL?.trimmingCharacters(in: .whitespacesAndNewlines)
        let localPath = book.coverImagePath?.trimmingCharacters(in: .whitespacesAndNewlines)
        let coverCandidates: [String?] = [
            remoteURL,
            localPath,
            "covers/\(book.id.uuidString).jpg",
            "\(book.id.uuidString).jpg"
        ]

        if coverCandidates.contains(where: { ($0?.isEmpty == false) }) {
            let placeholderConfig = UIImage.SymbolConfiguration(pointSize: 28, weight: .regular)
            let placeholder = UIImage(systemName: "book.closed.fill", withConfiguration: placeholderConfig)
            coverImageView.setListenerCoverImage(
                fromCandidates: coverCandidates,
                placeholder: placeholder,
                contentMode: .scaleAspectFill
            )
            return
        }

        setPlaceholderCover()
    }

    private func setPlaceholderCover() {
        let config = UIImage.SymbolConfiguration(pointSize: 40, weight: .regular)
        coverImageView.image = UIImage(systemName: "book.closed.fill", withConfiguration: config)
        coverImageView.tintColor = UIColor(white: 0.7, alpha: 1)
        coverImageView.contentMode = .center
    }
    
    private func updateConfirmButton(for status: AuthorBookStatus) {

        // Check for rejected status first
        if book?.status == .rejected {
            confirmButton.setTitle("Rejected - Cannot Generate", for: .normal)
            confirmButton.isEnabled = false
            confirmButton.alpha = 0.6
            return
        }

        if book?.awaitingVerification == true {
            confirmButton.setTitle("Admin Approval Pending", for: .normal)
            confirmButton.isEnabled = false
            confirmButton.alpha = 0.6
            return
        }
        
        switch status {
        case .draft:
            confirmButton.setTitle("Confirm & Generate", for: .normal)
            confirmButton.isEnabled = true
            confirmButton.alpha = 1.0
        case .pendingApproval:
            confirmButton.setTitle("Admin Approval Pending", for: .normal)
            confirmButton.isEnabled = false
            confirmButton.alpha = 0.6
        case .inReview, .processing:
            confirmButton.setTitle("Processing...", for: .normal)
            confirmButton.isEnabled = false
            confirmButton.alpha = 0.6
        case .ready, .published:
            // Only show "View Audiobook" if chapters exist with audio URLs
            let hasChapters = (book?.chapters.count ?? 0) > 0
            let hasAudioUrls = book?.chapters.contains { !($0.audioFileURL ?? "").isEmpty } ?? false
            
            if hasChapters && hasAudioUrls {
                confirmButton.setTitle("View Audiobook", for: .normal)
                confirmButton.isEnabled = true
                confirmButton.alpha = 1.0
            } else {
                confirmButton.setTitle(" Generation Incomplete", for: .normal)
                confirmButton.isEnabled = false
                confirmButton.alpha = 0.6
            }
        case .rejected:
            // This case should never be reached due to early return above
            confirmButton.setTitle("Rejected - Cannot Generate", for: .normal)
            confirmButton.isEnabled = false
            confirmButton.alpha = 0.6
        }

        updateVoiceButtonVisibility(for: status)
    }

    private func configureChooseVoiceSampleButton() {
        chooseVoiceSampleButton.setTitle("SELECT RECORDING", for: .normal)
        chooseVoiceSampleButton.setTitleColor(.white, for: .normal)
        chooseVoiceSampleButton.titleLabel?.font = UIFont.systemFont(ofSize: 16, weight: .bold)
        chooseVoiceSampleButton.backgroundColor = UIColor(red: 0.254, green: 0.309, blue: 0.388, alpha: 1.0)
        chooseVoiceSampleButton.layer.cornerRadius = 12
        chooseVoiceSampleButton.layer.borderWidth = 1
        chooseVoiceSampleButton.layer.borderColor = UIColor(red: 62/255, green: 88/255, blue: 120/255, alpha: 1).cgColor
        chooseVoiceSampleButton.setImage(UIImage(systemName: "chevron.down"), for: .normal)
        chooseVoiceSampleButton.tintColor = UIColor(white: 0.9, alpha: 1)
        chooseVoiceSampleButton.semanticContentAttribute = .forceRightToLeft
        chooseVoiceSampleButton.imageEdgeInsets = UIEdgeInsets(top: 0, left: 12, bottom: 0, right: -4)
        chooseVoiceSampleButton.contentEdgeInsets = UIEdgeInsets(top: 0, left: 16, bottom: 0, right: 16)
        chooseVoiceSampleButton.isUserInteractionEnabled = true
        chooseVoiceSampleButton.showsMenuAsPrimaryAction = true
        chooseVoiceSampleButton.menu = buildVoiceSampleDropdownMenu(options: [], isLoading: true)
    }

    private func updateVoiceButtonVisibility(for status: AuthorBookStatus) {
        let isDraft = status == .draft && !(book?.awaitingVerification ?? false)
        chooseVoiceSampleButton.isHidden = !isDraft
        chooseVoiceSampleButton.isEnabled = isDraft
    }

    private func buildVoiceSampleDropdownMenu(options: [VoiceSampleOption], isLoading: Bool) -> UIMenu {
        let recordNew = UIAction(title: "RECORD NEW VOICE SAMPLE", image: UIImage(systemName: "plus.circle.fill")) { [weak self] _ in
            self?.openRecordNewSampleFlow()
        }

        let sectionElements: [UIMenuElement]

        if isLoading {
            let loading = UIAction(title: "Loading recordings...") { _ in }
            loading.attributes = [.disabled]
            sectionElements = [loading]
        } else if options.isEmpty {
            let empty = UIAction(title: "No available recordings") { _ in }
            empty.attributes = [.disabled]
            sectionElements = [empty]
        } else {
            let optionActions = options.prefix(30).map { option in
                UIAction(title: option.displayName) { [weak self] _ in
                    self?.applySelectedVoiceSample(option.value)
                }
            }
            sectionElements = optionActions
        }

        let recordingsSection = UIMenu(
            title: "AVAILABLE RECORDINGS",
            options: .displayInline,
            children: sectionElements
        )

        return UIMenu(title: "SELECT RECORDING", children: [recordNew, recordingsSection])
    }

    private func refreshVoiceSampleDropdownMenu() {
        guard let currentAuthor = author else {
            chooseVoiceSampleButton.menu = buildVoiceSampleDropdownMenu(options: [], isLoading: false)
            return
        }

        chooseVoiceSampleButton.menu = buildVoiceSampleDropdownMenu(options: cachedVoiceSampleOptions, isLoading: true)

        Task { [weak self] in
            guard let self else { return }

            let localOptions = self.loadLocalVoiceSampleOptions(authorId: currentAuthor.id)
            let remoteOptions = (try? await SupabaseDataService.shared.listVoiceSamples(authorId: currentAuthor.id))?.map {
                VoiceSampleOption(
                    displayName: self.displayNameFromVoiceSampleName($0.name),
                    value: $0.publicURL,
                    createdAt: $0.createdAt,
                    sourceKey: $0.sourceFileName,
                    isLocal: false
                )
            } ?? []

            var combined = localOptions + remoteOptions
            combined.sort { ($0.createdAt ?? .distantPast) > ($1.createdAt ?? .distantPast) }
            combined = self.deduplicateVoiceSampleOptions(combined)

            await MainActor.run {
                self.cachedVoiceSampleOptions = combined
                self.chooseVoiceSampleButton.menu = self.buildVoiceSampleDropdownMenu(options: combined, isLoading: false)
            }
        }
    }

    private func openRecordNewSampleFlow() {
        let storyboard = UIStoryboard(name: "AuthorHome", bundle: nil)
        guard let vc = storyboard.instantiateViewController(withIdentifier: "StartVoiceRecordingViewController") as? StartVoiceRecordingViewController else {
            showAlert(title: "Unavailable", message: "Could not open recording screen.")
            return
        }

        guard let hostNavigationController = resolveHostNavigationController() else {
            showAlert(title: "Navigation Unavailable", message: "Unable to open recording via navigation.")
            return
        }

        let pushAction = { hostNavigationController.pushViewController(vc, animated: true) }
        if presentingViewController != nil && navigationController == nil {
            dismiss(animated: true, completion: pushAction)
        } else {
            pushAction()
        }
    }

    private func resolveHostNavigationController() -> UINavigationController? {
        if let nav = navigationController {
            return nav
        }

        var presenter: UIViewController? = presentingViewController
        while let current = presenter {
            if let nav = current as? UINavigationController {
                return nav
            }
            if let nav = current.navigationController {
                return nav
            }
            if let tab = current as? UITabBarController {
                if let nav = tab.selectedViewController as? UINavigationController {
                    return nav
                }
                if let nav = tab.selectedViewController?.navigationController {
                    return nav
                }
            }
            presenter = current.presentingViewController
        }

        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let windows = scenes.flatMap { $0.windows }
        guard let keyWindow = windows.first(where: { $0.isKeyWindow }) else {
            return nil
        }
        return findNavigationController(in: keyWindow.rootViewController)
    }

    private func findNavigationController(in viewController: UIViewController?) -> UINavigationController? {
        guard let viewController else { return nil }

        if let nav = viewController as? UINavigationController {
            return nav
        }

        if let tab = viewController as? UITabBarController {
            if let nav = tab.selectedViewController as? UINavigationController {
                return nav
            }
            if let nav = tab.selectedViewController?.navigationController {
                return nav
            }
        }

        for child in viewController.children {
            if let nav = findNavigationController(in: child) {
                return nav
            }
        }

        if let presented = viewController.presentedViewController {
            return findNavigationController(in: presented)
        }

        return nil
    }

    private func applySelectedVoiceSample(_ selectedPathOrURL: String) {
        guard var currentAuthor = author else { return }
        currentAuthor.voiceSamplePath = selectedPathOrURL
        AuthorDataModel.shared.updateAuthor(currentAuthor)
        author = currentAuthor

        showAlert(title: "Voice Sample Selected", message: "Your selected recording is ready for Confirm & Generate.")
    }

    private func loadLocalVoiceSampleOptions(authorId: UUID) -> [VoiceSampleOption] {
        guard let documentsDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            return []
        }

        let enumerator = FileManager.default.enumerator(
            at: documentsDirectory,
            includingPropertiesForKeys: [.isRegularFileKey, .creationDateKey],
            options: [.skipsHiddenFiles]
        )
        let urls = (enumerator?.allObjects as? [URL]) ?? []

        let token = authorId.uuidString.lowercased()
        let files = urls.filter { url in
            let isRegular = (try? url.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile ?? false
            guard isRegular else { return false }
            let ext = url.pathExtension.lowercased()
            guard ext == "wav" || ext == "m4a" else { return false }
            let name = url.lastPathComponent.lowercased()
            return name.hasPrefix("voice_sample_") && name.contains(token)
        }

        return files.map { url in
            let createdAt = (try? url.resourceValues(forKeys: [.creationDateKey]))?.creationDate
            return VoiceSampleOption(
                displayName: displayNameFromVoiceSampleName(url.lastPathComponent),
                value: "Audio/\(url.lastPathComponent)",
                createdAt: createdAt,
                sourceKey: url.lastPathComponent,
                isLocal: true
            )
        }
    }

    private func deduplicateVoiceSampleOptions(_ options: [VoiceSampleOption]) -> [VoiceSampleOption] {
        var bySourceKey: [String: VoiceSampleOption] = [:]
        var byNameOnly: [String: VoiceSampleOption] = [:]

        for option in options {
            if let sourceKey = normalizedSourceKey(option.sourceKey) {
                if let existing = bySourceKey[sourceKey] {
                    if shouldPrefer(option, over: existing) {
                        bySourceKey[sourceKey] = option
                    }
                } else {
                    bySourceKey[sourceKey] = option
                }
                continue
            }

            let nameKey = option.displayName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !nameKey.isEmpty else { continue }

            if let existing = byNameOnly[nameKey] {
                if shouldPrefer(option, over: existing) {
                    byNameOnly[nameKey] = option
                }
            } else {
                byNameOnly[nameKey] = option
            }
        }

        let merged = Array(bySourceKey.values) + Array(byNameOnly.values)
        return merged.sorted { ($0.createdAt ?? .distantPast) > ($1.createdAt ?? .distantPast) }
    }

    private func shouldPrefer(_ candidate: VoiceSampleOption, over existing: VoiceSampleOption) -> Bool {
        if candidate.isLocal != existing.isLocal {
            // Prefer local entry when both represent the same recording.
            return candidate.isLocal
        }
        return (candidate.createdAt ?? .distantPast) > (existing.createdAt ?? .distantPast)
    }

    private func normalizedSourceKey(_ key: String?) -> String? {
        guard let key = key?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), !key.isEmpty else {
            return nil
        }
        return key
    }

    private func displayNameFromVoiceSampleName(_ rawName: String) -> String {
        let withoutExtension = rawName
            .replacingOccurrences(of: ".wav", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: ".m4a", with: "", options: .caseInsensitive)

        if withoutExtension.lowercased().hasPrefix("voice_sample_") {
            let payload = String(withoutExtension.dropFirst("voice_sample_".count))
            let components = payload.split(separator: "_", maxSplits: 1, omittingEmptySubsequences: true)
            if components.count == 2 {
                let customPayload = String(components[1])
                    .split(separator: "__", maxSplits: 1, omittingEmptySubsequences: false)
                    .first
                    .map(String.init) ?? ""
                let name = customPayload
                    .replacingOccurrences(of: "_", with: " ")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if !name.isEmpty { return name }
            }
        }

        return withoutExtension
            .replacingOccurrences(of: "_", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    private func showAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
    
    // MARK: - Actions
    @objc private func closeButtonTapped() {
        dismiss(animated: true)
    }
    
    @objc private func editButtonTapped() {
        performSegue(withIdentifier: "showBookEdit", sender: nil)
    }
    
    @objc private func confirmButtonTapped() {
        guard var updatedBook = book, let currentAuthor = author else {
            return
        }

        if updatedBook.status == .rejected {
            let rejectionMessage = updatedBook.rejectionReason ?? "Your book verification was rejected by admin. Please review and re-submit."
            showAlert(
                title: "Book Rejected",
                message: rejectionMessage
            )
            return
        }

        if updatedBook.awaitingVerification {
            showAlert(
                title: "Admin Approval Pending",
                message: "This book is under manual review. Generation will unlock after approval."
            )
            return
        }
        
        
        if updatedBook.status == .draft {
            uploadToBackendAndGenerate()
        } else if updatedBook.status == .pendingApproval {
            showAlert(
                title: "Admin Approval Pending",
                message: "This book is under manual review. Generation will unlock after approval."
            )
        } else if updatedBook.status == .ready {
            // Show Publish or Preview options
            showReadyBookOptions()
        } else if updatedBook.status == .published {
            // For published books, just preview
            previewAudiobook(book: updatedBook, author: currentAuthor)
        } else if updatedBook.status == .processing {
            if let jobId = updatedBook.processingJobId {
                checkGenerationStatus(jobId: jobId) { status in
                    DispatchQueue.main.async {
                        switch status {
                        case .processing(let progress):
                            self.showAlert(title: "Still Processing", message: "Progress: \(Int(progress * 100))%")
                        case .completed(let chapters, let totalDuration):
                            self.saveChaptersAndMarkReady(chapters: chapters, totalDuration: totalDuration)
                        case .failed(let error):
                            self.showAlert(title: "Failed", message: error)
                        }
                    }
                }
            } else {
                let alert = UIAlertController(
                    title: "Reset Book?",
                    message: "This book is stuck in processing. Reset to draft?",
                    preferredStyle: .alert
                )
                alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
                alert.addAction(UIAlertAction(title: "Reset", style: .destructive) { _ in
                    updatedBook.status = .draft
                    updatedBook.processingJobId = nil
                    _ = AuthorDataModel.shared.updateBook(updatedBook, for: currentAuthor.id)
                    self.book = updatedBook
                    self.configureWithBook()
                })
                self.present(alert, animated: true)
            }
        } else {
            showAlert(title: "Status Updated", message: "This book is already in the \(updatedBook.status.rawValue) state.")
        }
    }
    
    // MARK: - Backend Upload
    
    private func uploadToBackendAndGenerate() {
        guard var updatedBook = book, let currentAuthor = author else {
            return
        }
        
        // Block rejected books from generation
        guard updatedBook.status != .rejected else {
            let rejectionMessage = updatedBook.rejectionReason ?? "This book was rejected by admin."
            showAlert(title: "Cannot Generate", message: rejectionMessage)
            return
        }
        
        
        // Validate requirements
        guard let voiceSamplePath = currentAuthor.voiceSamplePath else {
            showAlert(title: "Voice Sample Required", 
                     message: "Please record your voice sample first.")
            return
        }
        
        guard let manuscriptPath = updatedBook.manuscriptPath else {
            showAlert(title: "Manuscript Required",
                     message: "Please upload your manuscript PDF first.")
            return
        }
        
        
        // Disable button to prevent duplicate uploads
        confirmButton.isEnabled = false
        
        // Show loading indicator
        showLoadingIndicator(message: "Uploading files...")
        
        // Upload both files
        uploadFilesToBackend(
            book: updatedBook,
            author: currentAuthor,
            voicePath: voiceSamplePath,
            pdfPath: manuscriptPath
        ) { [weak self] result in
            DispatchQueue.main.async {
                self?.confirmButton.isEnabled = true
                
                self?.hideLoadingIndicator {
                    switch result {
                    case .success(let result):
                        let jobId = result.jobId
                        let voiceSampleURL = result.voiceSampleURL
                        let manuscriptURL = result.manuscriptURL
                        
                        // Update book status to processing
                        updatedBook.status = .processing
                        updatedBook.updatedAt = Date()
                        updatedBook.processingJobId = jobId  // Store backend job ID
                        updatedBook.voiceSamplePath = voiceSampleURL
                        updatedBook.manuscriptPath = manuscriptURL

                        _ = AuthorDataModel.shared.updateBook(updatedBook, for: currentAuthor.id)

                        var updatedAuthor = currentAuthor
                        updatedAuthor.voiceSamplePath = voiceSampleURL
                        AuthorDataModel.shared.updateAuthor(updatedAuthor)
                        
                        self?.book = updatedBook
                        self?.author = updatedAuthor
                        self?.configureWithBook()

                        // Keep backend polling alive even if this screen is closed
                        GenerationStatusTracker.shared.startMonitoring(
                            jobId: jobId,
                            bookId: updatedBook.id,
                            authorId: currentAuthor.id
                        )

                        // Post notification
                        NotificationCenter.default.post(
                            name: NSNotification.Name("BookStatusChanged"),
                            object: nil
                        )
                        
                        self?.showAlert(
                            title: "Processing Started",
                            message: "Your audiobook is being generated. This may take 10-30 minutes."
                        )
                        
                        if !jobId.isEmpty && jobId != "unknown" {
                            self?.startPolling(jobId: jobId)
                        }
                        
                    case .failure(let error):
                        self?.showAlert(
                            title: "Upload Failed",
                            message: "Error: \(error.localizedDescription)"
                        )
                    }
                }
            }
        }
    }
    
    private func uploadFilesToBackend(
        book: Book,
        author: Author,
        voicePath: String,
        pdfPath: String,
        completion: @escaping (Result<(jobId: String, voiceSampleURL: String, manuscriptURL: String), Error>) -> Void
    ) {
        guard let authHeader = Self.runpodAuthorizationHeader else {
            completion(.failure(NSError(domain: "MissingRunPodKey", code: 401, userInfo: [NSLocalizedDescriptionKey: "Missing RUNPOD_API_KEY in AppInfo.plist."])))
            return
        }

        // Build metadata first so we can reuse it after cloud upload.
        let metadata: [String: Any] = [
            "bookId": book.id.uuidString,
            "authorId": author.id.uuidString,
            "title": book.title,
            "description": book.description,
            "genre": book.genre.rawValue,
            "chapters": book.chapters.map { [
                "id": $0.id.uuidString,
                "title": $0.title,
                "order": $0.order
            ]}
        ]
        Task {
            do {
                let voiceSampleUrl = try await resolveVoiceSampleURL(voicePath: voicePath, authorId: author.id)
                let manuscriptUrl = try await resolveManuscriptURL(pdfPath: pdfPath, bookId: book.id)

                let endpoint = "\(Self.backendBaseURL)/run"
                guard let url = URL(string: endpoint) else {
                    completion(.failure(NSError(domain: "InvalidURL", code: 400, userInfo: [NSLocalizedDescriptionKey: "Invalid RunPod URL"])))
                    return
                }

                let payload: [String: Any] = [
                    "input": [
                        "voiceSampleUrl": voiceSampleUrl,
                        "manuscriptUrl": manuscriptUrl,
                        "metadata": metadata
                    ]
                ]

                guard let requestBody = try? JSONSerialization.data(withJSONObject: payload) else {
                    completion(.failure(NSError(domain: "PayloadError", code: 500, userInfo: [NSLocalizedDescriptionKey: "Failed to encode serverless payload."])))
                    return
                }

                var request = URLRequest(url: url)
                request.httpMethod = "POST"
                request.timeoutInterval = 120
                request.setValue(authHeader, forHTTPHeaderField: "Authorization")
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.httpBody = requestBody

                URLSession.shared.dataTask(with: request) { data, response, error in
                    if let error = error {
                        completion(.failure(error))
                        return
                    }

                    guard let httpResponse = response as? HTTPURLResponse else {
                        completion(.failure(NSError(domain: "InvalidResponse", code: 500, userInfo: [NSLocalizedDescriptionKey: "Invalid server response"])))
                        return
                    }

                    guard (200...299).contains(httpResponse.statusCode),
                          let data = data,
                          let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                        let errorMessage = data.flatMap { String(data: $0, encoding: .utf8) } ?? "Unknown error"
                        completion(.failure(NSError(
                            domain: "UploadFailed",
                            code: httpResponse.statusCode,
                            userInfo: [NSLocalizedDescriptionKey: "RunPod error (\(httpResponse.statusCode)): \(errorMessage)"]
                        )))
                        return
                    }

                    if let jobId = json["id"] as? String, !jobId.isEmpty {
                        completion(.success((jobId: jobId, voiceSampleURL: voiceSampleUrl, manuscriptURL: manuscriptUrl)))
                        return
                    }

                    if let status = (json["status"] as? String)?.uppercased(),
                       status == "COMPLETED",
                       let output = json["output"] as? [String: Any],
                       let jobId = output["jobId"] as? String,
                       !jobId.isEmpty {
                        completion(.success((jobId: jobId, voiceSampleURL: voiceSampleUrl, manuscriptURL: manuscriptUrl)))
                        return
                    }

                    completion(.failure(NSError(domain: "InvalidRunPodResponse", code: 500, userInfo: [NSLocalizedDescriptionKey: "RunPod response did not include a job id."])))
                }.resume()
            } catch {
                completion(.failure(error))
            }
        }
    }

    private func resolveVoiceSampleURL(voicePath: String, authorId: UUID) async throws -> String {
        if let remoteURL = normalizedRemoteURL(from: voicePath) {
            return remoteURL.absoluteString
        }

        guard let localURL = FileStorageManager.shared.getAudioFileURL(fromPath: voicePath) else {
            throw NSError(domain: "FileNotFound", code: 404, userInfo: [NSLocalizedDescriptionKey: "Voice sample file not found"])
        }

        guard localURL.pathExtension.lowercased() == "wav" else {
            throw NSError(domain: "InvalidVoiceFormat", code: 400, userInfo: [NSLocalizedDescriptionKey: "Voice sample must be a WAV file."])
        }

        return try await AuthorDataModelSupabase.shared.uploadVoiceSample(localURL, for: authorId)
    }

    private func resolveManuscriptURL(pdfPath: String, bookId: UUID) async throws -> String {
        if let remoteURL = normalizedRemoteURL(from: pdfPath) {
            return remoteURL.absoluteString
        }

        guard let localURL = FileStorageManager.shared.getDocumentFileURL(fromPath: pdfPath) else {
            throw NSError(domain: "FileNotFound", code: 404, userInfo: [NSLocalizedDescriptionKey: "Manuscript PDF file not found"])
        }

        return try await AuthorDataModelSupabase.shared.uploadManuscript(localURL, for: bookId)
    }

    private func normalizedRemoteURL(from path: String?) -> URL? {
        guard let value = path?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty,
              let url = URL(string: value),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            return nil
        }
        return url
    }
    
    // MARK: - Loading Indicator
    
    private var loadingIndicator: UIAlertController?
    
    private func showLoadingIndicator(message: String) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        let indicator = UIActivityIndicatorView(frame: CGRect(x: 10, y: 5, width: 50, height: 50))
        indicator.hidesWhenStopped = true
        indicator.style = .medium
        indicator.startAnimating()
        alert.view.addSubview(indicator)
        loadingIndicator = alert
        present(alert, animated: true)
    }
    
    private func hideLoadingIndicator(completion: (() -> Void)? = nil) {
        if let indicator = loadingIndicator {
            indicator.dismiss(animated: true) {
                completion?()
            }
            loadingIndicator = nil
        } else {
            completion?()
        }
    }
    
    // MARK: - Status Polling

    enum GenerationStatus {
        case processing(progress: Double)
        case completed(chapters: [[String: Any]], totalDuration: Double)
        case failed(error: String)
    }

    private var pollingTimer: Timer?

    private func checkGenerationStatus(jobId: String, completion: @escaping (GenerationStatus) -> Void) {
        let endpoint = "\(Self.backendBaseURL)/status/\(jobId)"
        guard let url = URL(string: endpoint) else { return }

        guard let authHeader = Self.runpodAuthorizationHeader else {
            completion(.failed(error: "Missing RUNPOD_API_KEY in AppInfo.plist."))
            return
        }

        var request = URLRequest(url: url)
        request.setValue(authHeader, forHTTPHeaderField: "Authorization")

        URLSession.shared.dataTask(with: request) { data, response, error in
            if error != nil { return }
            guard let data = data,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let status = (json["status"] as? String)?.uppercased() else { return }

            switch status {
            case "IN_QUEUE", "IN_PROGRESS":
                let progress = json["progress"] as? Double ?? 0.0
                completion(.processing(progress: progress))
            case "COMPLETED":
                let output = json["output"] as? [String: Any]
                let success = output?["success"] as? Bool ?? true
                if !success {
                    let msg = output?["error"] as? String ?? "Generation failed"
                    completion(.failed(error: msg))
                    return
                }

                let chapters = output?["chapters"] as? [[String: Any]] ?? []
                let totalDuration = output?["totalDuration"] as? Double ?? 0.0
                completion(.completed(chapters: chapters, totalDuration: totalDuration))
            case "FAILED", "CANCELLED", "TIMED_OUT":
                let errorMsg = (json["error"] as? String)
                    ?? ((json["output"] as? [String: Any])?["error"] as? String)
                    ?? "Unknown error"
                completion(.failed(error: errorMsg))
            default:
                break
            }
        }.resume()
    }
    
    private func startPolling(jobId: String) {
        pollingTimer?.invalidate()

        pollingTimer = Timer.scheduledTimer(withTimeInterval: 30.0, repeats: true) { [weak self] timer in
            self?.checkGenerationStatus(jobId: jobId) { status in
                DispatchQueue.main.async {
                    switch status {
                    case .processing:
                        break

                    case .completed(let chapters, let totalDuration):
                        timer.invalidate()
                        self?.saveChaptersAndMarkReady(chapters: chapters, totalDuration: totalDuration)

                    case .failed(let error):
                        timer.invalidate()
                        self?.showAlert(title: "Generation Failed", message: error)
                    }
                }
            }
        }
    }

    private func saveChaptersAndMarkReady(chapters: [[String: Any]], totalDuration: Double) {
        guard var updatedBook = book, let author = author else { return }

        
        // Map backend chapter objects onto AuthorChapter records (matched by order)
        // If chapters don't exist locally, create them from backend response
        for chapterData in chapters {
            
            guard let order = chapterData["order"] as? Int,
                  let title = chapterData["title"] as? String,
                  let audioUrl = chapterData["audioUrl"] as? String else {
                continue
            }
            
            let duration = chapterData["duration"] as? Double ?? 0.0
            if let idx = updatedBook.chapters.firstIndex(where: { $0.order == order }) {
                // Update existing chapter
                updatedBook.chapters[idx].audioFileURL = audioUrl
                updatedBook.chapters[idx].duration = duration
            } else {
                // Create new chapter from backend response
                var newChapter = AuthorChapter(bookId: updatedBook.id, title: title, order: order)
                newChapter.audioFileURL = audioUrl
                newChapter.duration = duration
                updatedBook.chapters.append(newChapter)
            }
        }
        
        // Sort chapters by order to ensure correct sequence
        updatedBook.chapters.sort { $0.order < $1.order }
        
        // Verify URLs were saved
        updatedBook.status = .ready
        updatedBook.updatedAt = Date()

        _ = AuthorDataModel.shared.updateBook(updatedBook, for: author.id)
        book = updatedBook
        configureWithBook()

        NotificationCenter.default.post(name: NSNotification.Name("BookStatusChanged"), object: nil)

        showAlert(title: "Audiobook Ready!", message: "Your audiobook has been generated and is ready to listen.")
    }

    deinit {
        pollingTimer?.invalidate()
    }
    
    // MARK: - Audiobook Player
    
    private func showReadyBookOptions() {
        guard let book = book, let author = author else { return }
        
        let alert = UIAlertController(
            title: "Audiobook Ready",
            message: "Your audiobook is ready! Would you like to publish it or preview it first?",
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "Preview", style: .default) { [weak self] _ in
            self?.previewAudiobook(book: book, author: author)
        })
        
        alert.addAction(UIAlertAction(title: "Publish to Listeners", style: .default) { [weak self] _ in
            self?.publishAudiobook(book: book, author: author)
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        present(alert, animated: true)
    }
    
    private func publishAudiobook(book: Book, author: Author) {
        // Check prerequisites before publishing
        guard book.status == .ready else {
            showAlert(
                title: "Cannot Publish",
                message: "This audiobook is not ready yet. Please wait for the audio generation to complete."
            )
            return
        }
        
        let hasSupabaseChapters = book.chapters.contains { !($0.audioFileURL ?? "").isEmpty }
        let hasLocalAudio = book.audiobookPath != nil
        
        if !hasSupabaseChapters && !hasLocalAudio {
            showAlert(
                title: "Cannot Publish",
                message: "No audio files found for this audiobook. Please ensure the audio has been generated."
            )
            return
        }

        guard !isPublishing else {
            return
        }

        isPublishing = true
        confirmButton.setTitle("Publishing...", for: .normal)
        confirmButton.isEnabled = false
        confirmButton.alpha = 0.6

        Task { [weak self] in
            do {
                let success = try await AudiobookPublishingService.shared.publishAudiobookAsync(book: book, author: author)

                await MainActor.run {
                    guard let self else { return }
                    self.isPublishing = false

                    if success {
                        self.refreshBookData()
                        self.configureWithBook()
                        NotificationCenter.default.post(name: NSNotification.Name("BookStatusChanged"), object: nil)
                        self.showAlert(
                            title: "Published!",
                            message: "Your audiobook '\(book.title)' is now available to all listeners."
                        )
                    } else {
                        self.updateConfirmButton(for: self.book?.status ?? book.status)
                        self.showAlert(
                            title: "Publishing Failed",
                            message: "Could not publish the audiobook. Please ensure your audiobook is ready and try again."
                        )
                    }
                }
            } catch {
                await MainActor.run {
                    guard let self else { return }
                    self.isPublishing = false
                    self.updateConfirmButton(for: self.book?.status ?? book.status)
                    self.showAlert(
                        title: "Publishing Failed",
                        message: error.localizedDescription
                    )
                }
            }
        }
    }
    
    private func previewAudiobook(book: Book, author: Author) {
        
        // Check each chapter's audioFileURL
        // Chapters with Supabase audio URLs are ready to stream – no local file needed
        let hasStreamableChapters = book.chapters.contains { !($0.audioFileURL ?? "").isEmpty }
        
        guard hasStreamableChapters else {
            showAlert(
                title: "Audiobook Not Ready",
                message: "No audio has been generated for this book yet."
            )
            return
        }

        let listenerAudiobook = convertToListenerAudiobook(book: book, author: author)
        var draftNavigationQueue = buildDraftNavigationQueue(author: author)
        if !draftNavigationQueue.contains(where: { $0.bookId == listenerAudiobook.bookId }) {
            draftNavigationQueue.insert(listenerAudiobook, at: 0)
        }
        openNowPlayingViewController(with: listenerAudiobook, navigationQueue: draftNavigationQueue)
    }

    private func buildDraftNavigationQueue(author: Author) -> [ListenerAudiobook] {
        let playableDraftBooks = author.books
            .filter { $0.status != .published }
            .filter { book in
                book.chapters.contains { !($0.audioFileURL ?? "").isEmpty }
            }

        return playableDraftBooks.map { convertToListenerAudiobook(book: $0, author: author) }
    }

    private func convertToListenerAudiobook(book: Book, author: Author) -> ListenerAudiobook {
        
        // Build chapters; use per-chapter duration; accumulate startTime
        var cumulativeStart: TimeInterval = 0
        let listenerChapters: [ListenerChapter] = book.chapters
            .sorted { $0.order < $1.order }
            .map { chapter in
                let dur = chapter.duration > 0 ? chapter.duration : 600
                let audioUrl = chapter.audioFileURL
                
                
                let lc = ListenerChapter(
                    title: chapter.title,
                    duration: dur,
                    order: chapter.order,
                    startTime: cumulativeStart,
                    audioUrl: audioUrl,
                    bucketName: nil
                )
                cumulativeStart += dur
                return lc
            }

        let totalDuration = listenerChapters.reduce(0) { $0 + $1.duration }
        let publicDisplayName = author.listenerDisplayName

        var listenerAudiobook = ListenerAudiobook(
            bookId: book.id,
            title: book.title,
            authorName: publicDisplayName,
            authorId: author.id,
            genre: convertGenre(book.genre),
            duration: totalDuration,
            description: book.description
        )

        listenerAudiobook.chapters = listenerChapters
        listenerAudiobook.tags = [draftPreviewTag]

        if let coverURL = book.coverImageURL, !coverURL.isEmpty {
            listenerAudiobook.coverImageURL = coverURL
        } else if let coverPath = book.coverImagePath, !coverPath.isEmpty {
            listenerAudiobook.coverImageURL = coverPath
        }

        return listenerAudiobook
    }
    
    private func convertGenre(_ authorGenre: AuthorGenre) -> ListenerGenre {
        switch authorGenre {
        case .fiction: return .fiction
        case .nonFiction: return .nonFiction
        case .mystery: return .mystery
        case .romance: return .romance
        case .sciFi: return .sciFi
        case .fantasy: return .fantasy
        case .thriller: return .thriller
        case .biography: return .biography
        case .selfHelp: return .selfHelp
        case .philosophy: return .philosophy
        case .crime: return .crime
        case .memoir: return .memoir
        case .adventure: return .adventure
        }
    }
    
    private func openNowPlayingViewController(with audiobook: ListenerAudiobook, navigationQueue: [ListenerAudiobook]) {
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        guard let nowPlayingVC = storyboard.instantiateViewController(withIdentifier: "NowPlayingViewController") as? NowPlayingViewController else {
            return
        }
        
        nowPlayingVC.audiobook = audiobook
        nowPlayingVC.experienceMode = .pureNarration
        nowPlayingVC.navigationQueue = navigationQueue
        nowPlayingVC.restrictNavigationToQueue = true
        nowPlayingVC.forceReloadPlayback = true
        nowPlayingVC.modalPresentationStyle = .fullScreen
        
        present(nowPlayingVC, animated: true)
    }
    
    // MARK: - Navigation
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        guard segue.identifier == "showBookEdit",
              let editVC = segue.destination as? BookEditViewController else {
            return
        }
        
        editVC.book = book
        editVC.author = author
        editVC.onBookUpdated = { [weak self] updatedBook in
            self?.book = updatedBook
            self?.onBookUpdated?(updatedBook)
            self?.configureWithBook()
        }
    }
}
