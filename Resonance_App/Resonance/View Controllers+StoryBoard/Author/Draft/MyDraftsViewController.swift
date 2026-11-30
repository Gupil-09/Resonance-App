import UIKit
import AVFoundation

class MyDraftsViewController: UIViewController {

    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var subtitleLabel: UILabel!
    @IBOutlet weak var segmentedControl: UISegmentedControl!
    @IBOutlet weak var tableView: UITableView!

    var author: Author?
    var filteredBooks: [Book] = []
    private var statusPollingTimer: Timer?
    private var loadBooksTask: Task<Void, Never>?
    private var isLoadBooksSyncInFlight = false
    private var pendingLoadBooksRequest = false
    private var publishingBookIds = Set<UUID>()
    private var deletingBookIds = Set<UUID>()
    private let draftPreviewTag = AudioPlayerManager.draftPreviewTag

    private func draftDeleteDebug(_ message: String) {
#if DEBUG
        print("[DraftDeleteDebug] \(message)")
#endif
    }

    private func ownedBooks(for author: Author) -> [Book] {
        let owned = author.books.filter { $0.authorId == author.id }
        if owned.count != author.books.count {
        }
        return owned
    }

    private func clearDraftsState() {
        author = nil
        filteredBooks = []
        tableView?.reloadData()
        segmentedControl?.setTitle("All (0)", forSegmentAt: 0)
        segmentedControl?.setTitle("Draft (0)", forSegmentAt: 1)
        segmentedControl?.setTitle("Processing (0)", forSegmentAt: 2)
        if segmentedControl?.numberOfSegments ?? 0 > 3 {
            segmentedControl?.setTitle("Ready (0)", forSegmentAt: 3)
        }
        if segmentedControl?.numberOfSegments ?? 0 > 4 {
            segmentedControl?.setTitle("Rejected (0)", forSegmentAt: 4)
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Draft"
        navigationController?.navigationBar.prefersLargeTitles = true
        navigationItem.largeTitleDisplayMode = .always
        configureUI()
        
        // Remove all segments and recreate with all 5 segments to fix storyboard limitations
        segmentedControl.removeAllSegments()
        segmentedControl.insertSegment(withTitle: "All (0)", at: 0, animated: false)
        segmentedControl.insertSegment(withTitle: "Draft (0)", at: 1, animated: false)
        segmentedControl.insertSegment(withTitle: "Working (0)", at: 2, animated: false)
        segmentedControl.insertSegment(withTitle: "Ready (0)", at: 3, animated: false)
        segmentedControl.insertSegment(withTitle: "Rejected (0)", at: 4, animated: false)
        segmentedControl.selectedSegmentIndex = 0
        
        // Distribute width evenly across all segments
        segmentedControl.apportionsSegmentWidthsByContent = false
        
        // Reduce font size to fit all segment text
        let fontSize: CGFloat = 10
        segmentedControl.setTitleTextAttributes([.font: UIFont.systemFont(ofSize: fontSize)], for: .normal)
        
        loadBooks()
        
        // Listen for book status changes
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleBookStatusChanged),
            name: NSNotification.Name("BookStatusChanged"),
            object: nil
        )
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
        statusPollingTimer?.invalidate()
        loadBooksTask?.cancel()
    }
    
    @objc private func handleBookStatusChanged() {
        guard isViewLoaded, view.window != nil else { return }
        guard deletingBookIds.isEmpty else {
            draftDeleteDebug("ignoring BookStatusChanged while delete is in progress")
            return
        }
        loadBooks()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // Reload books when view appears (in case new book was created)
        loadBooks()
        startStatusPolling()
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopStatusPolling()
    }

    func configureUI() {
        titleLabel.isHidden = true
        subtitleLabel.isHidden = true
        tableView.delegate = self
        tableView.dataSource = self
        tableView.contentInsetAdjustmentBehavior = .automatic
        // Keep card rows stable to avoid intermittent self-sizing conflicts.
        tableView.rowHeight = 208
        tableView.estimatedRowHeight = 208
        tableView.separatorStyle = .none
    }

    func loadBooks() {
        AuthorDataModel.shared.reloadFromDisk()
        
        guard let currentUser = UserDataModel.shared.getCurrentUser() else {
            clearDraftsState()
            return
        }

        let localAuthor = AuthorDataModel.shared.getAuthor(for: currentUser.id)
        self.author = localAuthor
        if localAuthor != nil {
            segmentChanged(segmentedControl)
            updateSegmentCounts()
        } else {
            clearDraftsState()
        }

        guard !isLoadBooksSyncInFlight else {
            pendingLoadBooksRequest = true
            draftDeleteDebug("loadBooks coalesced while sync is in flight")
            return
        }

        if !deletingBookIds.isEmpty {
            draftDeleteDebug("loadBooks skipped remote sync while deleting \(deletingBookIds.count) book(s)")
            return
        }
        isLoadBooksSyncInFlight = true
        
        //  SYNC BOOKS FROM SUPABASE BACKEND
        loadBooksTask = Task { [weak self] in
            guard let self else { return }
            defer {
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.isLoadBooksSyncInFlight = false
                    self.loadBooksTask = nil
                    if self.pendingLoadBooksRequest {
                        self.pendingLoadBooksRequest = false
                        self.loadBooks()
                    }
                }
            }

            do {
                let supabaseAuthor = try await AuthorDataModelSupabase.shared.resolveBestAuthorMatch(
                    for: currentUser,
                    localAuthor: localAuthor,
                    allowCreate: false
                )
                guard !Task.isCancelled else { return }
                guard let supabaseAuthor else {
                    await MainActor.run {
                        self.draftDeleteDebug("loadBooks no supabaseAuthor for current user; keeping local state")
                        if self.author == nil {
                            self.clearDraftsState()
                        }
                    }
                    return
                }
                AuthorDataModel.shared.replaceLocalAuthor(for: currentUser.id, with: supabaseAuthor)
                self.author = AuthorDataModel.shared.getAuthor(for: currentUser.id) ?? supabaseAuthor

                guard let syncedAuthor = self.author else {
                    await MainActor.run {
                        self.clearDraftsState()
                    }
                    return
                }

                guard syncedAuthor.userId == currentUser.id else {
                    await MainActor.run {
                        self.clearDraftsState()
                    }
                    return
                }


                let supabaseBooks = try await AuthorDataModelSupabase.shared.getAllBooks(for: syncedAuthor.id)

                let verificationRequests = (try? await SupabaseDataService.shared
                    .getVerificationRequests(forAuthorId: syncedAuthor.id)) ?? []
                guard !Task.isCancelled else { return }
                self.draftDeleteDebug(
                    "loadBooks syncedAuthor=\(syncedAuthor.id.uuidString) supabaseBooks=\(supabaseBooks.count) verificationRequests=\(verificationRequests.count)"
                )
                let reconciledSupabaseBooks = self.reconcileBooksWithVerificationState(
                    supabaseBooks,
                    verificationRequests: verificationRequests
                )
                guard !Task.isCancelled else { return }
                AuthorDataModel.shared.replaceRemoteBooks(reconciledSupabaseBooks, for: syncedAuthor.id)
                
                // Reload UI after sync
                await MainActor.run {
                    guard !Task.isCancelled else { return }
                    if let updatedAuthor = AuthorDataModel.shared.getAuthor(for: currentUser.id) {
                        self.author = updatedAuthor
                    }
                    self.segmentChanged(self.segmentedControl)
                    self.updateSegmentCounts()
                }
            } catch {
                await MainActor.run {
                    self.draftDeleteDebug("loadBooks Supabase sync failed error=\(error.localizedDescription)")
                    if self.author == nil {
                        self.clearDraftsState()
                    } else {
                        self.segmentChanged(self.segmentedControl)
                        self.updateSegmentCounts()
                    }
                }
            }
        }
    }

    private func reconcileBooksWithVerificationState(
        _ books: [Book],
        verificationRequests: [SupabaseDataService.SupabaseVerificationRequest]
    ) -> [Book] {
        guard !books.isEmpty, !verificationRequests.isEmpty else { return books }

        let sortedRequests = verificationRequests.sorted { lhs, rhs in
            let lhsDate = lhs.updatedAt ?? lhs.submittedAt ?? .distantPast
            let rhsDate = rhs.updatedAt ?? rhs.submittedAt ?? .distantPast
            return lhsDate > rhsDate
        }

        var requestByVerificationId: [UUID: SupabaseDataService.SupabaseVerificationRequest] = [:]
        var requestByBookId: [UUID: SupabaseDataService.SupabaseVerificationRequest] = [:]
        var requestByStrictTitle: [String: SupabaseDataService.SupabaseVerificationRequest] = [:]
        var requestByLooseTitle: [String: SupabaseDataService.SupabaseVerificationRequest] = [:]

        for request in sortedRequests {
            if requestByVerificationId[request.id] == nil {
                requestByVerificationId[request.id] = request
            }

            if let bookId = request.bookId, requestByBookId[bookId] == nil {
                requestByBookId[bookId] = request
            }

            let strictTitleKey = request.bookTitle.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if !strictTitleKey.isEmpty, requestByStrictTitle[strictTitleKey] == nil {
                requestByStrictTitle[strictTitleKey] = request
            }

            let looseTitleKey = normalizedTitleKey(request.bookTitle)
            if !looseTitleKey.isEmpty, requestByLooseTitle[looseTitleKey] == nil {
                requestByLooseTitle[looseTitleKey] = request
            }
        }

        return books.map { book in
            var updatedBook = book

            let strictTitleKey = updatedBook.title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let looseTitleKey = normalizedTitleKey(updatedBook.title)
            let matchedByBook = requestByBookId[updatedBook.id]
            let matchedByVerification: SupabaseDataService.SupabaseVerificationRequest?
            if let verificationId = updatedBook.verificationId {
                matchedByVerification = requestByVerificationId[verificationId]
            } else {
                matchedByVerification = nil
            }
            let matchedByStrictTitle = strictTitleKey.isEmpty ? nil : requestByStrictTitle[strictTitleKey]
            let matchedByLooseTitle = looseTitleKey.isEmpty ? nil : requestByLooseTitle[looseTitleKey]
            let matchedByTitle = matchedByStrictTitle ?? matchedByLooseTitle

            let matchedRequest = resolveBestVerificationRequest(
                for: updatedBook,
                matchedByBook: matchedByBook,
                matchedByVerification: matchedByVerification,
                matchedByTitle: matchedByTitle,
                shouldUseTitleFallback: updatedBook.awaitingVerification || updatedBook.status == .pendingApproval
            )

            guard let matchedRequest else { return updatedBook }

            let normalizedStatus = normalizedVerificationStatus(matchedRequest.verificationStatus)

            if isVerificationPending(normalizedStatus) {
                updatedBook.awaitingVerification = true
                updatedBook.status = .pendingApproval
                updatedBook.verificationId = matchedRequest.id
            } else if isVerificationResolved(normalizedStatus) {
                updatedBook.awaitingVerification = false
                
                // Check if verification was rejected or approved
                if normalizedStatus == "rejected" {
                    updatedBook.status = .rejected
                    // Keep verificationId to maintain link to rejection details
                    updatedBook.verificationId = matchedRequest.id
                    // Note: rejectionReason should already be set from admin rejection flow
                } else {
                    // Verification approved/verified
                    if updatedBook.status == .pendingApproval {
                        updatedBook.status = .draft
                    }
                    updatedBook.verificationId = matchedRequest.id
                }
            }

            return updatedBook
        }
    }

    private func normalizedTitleKey(_ rawTitle: String) -> String {
        let lowered = rawTitle
            .folding(options: [.diacriticInsensitive, .widthInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        guard !lowered.isEmpty else { return "" }

        let scalars = lowered.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }
        return String(String.UnicodeScalarView(scalars))
    }

    private func resolveBestVerificationRequest(
        for book: Book,
        matchedByBook: SupabaseDataService.SupabaseVerificationRequest?,
        matchedByVerification: SupabaseDataService.SupabaseVerificationRequest?,
        matchedByTitle: SupabaseDataService.SupabaseVerificationRequest?,
        shouldUseTitleFallback: Bool
    ) -> SupabaseDataService.SupabaseVerificationRequest? {
        // book_id is the strongest relationship and should override stale verification_id pointers.
        if let matchedByBook {
            return matchedByBook
        }

        // If a stale verification_id still points to an older pending row but title-level
        // reconciliation sees a newer resolved row, prefer the resolved status.
        if let matchedByVerification,
           shouldUseTitleFallback,
           let matchedByTitle,
           isVerificationPending(normalizedVerificationStatus(matchedByVerification.verificationStatus)),
           isVerificationResolved(normalizedVerificationStatus(matchedByTitle.verificationStatus)) {
            return matchedByTitle
        }

        if let matchedByVerification {
            if let linkedBookId = matchedByVerification.bookId, linkedBookId == book.id {
                return matchedByVerification
            }

            // Ignore stale verification pointers that no longer map to this book.
            if shouldUseTitleFallback {
                return matchedByTitle
            }

            return nil
        }

        if shouldUseTitleFallback {
            return matchedByTitle
        }

        return nil
    }

    private func normalizedVerificationStatus(_ rawStatus: String) -> String {
        let normalized = rawStatus
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        switch normalized {
        case "approved", "approve", "accepted", "accept", "author_approved":
            return "verified"
        case "declined", "deny", "denied", "author_rejected":
            return "rejected"
        default:
            return normalized
        }
    }

    private func isVerificationPending(_ status: String) -> Bool {
        switch status {
        case "documents_submitted",
             "ai_analysis_pending",
             "ai_analysis_completed",
             "admin_review_pending",
             "pending",
             "pending_review",
             "under_review",
             "in_review",
             "awaiting_verification",
             "awaiting_admin_approval",
             "submitted",
             "not_started":
            return true
        default:
            return false
        }
    }

    private func isVerificationResolved(_ status: String) -> Bool {
        switch status {
        case "verified",
             "admin_review_completed",
             "rejected",
             "approved",
             "accept",
             "accepted",
             "completed",
             "done",
             "declined",
             "denied":
            return true
        default:
            return false
        }
    }

    func updateSegmentCounts() {
        guard let author = author else { return }
        let books = ownedBooks(for: author)
        let allCount = books.filter { $0.status != .published }.count
        let draftCount = books.filter { $0.status == .draft || $0.status == .pendingApproval }.count
        let processingCount = books.filter { $0.status == .processing }.count
        let readyCount = books.filter { $0.status == .ready }.count
        let rejectedCount = books.filter { $0.status == .rejected }.count

        segmentedControl.setTitle("All (\(allCount))", forSegmentAt: 0)
        segmentedControl.setTitle("Draft (\(draftCount))", forSegmentAt: 1)
        segmentedControl.setTitle("Working (\(processingCount))", forSegmentAt: 2)
        
        // Update segment 3 to show Ready count if it exists
        if segmentedControl.numberOfSegments > 3 {
            segmentedControl.setTitle("Ready (\(readyCount))", forSegmentAt: 3)
        }
        
        // Update segment 4 to show Rejected count if it exists
        if segmentedControl.numberOfSegments > 4 {
            segmentedControl.setTitle("Rejected (\(rejectedCount))", forSegmentAt: 4)
        }
    }

    @IBAction func segmentChanged(_ sender: UISegmentedControl) {
        guard let author = author else { return }
        let books = ownedBooks(for: author)
        switch segmentedControl.selectedSegmentIndex {
        case 0: 
            // All - show all books except published (published books appear in My Books)
            filteredBooks = books.filter { $0.status != .published }
        case 1: 
            // Draft - show draft + pending-approval books (exclude published)
            filteredBooks = books.filter { $0.status == .draft || $0.status == .pendingApproval }
        case 2: 
            // Processing - show books being processed
            filteredBooks = books.filter { $0.status == .processing }
        case 3:
            // Ready - show completed audiobooks ready to listen (not yet published)
            filteredBooks = books.filter { $0.status == .ready }
        case 4:
            // Rejected - show books that were rejected by admin
            filteredBooks = books.filter { $0.status == .rejected }
        default: 
            filteredBooks = books.filter { $0.status != .published }
        }
        tableView.reloadData()
    }
}

extension MyDraftsViewController: UITableViewDataSource, UITableViewDelegate {

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return filteredBooks.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(withIdentifier: "BookCardCell", for: indexPath) as? BookCardTableViewCell else {
            return UITableViewCell()
        }
        
        guard indexPath.row < filteredBooks.count else {
            return UITableViewCell()
        }
        
        let book = filteredBooks[indexPath.row]
        cell.configure(with: book)
        cell.delegate = self
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let selectedBook = filteredBooks[indexPath.row]
        if selectedBook.awaitingVerification || selectedBook.status == .pendingApproval {
            let alert = UIAlertController(
                title: "Admin Approval Pending",
                message: "This book is still under review. Audiobook generation will unlock after approval.",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            present(alert, animated: true)
            return
        }

        if selectedBook.status == .ready {
            showReadyBookActions(for: selectedBook, indexPath: indexPath)
            return
        }

        performSegue(withIdentifier: "showBookReview", sender: indexPath)
    }
    
    // MARK: - Swipe to Delete
    
    func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        guard editingStyle == .delete else { return }
        
        let bookToDelete = filteredBooks[indexPath.row]
        
        // Show confirmation alert
        let alert = UIAlertController(
            title: "Delete Book?",
            message: "Are you sure you want to delete '\(bookToDelete.title)'? This action cannot be undone.",
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Delete", style: .destructive) { [weak self] _ in
            self?.deleteBook(bookToDelete)
        })
        
        present(alert, animated: true)
    }

    private func showReadyBookActions(for book: Book, indexPath: IndexPath) {
        let alert = UIAlertController(
            title: book.title,
            message: "Choose an action",
            preferredStyle: .actionSheet
        )

        alert.addAction(UIAlertAction(title: "Publish to Listeners", style: .default) { [weak self] _ in
            self?.confirmPublishAudiobook(book)
        })

        alert.addAction(UIAlertAction(title: "Edit Book Details", style: .default) { [weak self] _ in
            self?.performSegue(withIdentifier: "showBookReview", sender: indexPath)
        })

        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))

        if let popover = alert.popoverPresentationController {
            if let cell = tableView.cellForRow(at: indexPath) {
                popover.sourceView = cell
                popover.sourceRect = cell.bounds
            } else {
                popover.sourceView = view
                popover.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
            }
        }

        present(alert, animated: true)
    }

    private func confirmPublishAudiobook(_ book: Book) {
        let confirmAlert = UIAlertController(
            title: "Publish to Listeners?",
            message: "Are you sure you want to publish '\(book.title)' to all listeners?",
            preferredStyle: .alert
        )

        confirmAlert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        confirmAlert.addAction(UIAlertAction(title: "Publish", style: .default) { [weak self] _ in
            self?.publishAudiobook(book)
        })

        present(confirmAlert, animated: true)
    }

    private func publishAudiobook(_ book: Book) {
        guard let author else {
            showError(message: "Could not find author profile. Please try again.")
            return
        }

        guard !publishingBookIds.contains(book.id) else {
            return
        }

        publishingBookIds.insert(book.id)

        Task { [weak self] in
            do {
                let success = try await AudiobookPublishingService.shared.publishAudiobookAsync(book: book, author: author)

                await MainActor.run {
                    guard let self else { return }
                    self.publishingBookIds.remove(book.id)

                    if success {
                        self.loadBooks()
                        self.showSuccess(message: "Your audiobook '\(book.title)' is now published for listeners.")
                    } else {
                        self.showError(message: "Publishing failed. Please ensure your audiobook is ready and try again.")
                    }
                }
            } catch {
                await MainActor.run {
                    guard let self else { return }
                    self.publishingBookIds.remove(book.id)
                    self.showError(message: "Publishing failed. \(error.localizedDescription)")
                }
            }
        }
    }
    
    private func deleteBook(_ bookToDelete: Book) {
        guard let author = author else { return }
        guard deletingBookIds.isEmpty else {
            draftDeleteDebug("delete ignored: another delete is already in progress")
            return
        }
        guard !deletingBookIds.contains(bookToDelete.id) else {
            draftDeleteDebug("delete ignored: already in progress bookId=\(bookToDelete.id.uuidString)")
            return
        }

        deletingBookIds.insert(bookToDelete.id)
        tableView.isUserInteractionEnabled = false
        draftDeleteDebug(
            "delete requested bookId=\(bookToDelete.id.uuidString) title=\(bookToDelete.title) status=\(bookToDelete.status.rawValue) authorId=\(author.id.uuidString)"
        )
        removeDeletedBookFromVisibleState(bookToDelete)

        Task { [weak self] in
            guard let self else { return }

            do {
                self.draftDeleteDebug("deleteBookEverywhere start bookId=\(bookToDelete.id.uuidString)")
                try await AuthorDataModel.shared.deleteBookEverywhere(bookToDelete.id, from: author.id)
                self.draftDeleteDebug("deleteBookEverywhere success bookId=\(bookToDelete.id.uuidString)")

                await MainActor.run {
                    self.deletingBookIds.remove(bookToDelete.id)
                    self.tableView.isUserInteractionEnabled = true
                    if bookToDelete.status == .published {
                        AudiobookPublishingService.shared.deleteAudiobook(bookId: bookToDelete.id)
                    }

                    self.deleteBookFiles(for: bookToDelete)
                    self.draftDeleteDebug("local files cleanup done bookId=\(bookToDelete.id.uuidString)")
                    self.loadBooks()
                }
            } catch {
                self.draftDeleteDebug(
                    "delete failed bookId=\(bookToDelete.id.uuidString) authorId=\(author.id.uuidString) error=\(error.localizedDescription)"
                )
                await MainActor.run {
                    self.deletingBookIds.remove(bookToDelete.id)
                    self.tableView.isUserInteractionEnabled = true
                    self.loadBooks()
                    let alert = UIAlertController(
                        title: "Delete Failed",
                        message: "Could not delete '\(bookToDelete.title)' from server. \(error.localizedDescription)",
                        preferredStyle: .alert
                    )
                    alert.addAction(UIAlertAction(title: "OK", style: .default))
                    self.present(alert, animated: true)
                }
            }
        }
    }

    private func removeDeletedBookFromVisibleState(_ bookToDelete: Book) {
        if var currentAuthor = author {
            let deletedTitleKey = normalizedTitleKey(bookToDelete.title)
            if !deletedTitleKey.isEmpty {
                currentAuthor.books.removeAll { normalizedTitleKey($0.title) == deletedTitleKey }
            } else {
                currentAuthor.books.removeAll { $0.id == bookToDelete.id }
            }
            author = currentAuthor
        }

        let deletedTitleKey = normalizedTitleKey(bookToDelete.title)
        if !deletedTitleKey.isEmpty {
            filteredBooks.removeAll { normalizedTitleKey($0.title) == deletedTitleKey }
        } else {
            filteredBooks.removeAll { $0.id == bookToDelete.id }
        }

        tableView.reloadData()
        updateSegmentCounts()
    }
    
    private func deleteBookFiles(for book: Book) {
        let fileManager = FileManager.default
        let documentsURL = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        
        if let coverPath = book.coverImagePath, !coverPath.isEmpty {
            let coverURL = documentsURL.appendingPathComponent(coverPath)
            try? fileManager.removeItem(at: coverURL)
        }
        
        if let manuscriptPath = book.manuscriptPath, !manuscriptPath.isEmpty {
            let manuscriptURL = documentsURL.appendingPathComponent(manuscriptPath)
            try? fileManager.removeItem(at: manuscriptURL)
        }
        
        if let audiobookPath = book.audiobookPath, !audiobookPath.isEmpty {
            let audiobookURL = documentsURL.appendingPathComponent(audiobookPath)
            try? fileManager.removeItem(at: audiobookURL)
        }
    }
    
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        
        if segue.identifier == "showBookReview" {
            if let indexPath = sender as? IndexPath,
               let reviewVC = segue.destination as? BookReviewDetailViewController {
                let book = filteredBooks[indexPath.row]
                
                reviewVC.book = book
                reviewVC.author = author
                
                // Configure sheet presentation
                if #available(iOS 15.0, *),
                   let sheet = reviewVC.sheetPresentationController {
                    sheet.detents = [.large()]
                    sheet.prefersGrabberVisible = true
                }
            } else {
            }
        }
    }
}

// MARK: - BookCardTableViewCellDelegate
extension MyDraftsViewController: BookCardTableViewCellDelegate {
    func bookCardCell(_ cell: BookCardTableViewCell, didTapActionFor book: Book) {
        
        guard author != nil else {
            return
        }
        
        switch book.status {
        case .draft, .pendingApproval:
            if book.awaitingVerification || book.status == .pendingApproval {
                let alert = UIAlertController(
                    title: "Admin Approval Pending",
                    message: "This book is waiting for admin verification (ISBN/copyright/cover check).",
                    preferredStyle: .alert
                )
                alert.addAction(UIAlertAction(title: "OK", style: .default))
                present(alert, animated: true)
                return
            }
            // Show book review detail
            if let indexPath = tableView.indexPath(for: cell) {
                performSegue(withIdentifier: "showBookReview", sender: indexPath)
            } else {
            }
            
        case .inReview, .processing:
            let alert = UIAlertController(
                title: "Processing",
                message: "Your audiobook is being generated. This may take a few minutes.",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            present(alert, animated: true)
            
        case .ready, .published:
            previewAudiobook(for: book)
            
        case .rejected:
            handleRejectedBookResubmission(book)
        }
    }
    
    private func handleRejectedBookResubmission(_ book: Book) {
        // Rejected books must be re-created as new entries (no in-place re-submit).
        let rejectionMessage = book.rejectionReason ?? "Your book verification was rejected by the admin."
        let fullMessage = "\(rejectionMessage)\n\nThis entry cannot be re-submitted. Please create a new book entry and upload documents again."
        
        let alert = UIAlertController(
            title: "Book Rejected",
            message: fullMessage,
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Delete Book", style: .destructive) { [weak self] _ in
            self?.deleteBook(book)
        })
        alert.addAction(UIAlertAction(title: "Create New Entry", style: .default) { [weak self] _ in
            self?.tabBarController?.selectedIndex = 0
        })
        
        present(alert, animated: true)
    }
    
    private func previewAudiobook(for book: Book) {
        
        guard let author = author else {
            return
        }
        
        // Chapters with Supabase audio URLs are ready to stream – no local file needed
        let hasStreamableChapters = book.chapters.contains { !($0.audioFileURL ?? "").isEmpty }
        
        guard hasStreamableChapters else {
            let alert = UIAlertController(
                title: "Audiobook Not Ready",
                message: "No audio has been generated for this book yet.",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            present(alert, animated: true)
            return
        }
        
        // Convert to ListenerAudiobook
        let listenerAudiobook = convertToListenerAudiobook(book: book, author: author)
        var draftNavigationQueue = buildDraftNavigationQueue(author: author)
        if !draftNavigationQueue.contains(where: { $0.bookId == listenerAudiobook.bookId }) {
            draftNavigationQueue.insert(listenerAudiobook, at: 0)
        }
        
        // Open NowPlayingViewController
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        guard let nowPlayingVC = storyboard.instantiateViewController(withIdentifier: "NowPlayingViewController") as? NowPlayingViewController else {
            return
        }
        
        nowPlayingVC.audiobook = listenerAudiobook
        nowPlayingVC.experienceMode = .pureNarration
        nowPlayingVC.navigationQueue = draftNavigationQueue
        nowPlayingVC.restrictNavigationToQueue = true
        nowPlayingVC.forceReloadPlayback = true
        nowPlayingVC.modalPresentationStyle = .fullScreen
        
        present(nowPlayingVC, animated: true)
    }

    private func buildDraftNavigationQueue(author: Author) -> [ListenerAudiobook] {
        let playableDraftBooks = filteredBooks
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

        var listenerAudiobook = ListenerAudiobook(
            bookId: book.id,
            title: book.title,
            authorName: author.listenerDisplayName,
            authorId: author.id,
            genre: convertGenre(book.genre),
            duration: totalDuration,
            description: book.description
        )

        listenerAudiobook.chapters = listenerChapters
        listenerAudiobook.tags = [draftPreviewTag]

        if let coverPath = book.coverImagePath, !coverPath.isEmpty {
            listenerAudiobook.coverImageURL = coverPath
        } else if let coverURL = book.coverImageURL, !coverURL.isEmpty {
            listenerAudiobook.coverImageURL = coverURL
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
    
    // MARK: - Status Polling
    
    private func startStatusPolling() {
        guard let author = author else { return }
        let processingBooks = ownedBooks(for: author).filter { $0.status == .processing }
        
        guard !processingBooks.isEmpty else { return }
        
        statusPollingTimer?.invalidate()
        
        statusPollingTimer = Timer.scheduledTimer(withTimeInterval: 30.0, repeats: true) { [weak self] _ in
            self?.checkAllProcessingBooks()
        }
        
        checkAllProcessingBooks()
    }
    
    private func stopStatusPolling() {
        statusPollingTimer?.invalidate()
        statusPollingTimer = nil
    }
    
    private func checkAllProcessingBooks() {
        guard let author = author else { return }
        let processingBooks = ownedBooks(for: author).filter { $0.status == .processing }
        
        guard !processingBooks.isEmpty else {
            stopStatusPolling()
            return
        }
        
        for book in processingBooks {
            checkBookStatus(book)
        }
    }
    
    private func checkBookStatus(_ book: Book) {
        guard let taskId = book.processingJobId else {
            return
        }
        
        let statusURLString = "\(BookReviewDetailViewController.backendBaseURL)/status/\(taskId)"
        
        guard let statusURL = URL(string: statusURLString) else {
            return
        }
        
        guard let authHeader = BookReviewDetailViewController.runpodAuthorizationHeader else {
            return
        }

        var request = URLRequest(url: statusURL)
        request.setValue(authHeader, forHTTPHeaderField: "Authorization")
        
        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            guard let self = self else { return }
            
            if error != nil {
                return
            }
            
            guard let data = data else {
                return
            }
            
            do {
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    
                    if let status = (json["status"] as? String)?.uppercased() {
                        
                        if status == "COMPLETED" {
                            DispatchQueue.main.async {
                                let output = json["output"] as? [String: Any]
                                let success = output?["success"] as? Bool ?? true
                                if !success {
                                    let errorText = output?["error"] as? String ?? "Generation failed"
                                    self.updateBookStatus(book, to: .draft)
                                    self.showError(message: errorText)
                                    return
                                }

                                let chapters = output?["chapters"] as? [[String: Any]] ?? []
                                if chapters.isEmpty {
                                    self.updateBookStatus(book, to: .draft)
                                    self.showError(message: "Generation completed but no chapter audio was returned.")
                                } else {
                                    self.updateBookFromCompletedChapters(book: book, chapters: chapters)
                                }
                            }
                        } else if status == "FAILED" || status == "CANCELLED" || status == "TIMED_OUT" {
                            DispatchQueue.main.async {
                                self.updateBookStatus(book, to: .draft)
                                self.showError(message: "Audiobook generation failed for '\(book.title)'")
                            }
                        }
                    }
                }
            } catch {
            }
        }.resume()
    }
    
    private func downloadAudiobook(for book: Book, taskId: String) {
        guard let authorId = author?.id else {
            return
        }
        
        let backendBaseURL = "https://kmt9o6lys525k4-5000.proxy.runpod.net"
        let downloadURLString = "\(backendBaseURL)/api/audiobooks/download/\(taskId)"
        
        guard let downloadURL = URL(string: downloadURLString) else {
            DispatchQueue.main.async {
                self.showError(message: "Invalid download URL")
            }
            return
        }
        
        var request = URLRequest(url: downloadURL)
        request.setValue("Bearer resonance-audiobook-2025", forHTTPHeaderField: "Authorization")
        request.timeoutInterval = 120
        
        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            guard let self = self else { return }
            
            if let error = error {
                DispatchQueue.main.async {
                    self.showError(message: "Failed to download audiobook: \(error.localizedDescription)")
                }
                return
            }
            
            guard let data = data, !data.isEmpty else {
                DispatchQueue.main.async {
                    self.showError(message: "No audio data received")
                }
                return
            }
            
            
            // Save audiobook file
            let fileManager = FileManager.default
            let documentsURL = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
            let audioDirectory = documentsURL.appendingPathComponent("Audio", isDirectory: true)
            
            do {
                if !fileManager.fileExists(atPath: audioDirectory.path) {
                    try fileManager.createDirectory(at: audioDirectory, withIntermediateDirectories: true)
                }
                
                let fileName = "audiobook_\(book.id.uuidString).wav"
                let audioFileURL = audioDirectory.appendingPathComponent(fileName)
                try data.write(to: audioFileURL)
                
                var updatedBook = book
                updatedBook.status = .ready
                updatedBook.audiobookPath = "Audio/\(fileName)"
                updatedBook.updatedAt = Date()
                
                DispatchQueue.main.async {
                    let success = AuthorDataModel.shared.updateBook(updatedBook, for: authorId)
                    if success {
                        NotificationCenter.default.post(name: .bookStatusChanged, object: nil)
                        self.loadBooks()
                        self.showSuccess(message: "Audiobook for '\(book.title)' is ready! You can now publish it from the 'Ready' tab.")
                    }
                }
            } catch {
                DispatchQueue.main.async {
                    self.showError(message: "Failed to save audiobook")
                }
            }
        }.resume()
    }

    private func updateBookFromCompletedChapters(book: Book, chapters: [[String: Any]]) {
        guard let authorId = author?.id else { return }

        var updatedBook = book
        for chapterData in chapters {
            guard let order = chapterData["order"] as? Int,
                  let title = chapterData["title"] as? String,
                  let audioUrl = chapterData["audioUrl"] as? String else {
                continue
            }

            let duration = chapterData["duration"] as? Double ?? 0.0

            if let index = updatedBook.chapters.firstIndex(where: { $0.order == order }) {
                updatedBook.chapters[index].audioFileURL = audioUrl
                updatedBook.chapters[index].duration = duration
            } else {
                var newChapter = AuthorChapter(bookId: updatedBook.id, title: title, order: order)
                newChapter.audioFileURL = audioUrl
                newChapter.duration = duration
                updatedBook.chapters.append(newChapter)
            }
        }

        updatedBook.chapters.sort { $0.order < $1.order }
        updatedBook.status = .ready
        updatedBook.processingJobId = nil
        updatedBook.updatedAt = Date()

        let success = AuthorDataModel.shared.updateBook(updatedBook, for: authorId)
        if success {
            NotificationCenter.default.post(name: .bookStatusChanged, object: nil)
            NotificationCenter.default.post(name: NSNotification.Name("BookStatusChanged"), object: nil)
            loadBooks()
            showSuccess(message: "Audiobook for '\(book.title)' is ready! You can now publish it from the 'Ready' tab.")
        }
    }
    
    private func updateBookStatus(_ book: Book, to status: AuthorBookStatus) {
        guard let authorId = author?.id else { return }
        var updatedBook = book
        updatedBook.status = status
        updatedBook.updatedAt = Date()
        _ = AuthorDataModel.shared.updateBook(updatedBook, for: authorId)
        loadBooks()
    }
    
    private func showSuccess(message: String) {
        let alert = UIAlertController(title: "Success", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
    
    private func showError(message: String) {
        let alert = UIAlertController(title: "Error", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}
