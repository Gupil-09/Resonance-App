import UIKit

class MyBooksTableViewController: UITableViewController {

    // MARK: - Properties
    private var userId: UUID?  // Store user ID, not author ID

    private var publishedCount = 0
    private var totalListeners = 0
    private var totalPlays = 0
    private var canonicalListenerTotal: Int?

    //  Books to show in section 1
    private var books: [Book] = []
    private var publishingBookIds: Set<UUID> = []
    private var refreshTask: Task<Void, Never>?
    private var renderedUserId: UUID?
    private var activeLoadToken: UUID?
    private var publishedCoverURLByBookId: [UUID: String] = [:]

    private var selectedBook: Book?

    private func resolvedCurrentUser() -> User? {
        if let supabaseUser = UserDataModelSupabase.shared.cachedCurrentUser {
            return supabaseUser
        }
        return UserDataModel.shared.getCurrentUser()
    }

    private func resolvedSessionUser(fallback user: User) async -> User {
        guard let authUserId = await SupabaseAuthService.shared.getCurrentAuthUserId(),
              let sessionUser = try? await SupabaseDataService.shared.getUser(byAuthId: authUserId) else {
            return user
        }

        if sessionUser.id != user.id {
            UserDataModelSupabase.shared.setCurrentUser(sessionUser)
        }

        return sessionUser
    }

    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        if #available(iOS 15.0, *) {
            tableView.sectionHeaderTopPadding = 0
        }
        tableView.sectionHeaderHeight = .leastNormalMagnitude
        tableView.sectionFooterHeight = .leastNormalMagnitude
        loadAuthorData()

        // Refresh list when any book status changes (ready/published)
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleBookStatusChanged),
            name: .bookStatusChanged,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleBookStatusChanged),
            name: NSNotification.Name("BookStatusChanged"),
            object: nil
        )
        // Refresh when book progress updates (for processing books)
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleBookProgressUpdated),
            name: .bookProgressUpdated,
            object: nil
        )
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        loadAuthorData()
    }

    deinit {
        refreshTask?.cancel()
        NotificationCenter.default.removeObserver(self)
    }

    private func clearVisibleState() {
        books = []
        publishedCount = 0
        totalListeners = 0
        totalPlays = 0
        canonicalListenerTotal = nil
        publishedCoverURLByBookId = [:]
        userId = nil
        renderedUserId = nil
        tableView.reloadData()
    }

    // MARK: - Data Loading
//    private func loadAuthorData() {
//
//        guard
//            let user = UserDataModel.shared.getCurrentUser(),
//            let author = AuthorDataModel.shared.getAuthor(for: user.id)
//        else {
//            return
//        }
//
//        authorId = author.id
//
//        //  Published books (for stats)
//        let publishedBooks = author.books.filter {
//            $0.status == .published
//        }
//
//        publishedCount = publishedBooks.count
//        totalListeners = publishedBooks.reduce(0) { $0 + $1.totalListeners }
//        totalPlays = publishedBooks.reduce(0) { $0 + $1.totalPlays }
//
//        //  ONLY Published + Processing books for list
//        books = author.books.filter {
//            $0.status == .published || $0.status == .processing
//        }
//
//        tableView.reloadData()
//    }

    
    private func loadAuthorData() {
        guard let user = resolvedCurrentUser() else {
            activeLoadToken = nil
            clearVisibleState()
            return
        }

        // Keep current UI visible while refresh runs; only clear when account changes.
        if let renderedUserId, renderedUserId != user.id {
            clearVisibleState()
        } else {
            loadAuthorDataFromLocal(for: user)
        }
        let loadToken = UUID()
        activeLoadToken = loadToken

        //  SYNC BOOKS FROM SUPABASE BACKEND
        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            guard let self else { return }
            do {
                if Task.isCancelled { return }
                let resolvedUser = await self.resolvedSessionUser(fallback: user)
                if Task.isCancelled { return }
                let resolvedLocalAuthor = AuthorDataModel.shared.getAuthor(for: resolvedUser.id)
                let supabaseAuthor = try await AuthorDataModelSupabase.shared.resolveBestAuthorMatch(
                    for: resolvedUser,
                    localAuthor: resolvedLocalAuthor,
                    allowCreate: false
                )
                guard let supabaseAuthor else {
                    await MainActor.run {
                        guard self.activeLoadToken == loadToken else { return }
                        if self.resolvedCurrentUser()?.id == user.id {
                            self.loadAuthorDataFromLocal(for: resolvedUser)
                        }
                    }
                    return
                }

                AuthorDataModel.shared.replaceLocalAuthor(for: resolvedUser.id, with: supabaseAuthor)
                let syncedAuthor = AuthorDataModel.shared.getAuthor(for: resolvedUser.id) ?? supabaseAuthor
                guard syncedAuthor.userId == resolvedUser.id else {
                    await MainActor.run {
                        guard self.activeLoadToken == loadToken else { return }
                        self.loadAuthorDataFromLocal(for: resolvedUser)
                    }
                    return
                }

                let supabaseBooks = try await AuthorDataModelSupabase.shared.getAllBooks(for: syncedAuthor.id)
                let strictlyOwnedBooks = supabaseBooks.filter { $0.authorId == syncedAuthor.id }
                let liveListenerTotal = try? await AuthorDataModelSupabase.shared.getAuthorPublishedBookListenersTotal(authorId: syncedAuthor.id)
                let publishedRows = (try? await SupabaseDataService.shared.getPublishedBooks(byAuthorId: syncedAuthor.id)) ?? []
                var publishedCoverMap: [UUID: String] = [:]
                for row in publishedRows {
                    let cover = row.coverImageURL?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    guard !cover.isEmpty else { continue }
                    publishedCoverMap[row.bookId] = cover
                }
                let verificationRequests = (try? await SupabaseDataService.shared
                    .getVerificationRequests(forAuthorId: syncedAuthor.id)) ?? []
                let reconciledSupabaseBooks = self.reconcileBooksWithVerificationState(
                    strictlyOwnedBooks,
                    verificationRequests: verificationRequests
                )
                if reconciledSupabaseBooks != strictlyOwnedBooks {
                }
                AuthorDataModel.shared.replaceRemoteBooks(reconciledSupabaseBooks, for: syncedAuthor.id)
                
                // Reload UI on main thread after sync
                await MainActor.run {
                    guard self.activeLoadToken == loadToken else { return }
                    guard self.resolvedCurrentUser()?.id == resolvedUser.id else {
                        self.clearVisibleState()
                        return
                    }
                    if let liveListenerTotal {
                        self.canonicalListenerTotal = liveListenerTotal
                    }
                    self.publishedCoverURLByBookId = publishedCoverMap
                    self.loadAuthorDataFromLocal(for: resolvedUser)
                }
            } catch {
                await MainActor.run {
                    guard self.activeLoadToken == loadToken else { return }
                    if self.resolvedCurrentUser()?.id == user.id {
                        self.loadAuthorDataFromLocal(for: user)
                    }
                }
            }
        }
    }
    
    private func loadAuthorDataFromLocal(for resolvedUser: User? = nil) {
        guard let user = resolvedUser ?? resolvedCurrentUser() else {
            clearVisibleState()
            return
        }

        guard let author = AuthorDataModel.shared.getAuthor(for: user.id) else {
            clearVisibleState()
            return
        }

        guard author.userId == user.id else {
            clearVisibleState()
            return
        }
        let ownedBooks = author.books.filter { $0.authorId == author.id }
        if ownedBooks.count != author.books.count {
        }
        let hydratedOwnedBooks = ownedBooks.map(bookWithResolvedCover(_:))


        userId = user.id  // Store user ID for later lookups
        renderedUserId = user.id

        let publishedBooks = hydratedOwnedBooks.filter { $0.status == .published }
        
        // Calculate stats from published books
        publishedCount = publishedBooks.count
        let fallbackListenerTotal = publishedBooks.reduce(0) { $0 + $1.totalListeners }
        totalListeners = canonicalListenerTotal ?? fallbackListenerTotal
        totalPlays = publishedBooks.reduce(0) { $0 + $1.totalPlays }

        let visibleBooks = hydratedOwnedBooks.filter {
            $0.status == .published || $0.status == .processing || $0.status == .ready
        }
        books = sortBooksForDisplay(visibleBooks)


        tableView.reloadData()
    }

    private func bookWithResolvedCover(_ book: Book) -> Book {
        var resolvedBook = book
        let currentCover = resolvedBook.coverImageURL?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let isCurrentCoverRemote: Bool = {
            guard let url = URL(string: currentCover),
                  let scheme = url.scheme?.lowercased() else { return false }
            return scheme == "http" || scheme == "https"
        }()

        if !isCurrentCoverRemote,
           let publishedCover = publishedCoverURLByBookId[resolvedBook.id],
           !publishedCover.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            resolvedBook.coverImageURL = publishedCover
            return resolvedBook
        }

        return resolvedBook
    }

    private func sortBooksForDisplay(_ books: [Book]) -> [Book] {
        func statusRank(_ status: AuthorBookStatus) -> Int {
            switch status {
            case .processing: return 0
            case .ready: return 1
            case .published: return 2
            default: return 3
            }
        }

        return books.sorted { lhs, rhs in
            let lhsRank = statusRank(lhs.status)
            let rhsRank = statusRank(rhs.status)
            if lhsRank != rhsRank {
                return lhsRank < rhsRank
            }

            if lhs.updatedAt != rhs.updatedAt {
                return lhs.updatedAt > rhs.updatedAt
            }

            if lhs.createdAt != rhs.createdAt {
                return lhs.createdAt > rhs.createdAt
            }

            return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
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

                if normalizedStatus == "rejected" {
                    updatedBook.status = .rejected
                    updatedBook.verificationId = matchedRequest.id
                } else {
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
        let lowered = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !lowered.isEmpty else { return "" }

        let scalars = lowered.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }
        return String(String.UnicodeScalarView(scalars))
    }

    private func resolveBestVerificationRequest(
        matchedByBook: SupabaseDataService.SupabaseVerificationRequest?,
        matchedByVerification: SupabaseDataService.SupabaseVerificationRequest?,
        matchedByTitle: SupabaseDataService.SupabaseVerificationRequest?,
        shouldUseTitleFallback: Bool
    ) -> SupabaseDataService.SupabaseVerificationRequest? {
        if let matchedByBook {
            return matchedByBook
        }

        if let matchedByVerification,
           shouldUseTitleFallback,
           let matchedByTitle,
           isVerificationPending(normalizedVerificationStatus(matchedByVerification.verificationStatus)),
           isVerificationResolved(normalizedVerificationStatus(matchedByTitle.verificationStatus)) {
            return matchedByTitle
        }

        if let matchedByVerification {
            return matchedByVerification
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

    override func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        return section == 1 ? 8 : .leastNormalMagnitude
    }

    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        let view = UIView()
        view.backgroundColor = .clear
        return view
    }

    override func tableView(_ tableView: UITableView, heightForFooterInSection section: Int) -> CGFloat {
        return .leastNormalMagnitude
    }

    override func tableView(_ tableView: UITableView, viewForFooterInSection section: Int) -> UIView? {
        let view = UIView()
        view.backgroundColor = .clear
        return view
    }

    @objc private func handleBookStatusChanged() {
        loadAuthorData()
    }
    
    @objc private func handleBookProgressUpdated(_ notification: Notification) {
        // Reload visible cells to show updated progress
        if let visibleIndexPaths = tableView.indexPathsForVisibleRows {
            tableView.reloadRows(at: visibleIndexPaths, with: .none)
        }
    }

    // MARK: - TableView DataSource

    override func numberOfSections(in tableView: UITableView) -> Int {
        return 2
    }

    override func tableView(
        _ tableView: UITableView,
        numberOfRowsInSection section: Int
    ) -> Int {

        if section == 0 {
            return 1   // Stats cell
        }

        return books.count   // Books list
    }

    override func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {

        // SECTION 0 → Stats
        if indexPath.section == 0 {
            let cell = tableView.dequeueReusableCell(
                withIdentifier: "StatsCell",
                for: indexPath
            ) as! MyBooksStatsCell

            cell.configure(
                published: publishedCount,
                listeners: totalListeners,
                plays: totalPlays
            )

            return cell
        }

        // SECTION 1 → Books
        let cell = tableView.dequeueReusableCell(
            withIdentifier: "BookCell",
            for: indexPath
        ) as! MyBookCell

        let book = books[indexPath.row]
        cell.configure(with: book)
        cell.delegate = self

        return cell
    }

    // MARK: - Row Heights
    override func tableView(
        _ tableView: UITableView,
        heightForRowAt indexPath: IndexPath
    ) -> CGFloat {

        if indexPath.section == 0 {
            return 180   // Stats cell height
        }

        return 140      // Keep storyboard-compatible fixed height for stable layout.
    }
    
    // MARK: - TableView Delegate
    override func tableView(
        _ tableView: UITableView,
        didSelectRowAt indexPath: IndexPath
    ) {
        guard indexPath.section == 1 else { return }

        let book = books[indexPath.row]
        selectedBook = book
        
        // Show action sheet: Edit or Play
        showBookActions(for: book)
    }
    
    private func showBookActions(for book: Book) {
        let alert = UIAlertController(title: book.title, message: "Choose an action", preferredStyle: .actionSheet)
        
        // Edit option
        alert.addAction(UIAlertAction(title: "Edit Book Details", style: .default) { [weak self] _ in
            self?.editBook(book)
        })
        
        // Play option
        alert.addAction(UIAlertAction(title: "Play Audiobook", style: .default) { [weak self] _ in
            self?.openNowPlayingViewController(with: book)
        })
        
        // Publish option (only for Ready books that aren't published yet)
        if book.status == .ready {
            alert.addAction(UIAlertAction(title: "Publish to Listeners", style: .default) { [weak self] _ in
                self?.confirmPublishAudiobook(book: book)
            })
        }
        
//        // View details option
//        alert.addAction(UIAlertAction(title: "View Details", style: .default) { [weak self] _ in
//            self?.performSegue(withIdentifier: "ShowBookDetail", sender: book)
//        })
//        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        if let popover = alert.popoverPresentationController {
            if let cell = tableView.cellForRow(at: tableView.indexPathForSelectedRow ?? IndexPath(row: 0, section: 1)) {
                popover.sourceView = cell
                popover.sourceRect = cell.bounds
            }
        }
        
        present(alert, animated: true)
    }
    
    private func confirmPublishAudiobook(book: Book) {
        let confirmAlert = UIAlertController(
            title: "Publish to Listeners?",
            message: "Are you sure you want to publish '\(book.title)' to all listeners? This will make your audiobook available to everyone.",
            preferredStyle: .alert
        )
        
        confirmAlert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        confirmAlert.addAction(UIAlertAction(title: "Publish", style: .default) { [weak self] _ in
            self?.publishAudiobook(book: book)
        })
        
        present(confirmAlert, animated: true)
    }
    
    private func publishAudiobook(book: Book) {
        guard let userId = userId,
              let author = AuthorDataModel.shared.getAuthor(for: userId) else {
            showAlert(message: "Could not find author profile. Please try again.")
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
                        self.loadAuthorData()
                        self.showAlert(message: "Your audiobook '\(book.title)' has been published successfully and is now available to all listeners!")
                    } else {
                        self.showAlert(message: "Publishing failed. Please ensure your audiobook is ready and try again.")
                    }
                }
            } catch {
                await MainActor.run {
                    guard let self else { return }
                    self.publishingBookIds.remove(book.id)
                    self.showAlert(message: "Publishing failed. \(error.localizedDescription)")
                }
            }
        }
    }
    
    private func editBook(_ book: Book) {
        guard let userId = userId,
              let author = AuthorDataModel.shared.getAuthor(for: userId) else {
            return
        }
        
        // Check if BookEditViewController exists in storyboard
        let storyboard = UIStoryboard(name: "Draft", bundle: nil)
        guard let editVC = storyboard.instantiateViewController(withIdentifier: "BookEditViewController") as? BookEditViewController else {
            // Fallback: Show simple edit alert
            showSimpleEditAlert(for: book)
            return
        }
        
        editVC.book = book
        editVC.author = author
        editVC.onBookUpdated = { [weak self] updatedBook in
            self?.loadAuthorData() // Reload to show changes
        }
        
        // Present as modal sheet
        editVC.modalPresentationStyle = .pageSheet
        if let sheet = editVC.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
        }
        
        present(editVC, animated: true)
    }
    
    private func showSimpleEditAlert(for book: Book) {
        guard let userId = userId,
              let author = AuthorDataModel.shared.getAuthor(for: userId) else {
            return
        }
        
        let alert = UIAlertController(
            title: "Edit Book",
            message: "Quick edit for: \(book.title)",
            preferredStyle: .alert
        )
        
        alert.addTextField { textField in
            textField.placeholder = "Title"
            textField.text = book.title
        }
        
        alert.addTextField { textField in
            textField.placeholder = "Description"
            textField.text = book.description
        }
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Save", style: .default) { [weak self] _ in
            guard let newTitle = alert.textFields?[0].text, !newTitle.isEmpty,
                  let newDescription = alert.textFields?[1].text else {
                return
            }
            
            var updatedBook = book
            updatedBook.title = newTitle
            updatedBook.description = newDescription
            updatedBook.updatedAt = Date()
            
            let success = AuthorDataModel.shared.updateBook(updatedBook, for: author.id)
            if success {
                self?.loadAuthorData()
            } else {
            }
        })
        
        present(alert, animated: true)
    }
    
    private func openNowPlayingViewController(with book: Book) {
        guard let userId = userId,
              let author = AuthorDataModel.shared.getAuthor(for: userId) else {
            return
        }
        guard book.authorId == author.id else {
            showAlert(message: "You can only open books that belong to your account.")
            return
        }

        let publicDisplayName = author.listenerDisplayName
        
        let catalogAudiobook = ListenerDataModel.shared.getAudiobook(by: book.id)
        
        // Convert AuthorGenre to ListenerGenre
        let listenerGenre = listenerGenre(from: book.genre)
        
        // Calculate actual duration from chapters or use audiobook duration
        let actualDuration: TimeInterval
        if let audiobookDuration = book.audiobook?.totalDuration, audiobookDuration > 0 {
            actualDuration = audiobookDuration
        } else if !book.chapters.isEmpty {
            // Calculate from chapters
            actualDuration = book.chapters.reduce(0) { $0 + $1.duration }
        } else {
            // Fallback for books without chapters/audiobook data
            actualDuration = 1860 // 31 minutes default
        }
        
        // Check if this book already exists in listener library to preserve progress
        var listenerAudiobook: ListenerAudiobook
        if let existingLibraryItem = ListenerDataModel.shared.getLibraryItemByBookId(bookId: book.id) {
            // Reuse existing audiobook to preserve ID and progress
            listenerAudiobook = existingLibraryItem.audiobook
            
            // Update properties in case they changed
            listenerAudiobook.title = book.title
            listenerAudiobook.authorName = publicDisplayName
            listenerAudiobook.duration = actualDuration
            listenerAudiobook.description = book.description
            listenerAudiobook.coverImageURL = book.coverImageURL ?? book.coverImagePath ?? catalogAudiobook?.coverImageURL
            listenerAudiobook.audioFileURL = book.audiobookPath ?? catalogAudiobook?.audioFileURL
            listenerAudiobook.rating = book.averageRating
            listenerAudiobook.genre = listenerGenre
        } else {
            // Create new ListenerAudiobook with proper initializer
            listenerAudiobook = ListenerAudiobook(
                bookId: book.id,
                title: book.title,
                authorName: publicDisplayName,
                authorId: author.id,
                genre: listenerGenre,
                duration: actualDuration,
                description: book.description
            )
            
            // Set additional properties for new audiobook
            listenerAudiobook.coverImageURL = book.coverImageURL ?? book.coverImagePath ?? catalogAudiobook?.coverImageURL
            listenerAudiobook.audioFileURL = book.audiobookPath ?? catalogAudiobook?.audioFileURL
            listenerAudiobook.rating = book.averageRating
        }
        
        // Author chapter URLs are the source of truth for author-side "Listen".
        // Fill only missing URLs from catalog snapshot when available.
        let authorChapters: [ListenerChapter] = book.chapters.enumerated().map { index, chapter in
            ListenerChapter(
                title: chapter.title,
                duration: chapter.duration,
                order: index,
                startTime: chapterStartTime(for: book.chapters, upTo: index),
                audioUrl: chapter.audioFileURL
            )
        }

        if let catalogAudiobook, !catalogAudiobook.chapters.isEmpty, !authorChapters.isEmpty {
            let catalogByOrder = Dictionary(uniqueKeysWithValues: catalogAudiobook.chapters.map { ($0.order, $0) })
            listenerAudiobook.chapters = authorChapters.map { chapter in
                var mergedChapter = chapter
                if (mergedChapter.audioUrl ?? "").isEmpty,
                   let fallbackUrl = catalogByOrder[chapter.order]?.audioUrl,
                   !fallbackUrl.isEmpty {
                    mergedChapter.audioUrl = fallbackUrl
                }
                return mergedChapter
            }
        } else if !authorChapters.isEmpty {
            listenerAudiobook.chapters = authorChapters
        } else if let catalogAudiobook, !catalogAudiobook.chapters.isEmpty {
            listenerAudiobook.chapters = catalogAudiobook.chapters
        } else {
            listenerAudiobook.chapters = []
        }
        
        // Fallback: some books (e.g., imported legacy audio) have a single audio file but no chapters
        if listenerAudiobook.chapters.isEmpty, let legacyPath = book.audiobookPath, !legacyPath.isEmpty {
            let fallbackDuration = actualDuration > 0 ? actualDuration : 1860 // default 31 min if unknown
            listenerAudiobook.chapters = [
                ListenerChapter(
                    title: "Full Audiobook",
                    duration: fallbackDuration,
                    order: 0,
                    startTime: 0,
                    audioUrl: nil
                )
            ]
            // Preserve the legacy single-file path for AudioPlayerManager's legacy fallback
            listenerAudiobook.audioFileURL = legacyPath
        }
        
        // Check if audiobook has chapters
        if listenerAudiobook.chapters.isEmpty {
            let alert = UIAlertController(
                title: "No Audio Available",
                message: book.status == .processing 
                    ? "This audiobook is still being generated. Please wait for the generation to complete."
                    : "This audiobook has no chapters. Please ensure the audiobook generation completed successfully.",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            present(alert, animated: true)
            return
        }

        let authorNavigationQueue = buildAuthorNavigationQueue(for: author, current: listenerAudiobook)
        presentNowPlaying(with: listenerAudiobook, navigationQueue: authorNavigationQueue)
    }

    private func presentNowPlaying(with audiobook: ListenerAudiobook, navigationQueue: [ListenerAudiobook]) {
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        guard let nowPlayingVC = storyboard.instantiateViewController(withIdentifier: "NowPlayingViewController") as? NowPlayingViewController else {
            return
        }

        nowPlayingVC.audiobook = audiobook
        nowPlayingVC.experienceMode = .pureNarration
        nowPlayingVC.navigationQueue = navigationQueue
        nowPlayingVC.restrictNavigationToQueue = true
        nowPlayingVC.modalPresentationStyle = .fullScreen

        // Avoid "already presenting" conflicts: dismiss alert first if needed.
        let presenter = tabBarController ?? self
        if let presented = presenter.presentedViewController {
            if let alert = presented as? UIAlertController {
                alert.dismiss(animated: false) { [weak presenter] in
                    presenter?.present(nowPlayingVC, animated: true)
                }
                return
            }

            if presented is NowPlayingViewController {
                return
            }

            presented.present(nowPlayingVC, animated: true)
            return
        }

        presenter.present(nowPlayingVC, animated: true)
    }

    private func buildAuthorNavigationQueue(for author: Author, current: ListenerAudiobook) -> [ListenerAudiobook] {
        let ownedVisibleBooks = books.filter { $0.authorId == author.id }
        var queue = ownedVisibleBooks.compactMap { candidateBook -> ListenerAudiobook? in
            if candidateBook.id == current.bookId || candidateBook.id == current.id {
                return current
            }
            return listenerAudiobookForNavigation(from: candidateBook, author: author)
        }

        if !queue.contains(where: { $0.bookId == current.bookId }) {
            queue.insert(current, at: 0)
        }

        var seenBookIds = Set<UUID>()
        return queue.filter { candidate in
            let normalized = candidate.normalizedForBookId()
            if seenBookIds.contains(normalized.bookId) {
                return false
            }
            seenBookIds.insert(normalized.bookId)
            return true
        }
    }

    private func listenerAudiobookForNavigation(from book: Book, author: Author) -> ListenerAudiobook? {
        guard book.authorId == author.id else { return nil }

        let catalogAudiobook = ListenerDataModel.shared.getAudiobook(by: book.id)
        let chapterDuration = book.chapters.reduce(0.0) { $0 + max(0, $1.duration) }
        let audiobookDuration = max(0, book.audiobook?.totalDuration ?? 0)
        let resolvedDuration = max(chapterDuration, audiobookDuration)
        let displayDuration = resolvedDuration > 0 ? resolvedDuration : 1860

        var audiobook = ListenerAudiobook(
            bookId: book.id,
            title: book.title,
            authorName: author.listenerDisplayName,
            authorId: author.id,
            genre: listenerGenre(from: book.genre),
            duration: displayDuration,
            description: book.description
        )

        audiobook.coverImageURL = book.coverImageURL ?? book.coverImagePath ?? catalogAudiobook?.coverImageURL
        audiobook.audioFileURL = book.audiobookPath ?? catalogAudiobook?.audioFileURL
        audiobook.rating = book.averageRating

        let orderedAuthorChapters = book.chapters.sorted { $0.order < $1.order }
        let authorChapters: [ListenerChapter] = orderedAuthorChapters.enumerated().map { index, chapter in
            ListenerChapter(
                title: chapter.title,
                duration: max(0, chapter.duration),
                order: index,
                startTime: chapterStartTime(for: orderedAuthorChapters, upTo: index),
                audioUrl: chapter.audioFileURL
            )
        }

        if let catalogAudiobook, !catalogAudiobook.chapters.isEmpty, !authorChapters.isEmpty {
            let catalogByOrder = Dictionary(uniqueKeysWithValues: catalogAudiobook.chapters.map { ($0.order, $0) })
            audiobook.chapters = authorChapters.map { chapter in
                var merged = chapter
                if (merged.audioUrl ?? "").isEmpty,
                   let fallbackURL = catalogByOrder[chapter.order]?.audioUrl,
                   !fallbackURL.isEmpty {
                    merged.audioUrl = fallbackURL
                }
                return merged
            }
        } else if !authorChapters.isEmpty {
            audiobook.chapters = authorChapters
        } else if let catalogAudiobook, !catalogAudiobook.chapters.isEmpty {
            audiobook.chapters = catalogAudiobook.chapters
        } else {
            audiobook.chapters = []
        }

        if audiobook.chapters.isEmpty,
           let legacyPath = book.audiobookPath,
           !legacyPath.isEmpty {
            audiobook.chapters = [
                ListenerChapter(
                    title: "Full Audiobook",
                    duration: displayDuration,
                    order: 0,
                    startTime: 0,
                    audioUrl: nil
                )
            ]
            audiobook.audioFileURL = legacyPath
        }

        return audiobook.chapters.isEmpty ? nil : audiobook
    }

    private func listenerGenre(from authorGenre: AuthorGenre) -> ListenerGenre {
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
    
    // Compute cumulative start time up to a chapter index
    private func chapterStartTime(for chapters: [AuthorChapter], upTo index: Int) -> TimeInterval {
        guard index > 0 else { return 0 }
        let prefix = chapters.prefix(index)
        return prefix.reduce(0) { $0 + $1.duration }
    }

//    override func prepare(
//        for segue: UIStoryboardSegue,
//        sender: Any?
//    ) {
//        if segue.identifier == "ShowBookDetail",
//           let destination = segue.destination as? BookDetailTableViewController {
//
//            destination.book = selectedBook
//        }
//    }
    
    // MARK: - Swipe to Delete
    
    override func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        guard editingStyle == .delete, indexPath.section == 1 else { return }
        
        let bookToDelete = books[indexPath.row]
        
        // Show confirmation alert with listener count
        let listenerInfo = bookToDelete.totalListeners > 0 
            ? "\n\n This book has \(bookToDelete.totalListeners) listeners. Deleting will remove it from their libraries." 
            : ""
        
        let alert = UIAlertController(
            title: "Delete Published Book?",
            message: "Are you sure you want to delete '\(bookToDelete.title)'?\(listenerInfo)\n\nThis action cannot be undone.",
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Delete", style: .destructive) { [weak self] _ in
            self?.deleteBook(at: indexPath)
        })
        
        present(alert, animated: true)
    }
    
    private func deleteBook(at indexPath: IndexPath) {
        guard let userId = userId,
              let author = AuthorDataModel.shared.getAuthor(for: userId) else {
            return
        }
        
        let bookToDelete = books[indexPath.row]
        

        Task { [weak self] in
            guard let self else { return }

            do {
                try await AuthorDataModel.shared.deleteBookEverywhere(bookToDelete.id, from: author.id)

                await MainActor.run {
                    if bookToDelete.status == .published {
                        AudiobookPublishingService.shared.deleteAudiobook(bookId: bookToDelete.id)
                    }

                    self.deleteBookFiles(for: bookToDelete)
                    self.loadAuthorData()
                }
            } catch {
                await MainActor.run {
                    self.showAlert(message: "Failed to delete '\(bookToDelete.title)' from server. \(error.localizedDescription)")
                }
            }
        }
    }
    
    private func deleteBookFiles(for book: Book) {
        let fileManager = FileManager.default
        let documentsURL = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        
        // Delete cover image
        if let coverPath = book.coverImagePath, !coverPath.isEmpty {
            let coverURL = documentsURL.appendingPathComponent(coverPath)
            try? fileManager.removeItem(at: coverURL)
        }
        
        // Delete manuscript
        if let manuscriptPath = book.manuscriptPath, !manuscriptPath.isEmpty {
            let manuscriptURL = documentsURL.appendingPathComponent(manuscriptPath)
            try? fileManager.removeItem(at: manuscriptURL)
        }
        
        // Delete audiobook
        if let audiobookPath = book.audiobookPath, !audiobookPath.isEmpty {
            let audiobookURL = documentsURL.appendingPathComponent(audiobookPath)
            try? fileManager.removeItem(at: audiobookURL)
        }
        
        // Delete chapter audio files from Supabase
        deleteChapterFilesFromSupabase(for: book)
    }
    
    private func deleteChapterFilesFromSupabase(for book: Book) {
        // Filter chapters that have Supabase URLs
        let supabaseChapters = book.chapters.filter { chapter in
            guard let urlString = chapter.audioFileURL,
                  urlString.contains("supabase.co/storage") else {
                return false
            }
            return true
        }
        
        guard !supabaseChapters.isEmpty else {
            return
        }
       
        
        Task {
            do {
                // Extract bucket and paths from URLs
                // URL format: https://xyz.supabase.co/storage/v1/object/public/{bucket}/{path}
                var pathsByBucket: [String: [String]] = [:]
                
                for chapter in supabaseChapters {
                    guard let urlString = chapter.audioFileURL,
                          let url = URL(string: urlString) else { continue }
                    
                    // Parse: /storage/v1/object/public/audiobook-chapters/BOOK_ID/ch-001.m4a
                    let pathComponents = url.pathComponents
                    
                    // Find "public" index
                    guard let publicIndex = pathComponents.firstIndex(of: "public"),
                          publicIndex + 2 < pathComponents.count else {
                        continue
                    }
                    
                    let bucket = pathComponents[publicIndex + 1]
                    let filePath = pathComponents[(publicIndex + 2)...].joined(separator: "/")
                    
                    pathsByBucket[bucket, default: []].append(filePath)
                }
                
                // Delete files from each bucket
                for (bucket, paths) in pathsByBucket {
                    try await SupabaseManager.shared.deleteFiles(bucket: bucket, paths: paths)
                }
                
            } catch {
            }
        }
    }
    
    private func showAlert(message: String) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}

// MARK: - MyBookCellDelegate
extension MyBooksTableViewController: MyBookCellDelegate {
    func myBookCell(_ cell: MyBookCell, didTapPlayFor book: Book) {
        openNowPlayingViewController(with: book)
    }
}
