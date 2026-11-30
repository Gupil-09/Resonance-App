//
//  AdminReviewDetailViewController.swift
//  Resonance
//
//  Application details screen aligned with Admin Screens reference.
//

import UIKit
import SafariServices
import Supabase

final class AdminReviewDetailViewController: UIViewController {

    // MARK: - UI

    private let scrollView = UIScrollView()
    private let contentView = UIView()
    private let contentStack = UIStackView()

    private let authorNameLabel = UILabel()
    private let statusPillLabel = UILabel()
    private let bookTitleValueLabel = UILabel()
    private let emailValueLabel = UILabel()
    private let joinDateValueLabel = UILabel()
    private let submittedAtValueLabel = UILabel()
    private let documentsStackView = UIStackView()
    private let notesTextView = UITextView()

    private let approveButton = UIButton(type: .system)
    private let rejectButton = UIButton(type: .system)
    private let deleteAuthorButton = UIButton(type: .system)

    // MARK: - State

    var verificationRequest: VerificationRequest!
    private var displayedDocuments: [VerificationDocument] = []
    private var documentBuckets: [UUID: String] = [:]

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        loadRequestData()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        configureNavigationBar()
        styleTabBar()
    }

    // MARK: - Setup

    private func setupUI() {
        view.backgroundColor = UIColor(red: 0.051, green: 0.067, blue: 0.090, alpha: 1.0)
        overrideUserInterfaceStyle = .dark

        scrollView.showsVerticalScrollIndicator = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        contentView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentView)

        contentStack.axis = .vertical
        contentStack.spacing = 18
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(contentStack)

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

            contentStack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 16),
            contentStack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            contentStack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            contentStack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -140)
        ])

        contentStack.addArrangedSubview(makeAuthorCard())
        contentStack.setCustomSpacing(24, after: contentStack.arrangedSubviews.last!)

        let verificationHeader = UILabel()
        verificationHeader.text = "Author Verification"
        verificationHeader.textColor = .white
        verificationHeader.font = UIFont.systemFont(ofSize: 20, weight: .bold)
        contentStack.addArrangedSubview(verificationHeader)

        documentsStackView.axis = .vertical
        documentsStackView.spacing = 14
        contentStack.addArrangedSubview(documentsStackView)

        configureNotesView()
        configureActions()
    }

    private func configureNavigationBar() {
        title = "Application Details"
        navigationItem.largeTitleDisplayMode = .never
        navigationController?.navigationBar.tintColor = .white

        let appearance = UINavigationBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = UIColor(red: 0.051, green: 0.067, blue: 0.090, alpha: 1.0)
        appearance.titleTextAttributes = [
            .foregroundColor: UIColor.white,
            .font: UIFont.systemFont(ofSize: 20, weight: .bold)
        ]
        navigationController?.navigationBar.standardAppearance = appearance
        navigationController?.navigationBar.scrollEdgeAppearance = appearance
    }

    private func styleTabBar() {
        guard let tabBar = tabBarController?.tabBar else { return }
        tabBar.tintColor = UIColor(red: 0.0, green: 0.82, blue: 0.66, alpha: 1.0)
        tabBar.unselectedItemTintColor = UIColor(white: 0.85, alpha: 0.9)

        let appearance = UITabBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = UIColor(red: 0.12, green: 0.16, blue: 0.22, alpha: 0.92)
        appearance.stackedLayoutAppearance.selected.iconColor = tabBar.tintColor
        appearance.stackedLayoutAppearance.selected.titleTextAttributes = [.foregroundColor: tabBar.tintColor ?? UIColor.systemTeal]
        appearance.stackedLayoutAppearance.normal.iconColor = tabBar.unselectedItemTintColor
        appearance.stackedLayoutAppearance.normal.titleTextAttributes = [.foregroundColor: tabBar.unselectedItemTintColor ?? UIColor.lightGray]

        tabBar.standardAppearance = appearance
        tabBar.scrollEdgeAppearance = appearance
        tabBar.layer.cornerRadius = 30
        tabBar.layer.masksToBounds = true
    }

    private func makeAuthorCard() -> UIView {
        let card = UIView()
        card.backgroundColor = UIColor(red: 0.15, green: 0.18, blue: 0.24, alpha: 0.95)
        card.layer.cornerRadius = 20

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 18),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -18)
        ])

        authorNameLabel.text = "Author"
        authorNameLabel.textColor = .white
        authorNameLabel.textAlignment = .center
        authorNameLabel.font = UIFont.systemFont(ofSize: 20, weight: .bold)

        statusPillLabel.textAlignment = .center
        statusPillLabel.font = UIFont.systemFont(ofSize: 15, weight: .bold)
        statusPillLabel.layer.cornerRadius = 18
        statusPillLabel.clipsToBounds = true
        statusPillLabel.heightAnchor.constraint(equalToConstant: 38).isActive = true
        statusPillLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 156).isActive = true

        let statusWrap = UIView()
        statusWrap.translatesAutoresizingMaskIntoConstraints = false
        statusWrap.heightAnchor.constraint(equalToConstant: 42).isActive = true
        statusPillLabel.translatesAutoresizingMaskIntoConstraints = false
        statusWrap.addSubview(statusPillLabel)
        NSLayoutConstraint.activate([
            statusPillLabel.centerXAnchor.constraint(equalTo: statusWrap.centerXAnchor),
            statusPillLabel.topAnchor.constraint(equalTo: statusWrap.topAnchor, constant: 2),
            statusPillLabel.bottomAnchor.constraint(equalTo: statusWrap.bottomAnchor, constant: -2)
        ])

        let bookTitleRow = makeInfoRow(icon: "book.closed.fill", title: "Book Title", valueLabel: bookTitleValueLabel)
        let emailRow = makeInfoRow(icon: "envelope.fill", title: "Email", valueLabel: emailValueLabel)
        let joinDateRow = makeInfoRow(icon: "calendar", title: "Join Date", valueLabel: joinDateValueLabel)
        let submittedAtRow = makeInfoRow(icon: "clock", title: "Submitted At", valueLabel: submittedAtValueLabel)

        stack.addArrangedSubview(authorNameLabel)
        stack.addArrangedSubview(statusWrap)
        stack.addArrangedSubview(bookTitleRow)
        stack.addArrangedSubview(emailRow)
        stack.addArrangedSubview(joinDateRow)
        stack.addArrangedSubview(submittedAtRow)

        return card
    }

    private func makeInfoRow(icon: String, title: String, valueLabel: UILabel) -> UIView {
        let row = UIView()
        row.backgroundColor = UIColor(red: 0.11, green: 0.15, blue: 0.22, alpha: 1.0)
        row.layer.cornerRadius = 14
        row.heightAnchor.constraint(equalToConstant: 72).isActive = true

        let iconView = UIImageView(image: UIImage(systemName: icon))
        iconView.tintColor = UIColor(red: 0.0, green: 0.82, blue: 0.66, alpha: 1.0)
        iconView.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.textColor = UIColor(white: 0.66, alpha: 1.0)
        titleLabel.font = UIFont.systemFont(ofSize: 13, weight: .medium)
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        valueLabel.textColor = .white
        valueLabel.font = UIFont.systemFont(ofSize: 15, weight: .semibold)
        valueLabel.numberOfLines = 1
        valueLabel.lineBreakMode = .byTruncatingTail
        valueLabel.translatesAutoresizingMaskIntoConstraints = false

        row.addSubview(iconView)
        row.addSubview(titleLabel)
        row.addSubview(valueLabel)

        NSLayoutConstraint.activate([
            iconView.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 14),
            iconView.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 22),
            iconView.heightAnchor.constraint(equalToConstant: 22),

            titleLabel.topAnchor.constraint(equalTo: row.topAnchor, constant: 14),
            titleLabel.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 12),
            titleLabel.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -12),

            valueLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 2),
            valueLabel.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 12),
            valueLabel.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -12)
        ])

        return row
    }

    private func configureNotesView() {
        let notesHeader = UILabel()
        notesHeader.text = "Admin Notes"
        notesHeader.textColor = .white
        notesHeader.font = UIFont.systemFont(ofSize: 20, weight: .bold)
        contentStack.addArrangedSubview(notesHeader)

        notesTextView.isEditable = true
        notesTextView.font = UIFont.systemFont(ofSize: 16, weight: .regular)
        notesTextView.textColor = .white
        notesTextView.backgroundColor = UIColor(red: 0.15, green: 0.18, blue: 0.24, alpha: 0.95)
        notesTextView.layer.cornerRadius = 14
        notesTextView.textContainerInset = UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
        notesTextView.heightAnchor.constraint(equalToConstant: 108).isActive = true
        contentStack.addArrangedSubview(notesTextView)
    }

    private func configureActions() {
        approveButton.setTitle("  Accept Application", for: .normal)
        approveButton.setImage(UIImage(systemName: "checkmark.circle.fill"), for: .normal)
        approveButton.tintColor = .white
        approveButton.setTitleColor(.white, for: .normal)
        approveButton.titleLabel?.font = UIFont.systemFont(ofSize: 20, weight: .bold)
        approveButton.backgroundColor = UIColor(red: 0.0, green: 0.82, blue: 0.47, alpha: 1.0)
        approveButton.layer.cornerRadius = 16
        approveButton.heightAnchor.constraint(equalToConstant: 72).isActive = true
        approveButton.addTarget(self, action: #selector(approveButtonTapped), for: .touchUpInside)

        rejectButton.setTitle("⊗ Reject Application", for: .normal)
        rejectButton.titleLabel?.font = UIFont.systemFont(ofSize: 20, weight: .bold)
        rejectButton.setTitleColor(UIColor(red: 1.0, green: 0.35, blue: 0.35, alpha: 1.0), for: .normal)
        rejectButton.backgroundColor = .clear
        rejectButton.heightAnchor.constraint(equalToConstant: 58).isActive = true
        rejectButton.addTarget(self, action: #selector(rejectButtonTapped), for: .touchUpInside)

        deleteAuthorButton.setTitle("Delete Author", for: .normal)
        deleteAuthorButton.titleLabel?.font = UIFont.systemFont(ofSize: 19, weight: .medium)
        deleteAuthorButton.setTitleColor(UIColor(red: 1.0, green: 0.35, blue: 0.35, alpha: 1.0), for: .normal)
        deleteAuthorButton.backgroundColor = .clear
        deleteAuthorButton.heightAnchor.constraint(equalToConstant: 52).isActive = true
        deleteAuthorButton.addTarget(self, action: #selector(deleteAuthorTapped), for: .touchUpInside)

        contentStack.setCustomSpacing(24, after: notesTextView)
        contentStack.addArrangedSubview(approveButton)
        contentStack.addArrangedSubview(rejectButton)
        contentStack.addArrangedSubview(deleteAuthorButton)
    }

    // MARK: - Data

    private func loadRequestData() {
        guard verificationRequest != nil else { return }

        let cleanedName = verificationRequest.authorName.trimmingCharacters(in: .whitespacesAndNewlines)
        authorNameLabel.text = cleanedName.isEmpty ? "Unknown Author" : cleanedName

        let cleanedEmail = verificationRequest.email.trimmingCharacters(in: .whitespacesAndNewlines)
        emailValueLabel.text = cleanedEmail.isEmpty ? "No email available" : cleanedEmail

        bookTitleValueLabel.text = resolvedBookTitle()
        joinDateValueLabel.text = formatJoinDate()
        submittedAtValueLabel.text = formatSubmissionTimestamp()
        updateStatusPill()

        documentBuckets.removeAll()
        displayedDocuments = verificationRequest.documents
        renderDocuments()
        loadRemoteReviewArtifactsIfNeeded()
    }

    private func updateStatusPill() {
        let status = verificationRequest.verificationStatus
        if isPending(status) {
            statusPillLabel.text = "  • Pending Review  "
            statusPillLabel.textColor = UIColor(red: 1.0, green: 0.69, blue: 0.05, alpha: 1.0)
            statusPillLabel.backgroundColor = UIColor(red: 0.33, green: 0.23, blue: 0.02, alpha: 1.0)
        } else if status == .verified || status == .adminReviewCompleted {
            statusPillLabel.text = "  ✓ Approved  "
            statusPillLabel.textColor = UIColor(red: 0.0, green: 0.82, blue: 0.66, alpha: 1.0)
            statusPillLabel.backgroundColor = UIColor(red: 0.0, green: 0.30, blue: 0.24, alpha: 1.0)
        } else {
            statusPillLabel.text = "  ✕ Rejected  "
            statusPillLabel.textColor = UIColor(red: 1.0, green: 0.35, blue: 0.35, alpha: 1.0)
            statusPillLabel.backgroundColor = UIColor(red: 0.35, green: 0.08, blue: 0.10, alpha: 1.0)
        }
    }

    private func formatJoinDate() -> String {
        if let author = AuthorDataModel.shared.getAuthorById(verificationRequest.authorId) {
            let formatter = DateFormatter()
            formatter.dateStyle = .long
            return formatter.string(from: author.memberSince)
        }

        let formatter = DateFormatter()
        formatter.dateStyle = .long
        return formatter.string(from: verificationRequest.submissionDate)
    }

    private func formatSubmissionTimestamp() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "d MMM yyyy, h:mm a"
        return formatter.string(from: verificationRequest.submissionDate)
    }

    private func resolvedBookTitle() -> String {
        let cleanedDirectTitle = (verificationRequest.bookTitle ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanedDirectTitle.isEmpty {
            return cleanedDirectTitle
        }

        if let bookId = verificationRequest.relatedBookId,
           let book = AuthorDataModel.shared.getBookById(bookId, authorId: verificationRequest.authorId) {
            let cleanedBookTitle = book.title.trimmingCharacters(in: .whitespacesAndNewlines)
            if !cleanedBookTitle.isEmpty {
                return cleanedBookTitle
            }
        }

        return "Not provided"
    }

    private func renderDocuments() {
        documentsStackView.arrangedSubviews.forEach { view in
            documentsStackView.removeArrangedSubview(view)
            view.removeFromSuperview()
        }

        if displayedDocuments.isEmpty {
            let empty = UILabel()
            empty.text = "No documents uploaded"
            empty.textColor = UIColor(white: 0.68, alpha: 1.0)
            empty.font = UIFont.systemFont(ofSize: 16, weight: .medium)
            empty.textAlignment = .center
            documentsStackView.addArrangedSubview(empty)
            return
        }

        for (index, document) in displayedDocuments.enumerated() {
            let card = makeDocumentCard(for: document, index: index)
            documentsStackView.addArrangedSubview(card)
        }
    }

    private func makeDocumentCard(for document: VerificationDocument, index: Int) -> UIView {
        let card = UIView()
        card.backgroundColor = UIColor(red: 0.17, green: 0.21, blue: 0.29, alpha: 1.0)
        card.layer.cornerRadius = 18
        card.heightAnchor.constraint(equalToConstant: 112).isActive = true

        let iconWrap = UIView()
        iconWrap.backgroundColor = iconBackground(for: document.documentType)
        iconWrap.layer.cornerRadius = 14
        iconWrap.translatesAutoresizingMaskIntoConstraints = false

        let iconView = UIImageView(image: UIImage(systemName: iconName(for: document.documentType)))
        iconView.tintColor = .white
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconWrap.addSubview(iconView)

        let titleLabel = UILabel()
        titleLabel.text = documentTitle(for: document)
        titleLabel.textColor = .white
        titleLabel.font = UIFont.systemFont(ofSize: 14, weight: .semibold)
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.numberOfLines = 1
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        let subtitleLabel = UILabel()
        subtitleLabel.text = documentMetaText(for: document)
        subtitleLabel.textColor = UIColor(white: 0.66, alpha: 1.0)
        subtitleLabel.font = UIFont.systemFont(ofSize: 12, weight: .medium)
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false

        let viewButton = UIButton(type: .system)
        viewButton.tag = index
        viewButton.setTitle("View", for: .normal)
        viewButton.titleLabel?.font = UIFont.systemFont(ofSize: 15, weight: .bold)
        viewButton.setTitleColor(UIColor(red: 0.0, green: 0.82, blue: 0.66, alpha: 1.0), for: .normal)
        viewButton.backgroundColor = UIColor(red: 0.12, green: 0.42, blue: 0.40, alpha: 0.65)
        viewButton.layer.cornerRadius = 14
        viewButton.translatesAutoresizingMaskIntoConstraints = false
        viewButton.addTarget(self, action: #selector(viewDocumentTapped(_:)), for: .touchUpInside)

        card.addSubview(iconWrap)
        card.addSubview(titleLabel)
        card.addSubview(subtitleLabel)
        card.addSubview(viewButton)

        NSLayoutConstraint.activate([
            iconWrap.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            iconWrap.centerYAnchor.constraint(equalTo: card.centerYAnchor),
            iconWrap.widthAnchor.constraint(equalToConstant: 58),
            iconWrap.heightAnchor.constraint(equalToConstant: 58),

            iconView.centerXAnchor.constraint(equalTo: iconWrap.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: iconWrap.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 22),
            iconView.heightAnchor.constraint(equalToConstant: 22),

            titleLabel.leadingAnchor.constraint(equalTo: iconWrap.trailingAnchor, constant: 14),
            titleLabel.topAnchor.constraint(equalTo: card.topAnchor, constant: 26),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: viewButton.leadingAnchor, constant: -10),

            subtitleLabel.leadingAnchor.constraint(equalTo: iconWrap.trailingAnchor, constant: 14),
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 3),
            subtitleLabel.trailingAnchor.constraint(lessThanOrEqualTo: viewButton.leadingAnchor, constant: -10),

            viewButton.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            viewButton.centerYAnchor.constraint(equalTo: card.centerYAnchor),
            viewButton.widthAnchor.constraint(equalToConstant: 94),
            viewButton.heightAnchor.constraint(equalToConstant: 46)
        ])

        return card
    }

    private func iconName(for type: VerificationDocumentType) -> String {
        switch type {
        case .identityCard, .passport, .driverLicense:
            return "doc.fill"
        case .ownershipDocument:
            return "doc.text.fill"
        case .addressProof:
            return "house.fill"
        case .other:
            return "doc.on.doc.fill"
        default:
            return "nil"
        }
    }

    private func iconBackground(for type: VerificationDocumentType) -> UIColor {
        switch type {
        case .identityCard, .passport, .driverLicense:
            return UIColor(red: 1.0, green: 0.32, blue: 0.32, alpha: 1.0)
        case .ownershipDocument:
            return UIColor(red: 0.26, green: 0.52, blue: 1.0, alpha: 1.0)
        case .addressProof:
            return UIColor(red: 0.58, green: 0.45, blue: 0.95, alpha: 1.0)
        case .other:
            return UIColor(red: 0.19, green: 0.27, blue: 0.40, alpha: 1.0)
        default:
            return UIColor(red: 0.19, green: 0.27, blue: 0.40, alpha: 1.0)
        }
    }

    private func documentTitle(for document: VerificationDocument) -> String {
        if let cleanedDescription = cleanedDocumentDescription(document.description) {
            return cleanedDescription
        }
        if let fileName = extractedFileName(from: document) {
            return cleanedDocumentDescription(fileName) ?? fileName
        }
        switch document.documentType {
        case .identityCard: return "Identity Verification"
        case .passport: return "Passport"
        case .driverLicense: return "Driver License"
        case .ownershipDocument: return "Writing Sample"
        case .addressProof: return "Address Proof"
        case .other: return "Supporting Document"
        case .bookCover:
            return  "Book Cover"
        case .copyrightPage:
            return "Copyright Page"
        }
    }

    private func documentMetaText(for document: VerificationDocument) -> String {
        let fileType = fileTypeLabel(for: document)
        let fileSizeText = localFileSizeText(for: document)
        if let fileSizeText {
            return "\(fileSizeText) • \(fileType)"
        }
        return fileType
    }

    private func localFileSizeText(for document: VerificationDocument) -> String? {
        guard let localURL = localFileURL(for: document.documentPath) else { return nil }
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: localURL.path),
              let bytes = attrs[.size] as? NSNumber else {
            return nil
        }
        let mb = Double(truncating: bytes) / (1024.0 * 1024.0)
        return String(format: "%.1f MB", mb)
    }

    private func fileTypeLabel(for document: VerificationDocument) -> String {
        let fileExtension = documentFileExtension(for: document).uppercased()
        return fileExtension.isEmpty ? "FILE" : fileExtension
    }

    private func loadRemoteReviewArtifactsIfNeeded() {
        Task {
            do {
                
                async let documentsTask = SupabaseDataService.shared.getVerificationDocuments(requestId: verificationRequest.id)
                async let aiTask = SupabaseDataService.shared.getAIAnalysisResult(requestId: verificationRequest.id)

                let remoteDocuments = try await documentsTask
                let remoteAI = try await aiTask

                
                await MainActor.run {
                    if !remoteDocuments.isEmpty {
                        self.documentBuckets.removeAll()
                        self.displayedDocuments = remoteDocuments.map { remoteDoc in
                            let parsed = self.parseStoragePathAndBucket(from: remoteDoc.storagePath)
                            let bucket = (remoteDoc.storageBucket?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
                                ? remoteDoc.storageBucket!.trimmingCharacters(in: .whitespacesAndNewlines)
                                : parsed.bucket) ?? "verification-documents"
                            let objectPath = parsed.path ?? remoteDoc.storagePath

                            var document = VerificationDocument(
                                documentType: self.verificationDocumentType(from: remoteDoc.documentType),
                                documentPath: objectPath,
                                description: remoteDoc.fileName ?? remoteDoc.description
                            )
                            self.documentBuckets[document.id] = bucket

                            if let fallbackURL = self.resolveSupabasePublicURL(
                                forStoragePath: objectPath,
                                preferredBucket: bucket
                            ) {
                                document.documentURL = fallbackURL
                            } else if let remoteURL = remoteDoc.documentURL,
                                      let url = URL(string: remoteURL),
                                      let scheme = url.scheme?.lowercased(),
                                      scheme == "http" || scheme == "https" {
                                document.documentURL = url
                            }

                            return document
                        }
                        self.renderDocuments()
                    }

                    if self.verificationRequest.aiAnalysisResult == nil, let remoteAI {
                        self.verificationRequest.aiAnalysisResult = AIAnalysisResult(
                            documentQualityScore: remoteAI.documentQualityScore,
                            faceMatchScore: remoteAI.faceMatchScore,
                            documentAuthenticityScore: remoteAI.documentAuthenticityScore,
                            findings: remoteAI.findings ?? [],
                            recommendations: remoteAI.recommendations ?? []
                        )
                    }
                }
            } catch {
            }
        }
    }

    private func verificationDocumentType(from rawType: String) -> VerificationDocumentType {
        switch rawType.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "identity_photo", "identitycard", "identity_card":
            return .identityCard
        case "passport":
            return .passport
        case "driverlicense", "driver_license":
            return .driverLicense
        case "proof_of_ownership", "copyright_page":
            return .ownershipDocument
        case "ownershipdocument", "ownership_document":
            return .ownershipDocument
        case "addressproof", "address_proof":
            return .addressProof
        case "book_cover":
            return .other
        default:
            return .other
        }
    }

    private func isPending(_ status: AuthorVerificationStatus) -> Bool {
        switch status {
        case .documentsSubmitted, .aiAnalysisPending, .aiAnalysisCompleted, .adminReviewPending:
            return true
        default:
            return false
        }
    }

    // MARK: - Actions

    @objc private func viewDocumentTapped(_ sender: UIButton) {
        let index = sender.tag
        guard displayedDocuments.indices.contains(index) else { return }
        openDocument(displayedDocuments[index])
    }

    private func openDocument(_ document: VerificationDocument) {
        Task { [weak self] in
            guard let self else { return }

            if let remoteURL = await self.resolveReachableRemoteURL(for: document) {
                await MainActor.run {
                    let safari = SFSafariViewController(url: remoteURL)
                    self.present(safari, animated: true)
                }
                return
            }

            if let localURL = self.localFileURL(for: document.documentPath) {
                await MainActor.run {
                    let activityVC = UIActivityViewController(activityItems: [localURL], applicationActivities: nil)
                    self.present(activityVC, animated: true)
                }
                return
            }

            await MainActor.run {
                self.showError("Document not found in storage.")
            }
        }
    }

    private func resolveRemoteURLCandidates(for document: VerificationDocument) -> [URL] {
        var candidates: [URL] = []

        if let preferredBucket = documentBuckets[document.id],
           let preferredURL = resolveSupabasePublicURL(
                forStoragePath: document.documentPath,
                preferredBucket: preferredBucket
           ) {
            candidates.append(preferredURL)
        }

        if let reconstructed = resolveSupabasePublicURL(forStoragePath: document.documentPath, preferredBucket: nil) {
            candidates.append(reconstructed)
        }

        if let existingURL = document.documentURL,
           let scheme = existingURL.scheme?.lowercased(),
           scheme == "http" || scheme == "https" {
            candidates.append(existingURL)
        }

        let trimmedPath = document.documentPath.trimmingCharacters(in: .whitespacesAndNewlines)
        if let directURL = URL(string: trimmedPath),
           let scheme = directURL.scheme?.lowercased(),
           scheme == "http" || scheme == "https" {
            candidates.append(directURL)
        }

        var seen = Set<String>()
        return candidates.filter { seen.insert($0.absoluteString).inserted }
    }

    private func resolveReachableRemoteURL(for document: VerificationDocument) async -> URL? {
        for candidate in resolveRemoteURLCandidates(for: document) {
            if await isReachableURL(candidate) {
                return candidate
            }
        }

        for target in storageTargets(for: document) {
            if let signedURL = await resolveSupabaseSignedURL(bucket: target.bucket, path: target.path),
               await isReachableURL(signedURL) {
                return signedURL
            }
        }

        return nil
    }

    private func storageTargets(for document: VerificationDocument) -> [(bucket: String, path: String)] {
        let parsed = parseStoragePathAndBucket(from: document.documentPath)
        guard let path = parsed.path?.trimmingCharacters(in: .whitespacesAndNewlines), !path.isEmpty else {
            return []
        }

        // Ignore placeholder/local tokens that are not object keys.
        if !path.contains("/") && !path.contains(".") {
            return []
        }

        var buckets: [String] = []
        if let mappedBucket = documentBuckets[document.id], !mappedBucket.isEmpty {
            buckets.append(mappedBucket)
        }
        if let parsedBucket = parsed.bucket, !parsedBucket.isEmpty {
            buckets.append(parsedBucket)
        }
        buckets.append(contentsOf: ["verification-documents", "verification_documents", "documents"])

        var seen = Set<String>()
        return buckets
            .filter { seen.insert($0).inserted }
            .map { ($0, path) }
    }

    private func resolveSupabaseSignedURL(bucket: String, path: String) async -> URL? {
        try? await SupabaseManager.shared.client.storage
            .from(bucket)
            .createSignedURL(path: path, expiresIn: 900)
    }

    private func isReachableURL(_ url: URL) async -> Bool {
        var headRequest = URLRequest(url: url)
        headRequest.httpMethod = "HEAD"
        headRequest.timeoutInterval = 8

        if let (_, response) = try? await URLSession.shared.data(for: headRequest),
           let http = response as? HTTPURLResponse {
            if (200...399).contains(http.statusCode) {
                return true
            }
            if http.statusCode != 405 {
                return false
            }
        }

        var probeRequest = URLRequest(url: url)
        probeRequest.httpMethod = "GET"
        probeRequest.timeoutInterval = 8
        probeRequest.setValue("bytes=0-0", forHTTPHeaderField: "Range")
        if let (_, response) = try? await URLSession.shared.data(for: probeRequest),
           let http = response as? HTTPURLResponse,
           (200...399).contains(http.statusCode) {
            return true
        }
        return false
    }

    private func resolveSupabasePublicURL(forStoragePath rawPath: String, preferredBucket: String?) -> URL? {
        let parsed = parseStoragePathAndBucket(from: rawPath)
        guard let normalizedPath = parsed.path, !normalizedPath.isEmpty else { return nil }

        var buckets: [String] = []
        if let preferredBucket, !preferredBucket.isEmpty {
            buckets.append(preferredBucket)
        }
        if let parsedBucket = parsed.bucket, !parsedBucket.isEmpty {
            buckets.append(parsedBucket)
        }
        buckets.append(contentsOf: [
            "verification-documents",
            "verification_documents",
            "documents"
        ])

        var seen = Set<String>()
        for bucket in buckets where seen.insert(bucket).inserted {
            if let publicURLString = try? SupabaseManager.shared.getPublicURL(bucket: bucket, path: normalizedPath),
               let url = URL(string: publicURLString) {
                return url
            }
        }
        return nil
    }

    private func parseStoragePathAndBucket(from rawPath: String) -> (bucket: String?, path: String?) {
        var path = rawPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !path.isEmpty else { return (nil, nil) }

        if let url = URL(string: path),
           let scheme = url.scheme?.lowercased(),
           scheme == "http" || scheme == "https" {
            let components = url.pathComponents
            if let storageIndex = components.firstIndex(of: "storage"),
               components.count > storageIndex + 5,
               components[storageIndex + 1] == "v1",
               components[storageIndex + 2] == "object",
               components[storageIndex + 3] == "public" {
                let bucket = components[storageIndex + 4]
                let pathComponents = components[(storageIndex + 5)...]
                let objectPath = pathComponents.joined(separator: "/")
                return (bucket, objectPath)
            }
            path = url.path
        }

        path = path.removingPercentEncoding ?? path
        path = path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard !path.isEmpty else { return (nil, nil) }

        let knownBuckets = Set([
            "verification-documents",
            "verification_documents",
            "documents",
            "covers",
            "manuscripts"
        ])

        let parts = path.split(separator: "/", maxSplits: 1, omittingEmptySubsequences: true).map(String.init)
        if parts.count == 2, knownBuckets.contains(parts[0]) {
            return (parts[0], parts[1])
        }
        return (nil, path)
    }

    private func localFileURL(for rawPath: String) -> URL? {
        let trimmedPath = rawPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedPath.isEmpty else { return nil }

        if let fileURL = URL(string: trimmedPath), fileURL.isFileURL,
           FileManager.default.fileExists(atPath: fileURL.path) {
            return fileURL
        }

        if trimmedPath.hasPrefix("/") {
            let absoluteURL = URL(fileURLWithPath: trimmedPath)
            if FileManager.default.fileExists(atPath: absoluteURL.path) {
                return absoluteURL
            }
        }

        let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let candidate = documentsURL.appendingPathComponent(trimmedPath)
        if FileManager.default.fileExists(atPath: candidate.path) {
            return candidate
        }

        return nil
    }

    private func documentFileExtension(for document: VerificationDocument) -> String {
        if let url = document.documentURL {
            let ext = url.pathExtension
            if !ext.isEmpty { return ext }
        }

        if let localURL = localFileURL(for: document.documentPath) {
            let ext = localURL.pathExtension
            if !ext.isEmpty { return ext }
        }

        if let remoteURL = resolveRemoteURLCandidates(for: document).first {
            let ext = remoteURL.pathExtension
            if !ext.isEmpty { return ext }
        }

        let fromPath = URL(fileURLWithPath: document.documentPath).pathExtension
        return fromPath
    }

    private func extractedFileName(from document: VerificationDocument) -> String? {
        if let url = document.documentURL {
            let name = url.lastPathComponent.trimmingCharacters(in: .whitespacesAndNewlines)
            if !name.isEmpty { return name }
        }

        let fromPath = URL(fileURLWithPath: document.documentPath).lastPathComponent
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if !fromPath.isEmpty { return fromPath }

        return nil
    }

    private func cleanedDocumentDescription(_ raw: String?) -> String? {
        guard var text = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else {
            return nil
        }

        let lower = text.lowercased()
        let rawKeys: Set<String> = [
            "identitycard", "identity_card", "identity_photo", "identity photo",
            "ownershipdocument", "ownership_document", "proof_of_ownership", "proof of ownership",
            "copyright_page", "book_cover", "other", "file"
        ]
        if rawKeys.contains(lower) {
            return nil
        }

        text = text.replacingOccurrences(of: "_", with: " ")
        text = text.replacingOccurrences(of: "-", with: " ")
        text = text.replacingOccurrences(
            of: "([a-z0-9])([A-Z])",
            with: "$1 $2",
            options: .regularExpression
        )
        text = text.replacingOccurrences(
            of: "\\.[A-Za-z0-9]{2,4}$",
            with: "",
            options: .regularExpression
        )
        text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        return text.capitalized
    }

    @objc private func approveButtonTapped() {
        let alert = UIAlertController(
            title: "Accept Application",
            message: "Are you sure you want to approve this application?",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Accept", style: .default) { [weak self] _ in
            self?.approveVerification()
        })
        present(alert, animated: true)
    }

    @objc private func rejectButtonTapped() {
        let alert = UIAlertController(
            title: "Reject Application",
            message: "Add a reason for rejection.",
            preferredStyle: .alert
        )
        alert.addTextField { textField in
            textField.placeholder = "Reason"
        }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Reject", style: .destructive) { [weak self] _ in
            let reason = alert.textFields?.first?.text ?? ""
            self?.rejectVerification(reason: reason)
        })
        present(alert, animated: true)
    }

    @objc private func deleteAuthorTapped() {
        let alert = UIAlertController(
            title: "Delete Author",
            message: "This removes the author and related local records. Continue?",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Delete", style: .destructive) { [weak self] _ in
            self?.deleteAuthor()
        })
        present(alert, animated: true)
    }

    // MARK: - Review Logic

    private func approveVerification() {
        guard let admin = AdminSessionManager.shared.currentAdmin() else {
            showError("Admin session expired.")
            return
        }

        let enteredNotes = notesTextView.text?.trimmingCharacters(in: .whitespacesAndNewlines)
        let notes = (enteredNotes?.isEmpty == false) ? enteredNotes : nil

        let adminReview = AdminReview(
            adminId: admin.id,
            decision: .approve,
            notes: notes,
            adminName: admin.fullName
        )

        AdminDataModel.shared.addAdminReview(requestId: verificationRequest.id, adminReview: adminReview)
        AdminDataModel.shared.updateVerificationRequestStatus(requestId: verificationRequest.id, status: .verified)

        if let author = AuthorDataModel.shared.getAuthorById(verificationRequest.authorId) {
            var updatedAuthor = author
            updatedAuthor.verificationStatus = .verified
            AuthorDataModel.shared.updateAuthor(updatedAuthor)
        }

        Task {
            try? await SupabaseDataService.shared.updateAuthorVerificationStatus(
                authorId: verificationRequest.authorId,
                status: .verified
            )

            try? await NotificationDeliveryService.shared.notifyVerificationApproved(
                authorId: verificationRequest.authorId,
                verificationId: verificationRequest.id,
                bookId: verificationRequest.relatedBookId,
                bookTitle: verificationRequest.bookTitle ?? "Your Book"
            )
        }

        updateLinkedBookAfterDecision(approved: true)
        showSuccessAndReturn("Application accepted successfully.")
    }

    private func rejectVerification(reason: String) {
        guard let admin = AdminSessionManager.shared.currentAdmin() else {
            showError("Admin session expired.")
            return
        }

        var notes = notesTextView.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            if !notes.isEmpty { notes += "\n\n" }
            notes += "Rejection reason: \(reason)"
        }

        let adminReview = AdminReview(
            adminId: admin.id,
            decision: .reject,
            notes: notes.isEmpty ? nil : notes,
            adminName: admin.fullName
        )

        AdminDataModel.shared.addAdminReview(requestId: verificationRequest.id, adminReview: adminReview)
        AdminDataModel.shared.updateVerificationRequestStatus(requestId: verificationRequest.id, status: .rejected)

        if let author = AuthorDataModel.shared.getAuthorById(verificationRequest.authorId) {
            var updatedAuthor = author
            updatedAuthor.verificationStatus = .rejected
            AuthorDataModel.shared.updateAuthor(updatedAuthor)
        }

        Task {
            try? await SupabaseDataService.shared.updateAuthorVerificationStatus(
                authorId: verificationRequest.authorId,
                status: .rejected
            )

            try? await NotificationDeliveryService.shared.notifyVerificationRejected(
                authorId: verificationRequest.authorId,
                verificationId: verificationRequest.id,
                bookId: verificationRequest.relatedBookId,
                bookTitle: verificationRequest.bookTitle ?? "Your Book",
                adminNotes: notes.isEmpty ? nil : notes
            )
        }

        updateLinkedBookAfterDecision(approved: false, rejectionReason: notes)
        showSuccessAndReturn("Application rejected.")
    }

    private func updateLinkedBookAfterDecision(approved: Bool, rejectionReason: String? = nil) {
        guard let request = verificationRequest else { return }
        var preferredBookId: UUID?

        if var localBook = resolveLinkedBookForDecision() {
            preferredBookId = localBook.id
            applyDecision(approved, to: &localBook, rejectionReason: rejectionReason)
            _ = AuthorDataModel.shared.updateBook(localBook, for: request.authorId)

            Task {
                do {
                    try await AuthorDataModelSupabase.shared.updateBook(localBook)
                } catch {
                }
            }
        }

        // Reconcile on Supabase as source of truth so author-side Drafts clears pending
        // even when local linkage is stale or missing.
        Task {
            do {
                let remoteBooks = try await AuthorDataModelSupabase.shared.getAllBooks(for: request.authorId)
                var remoteBook: Book?

                if let preferredBookId {
                    remoteBook = remoteBooks.first(where: { $0.id == preferredBookId })
                }
                if remoteBook == nil {
                    remoteBook = self.resolveLinkedBookForDecision(in: remoteBooks)
                }

                guard var remoteBook else {
                    return
                }

                self.applyDecision(approved, to: &remoteBook, rejectionReason: rejectionReason)
                try await AuthorDataModelSupabase.shared.updateBook(remoteBook)
            } catch {
            }
        }
    }

    private func applyDecision(_ approved: Bool, to book: inout Book, rejectionReason: String? = nil) {
        // Once reviewed, book leaves pending state.
        book.awaitingVerification = false
        
        if approved {
            book.status = .draft
            book.verificationId = verificationRequest.id
            book.rejectionReason = nil
        } else {
            // Rejection: preserve verificationId link and store rejection reason
            book.status = .rejected
            book.verificationId = verificationRequest.id
            book.rejectionReason = rejectionReason
        }
    }

    private func resolveLinkedBookForDecision() -> Book? {
        if let relatedBookId = verificationRequest.relatedBookId,
           let linkedById = AuthorDataModel.shared.getBookById(relatedBookId, authorId: verificationRequest.authorId) {
            return linkedById
        }

        if let author = AuthorDataModel.shared.getAuthorById(verificationRequest.authorId) {
            if let linkedByVerification = author.books.first(where: { $0.verificationId == verificationRequest.id }) {
                return linkedByVerification
            }
            return resolveLinkedBookForDecision(in: author.books)
        }

        return nil
    }

    private func resolveLinkedBookForDecision(in books: [Book]) -> Book? {
        if let relatedBookId = verificationRequest.relatedBookId,
           let linkedById = books.first(where: { $0.id == relatedBookId }) {
            return linkedById
        }

        if let linkedByVerification = books.first(where: { $0.verificationId == verificationRequest.id }) {
            return linkedByVerification
        }

        let requestedTitle = normalizedTitleKey(verificationRequest.bookTitle)
        if !requestedTitle.isEmpty {
            let matchedByTitle = books
                .filter {
                    normalizedTitleKey($0.title) == requestedTitle
                        && ($0.awaitingVerification || $0.status == .pendingApproval || $0.verificationId == nil)
                }
                .sorted { $0.updatedAt > $1.updatedAt }
                .first

            if let matchedByTitle {
                return matchedByTitle
            }
        }

        let pendingBooks = books.filter { $0.awaitingVerification || $0.status == .pendingApproval }
        if pendingBooks.count == 1 {
            return pendingBooks.first
        }

        return nil
    }

    private func normalizedTitleKey(_ title: String?) -> String {
        let raw = (title ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        guard !raw.isEmpty else { return "" }

        let scalars = raw.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }
        return String(String.UnicodeScalarView(scalars))
    }

    private func deleteAuthor() {
        AuthorDataModel.shared.deleteAuthor(verificationRequest.authorId)

        Task {
            try? await SupabaseDataService.shared.deleteAuthorCascade(authorId: verificationRequest.authorId)
        }

        showSuccessAndReturn("Author removed.")
    }

    // MARK: - Alerts

    private func showError(_ message: String) {
        let alert = UIAlertController(title: "Error", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }

    private func showSuccessAndReturn(_ message: String) {
        // Post notification to refresh admin queue
        NotificationCenter.default.post(name: .adminVerificationDecisionMade, object: nil)
        
        let alert = UIAlertController(title: "Done", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { [weak self] _ in
            self?.navigationController?.popViewController(animated: true)
        })
        present(alert, animated: true)
    }
}
