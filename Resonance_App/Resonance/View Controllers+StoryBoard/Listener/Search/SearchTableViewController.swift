import UIKit

class SearchTableViewController: UITableViewController {

    // MARK: - Properties
    private var allBooks: [ListenerAudiobook] = []
    private var displayedBooks: [ListenerAudiobook] = []
    private var categories: [ListenerGenre] = ListenerGenre.allCases
    private var isSearching = false
    private let supabaseModel = ListenerDataModelSupabase.shared
    private let loadStateView = BackendLoadStateView()

    @IBOutlet private weak var searchBar: UISearchBar?

    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.title = "Search"
        tableView.keyboardDismissMode = .onDrag
        setupSearchBar()
        setupRefreshControl()
        loadData()
        loadStateView.install(in: view)
        syncCatalog(showOverlay: allBooks.isEmpty, forceRefresh: false)
    }

    private func setupRefreshControl() {
        let refresh = UIRefreshControl()
        refresh.tintColor = UIColor(red: 0.035, green: 0.663, blue: 0.635, alpha: 1.0)
        refresh.addTarget(self, action: #selector(handleRefresh), for: .valueChanged)
        self.refreshControl = refresh
    }

    @objc private func handleRefresh() {
        syncCatalog(showOverlay: false, forceRefresh: true)
    }

    private func setupSearchBar() {
        searchBar?.delegate = self
        searchBar?.tintColor = UIColor(red: 0.035, green: 0.663, blue: 0.635, alpha: 1.0)
        searchBar?.searchTextField.textColor = .white
        searchBar?.searchTextField.leftView?.tintColor = .lightGray
        searchBar?.showsCancelButton = false
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        searchBar?.showsCancelButton = false
        syncCatalog(showOverlay: allBooks.isEmpty, forceRefresh: false)
    }

    private func syncCatalog(showOverlay: Bool, forceRefresh: Bool) {
        if showOverlay {
            loadStateView.showLoading(message: "Loading books...")
        }

        Task {
            var didFail = false
            do {
                _ = try await ListenerDataModelSupabase.shared.syncPublishedBooks(forceRefresh: forceRefresh)
            } catch {
                didFail = true
            }

            await MainActor.run {
                self.loadData()
                self.refreshControl?.endRefreshing()

                if didFail && self.allBooks.isEmpty {
                    self.loadStateView.showNetworkError(
                        message: "Network error. Please check your connection and retry."
                    ) { [weak self] in
                        self?.syncCatalog(showOverlay: true, forceRefresh: true)
                    }
                } else {
                    self.loadStateView.hide()
                }
            }
        }
    }

    private func loadData() {
        var mergedBooks = supabaseModel.cachedPublishedBooks.map { convertSupabaseToListenerAudiobook($0) }

        if mergedBooks.isEmpty {
            mergedBooks = ListenerDataModel.shared.getAllAudiobooks()
        }

        allBooks = dedupeBooksByBookId(mergedBooks).shuffled()
        displayedBooks = allBooks
        tableView.reloadData()
    }

    private func dedupeBooksByBookId(_ books: [ListenerAudiobook]) -> [ListenerAudiobook] {
        var seen = Set<UUID>()
        var output: [ListenerAudiobook] = []
        for book in books where seen.insert(book.bookId).inserted {
            output.append(book)
        }
        return output
    }

    private func convertSupabaseToListenerAudiobook(_ supabaseBook: SupabasePublishedBook) -> ListenerAudiobook {
        let chapters = supabaseBook.chapters.enumerated().map { index, ch in
            ListenerChapter(
                title: ch.title,
                duration: ch.duration,
                order: index,
                startTime: ch.startTime,
                audioUrl: ch.audioUrl,
                bucketName: ch.bucketName
            )
        }

        let resolvedGenre = resolveGenre(from: supabaseBook.genre)

        var audiobook = ListenerAudiobook(
            id: supabaseBook.bookId,
            bookId: supabaseBook.bookId,
            title: supabaseBook.title,
            authorName: supabaseBook.authorName,
            authorId: supabaseBook.authorId,
            genre: resolvedGenre,
            duration: supabaseBook.resolvedDuration,
            description: supabaseBook.bookDescription
        )

        audiobook.coverImageURL = supabaseBook.coverImageURL
        audiobook.audioFileURL = supabaseBook.audioFileURL
        audiobook.rating = supabaseBook.averageRating
        audiobook.reviewCount = supabaseBook.totalRatings
        audiobook.chapters = chapters
        audiobook.releaseDate = supabaseBook.publishedDate
        audiobook.isFeatured = supabaseBook.totalPlays > 1000
        audiobook.isNewRelease = Date().timeIntervalSince(supabaseBook.publishedDate) < 30 * 24 * 3600

        return audiobook
    }

    private func resolveGenre(from rawGenre: String) -> ListenerGenre {
        if let exact = ListenerGenre(rawValue: rawGenre) {
            return exact
        }

        let normalized = rawGenre
            .lowercased()
            .replacingOccurrences(of: "_", with: "-")
            .replacingOccurrences(of: " ", with: "-")

        if normalized.contains("self-help") { return .selfHelp }
        if normalized.contains("non-fiction") { return .nonFiction }
        if normalized.contains("sci-fi") || normalized.contains("science-fiction") { return .sciFi }
        if normalized.contains("bio") { return .biography }
        if normalized.contains("memoir") { return .memoir }
        if normalized.contains("mystery") { return .mystery }
        if normalized.contains("romance") { return .romance }
        if normalized.contains("thriller") { return .thriller }
        if normalized.contains("fantasy") { return .fantasy }
        if normalized.contains("philosophy") { return .philosophy }
        if normalized.contains("crime") { return .crime }
        if normalized.contains("adventure") { return .adventure }

        return .fiction
    }

    // MARK: - Table View Data Source
    override func numberOfSections(in tableView: UITableView) -> Int {
        1
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        if isSearching {
            return displayedBooks.isEmpty ? 1 : displayedBooks.count
        }
        return allBooks.count + 1
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if isSearching {
            if displayedBooks.isEmpty {
                let cell = UITableViewCell(style: .default, reuseIdentifier: "NoResultsCell")
                cell.textLabel?.text = "No results found"
                cell.textLabel?.textAlignment = .center
                cell.textLabel?.textColor = .systemGray
                cell.backgroundColor = .clear
                cell.selectionStyle = .none
                return cell
            }

            guard let cell = tableView.dequeueReusableCell(withIdentifier: "BookCell", for: indexPath) as? BookCell else {
                return UITableViewCell()
            }
            let book = displayedBooks[indexPath.row]
            cell.configure(with: book, durationFormatter: formatDuration)
            cell.onPlayTapped = { [weak self] in
                self?.navigateToNowPlaying(book)
            }
            return cell
        }

        if indexPath.row < allBooks.count {
            guard let cell = tableView.dequeueReusableCell(withIdentifier: "BookCell", for: indexPath) as? BookCell else {
                return UITableViewCell()
            }
            let book = allBooks[indexPath.row]
            cell.configure(with: book, durationFormatter: formatDuration)
            cell.onPlayTapped = { [weak self] in
                self?.navigateToNowPlaying(book)
            }
            return cell
        }

        guard let cell = tableView.dequeueReusableCell(withIdentifier: "CategoryGridCell", for: indexPath) as? CategoryGridCell else {
            return UITableViewCell()
        }
        cell.configure(with: categories)
        cell.onCategoryTap = { [weak self] genre in
            self?.navigateToGenreBrowse(genre)
        }
        return cell
    }

    override func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        if isSearching {
            return displayedBooks.isEmpty ? 200 : 140
        }
        return indexPath.row == allBooks.count ? 560 : 140
    }

    private func formatDuration(_ duration: TimeInterval) -> String {
        let safeDuration = duration.isFinite ? duration : 0
        let hours = Int(safeDuration) / 3600
        let minutes = (Int(safeDuration) % 3600) / 60
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        }
        return "\(minutes)m"
    }

    // MARK: - Table View Delegate
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)

        if isSearching {
            guard !displayedBooks.isEmpty else { return }
            navigateToDetail(displayedBooks[indexPath.row])
            return
        }

        if indexPath.row < allBooks.count {
            navigateToDetail(allBooks[indexPath.row])
        }
    }

    // MARK: - Navigation
    private func navigateToDetail(_ book: ListenerAudiobook) {
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        if let vc = storyboard.instantiateViewController(withIdentifier: "BookDetailViewController") as? BookDetailViewController {
            vc.audiobook = book
            navigationController?.pushViewController(vc, animated: true)
        }
    }

    private func navigateToNowPlaying(_ book: ListenerAudiobook) {
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        if let vc = storyboard.instantiateViewController(withIdentifier: "NowPlayingViewController") as? NowPlayingViewController {
            vc.audiobook = book
            vc.experienceMode = .pureNarration
            vc.modalPresentationStyle = .fullScreen
            present(vc, animated: true)
        }
    }

    private var selectedGenre: ListenerGenre?

    private func navigateToGenreBrowse(_ genre: ListenerGenre) {
        selectedGenre = genre
        performSegue(withIdentifier: "ShowGenreBrowse", sender: self)
    }

    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        if segue.identifier == "ShowGenreBrowse", let destVC = segue.destination as? BrowseByGenreViewController {
            destVC.selectedGenre = selectedGenre
            destVC.sourceAudiobooks = allBooks
        }
    }
}

// MARK: - Search Bar Delegate
extension SearchTableViewController: UISearchBarDelegate {

    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        let query = searchText.lowercased().trimmingCharacters(in: .whitespaces)

        if query.isEmpty {
            isSearching = false
            displayedBooks = allBooks
            searchBar.resignFirstResponder()
        } else {
            isSearching = true
            displayedBooks = allBooks.filter { book in
                book.title.lowercased().contains(query) ||
                book.authorName.lowercased().contains(query) ||
                book.description.lowercased().contains(query) ||
                book.genre.rawValue.lowercased().contains(query) ||
                book.tags.contains(where: { $0.lowercased().contains(query) })
            }
        }

        tableView.reloadData()
    }

    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
    }
}
