//
//  AnalyticsViewController.swift
//  Resonance
//
//  Created by Ramanjot Singh on 11/12/25.
//

import UIKit

class AnalyticsViewController: UIViewController {
    
    // MARK: - IBOutlets
    
    @IBOutlet weak var scrollView: UIScrollView!
    @IBOutlet weak var periodSegmentedControl: UISegmentedControl!
    
    // Stats Cards
    @IBOutlet weak var followersLabel: UILabel!
    @IBOutlet weak var followersGrowthLabel: UILabel!
    @IBOutlet weak var listenersLabel: UILabel!
    @IBOutlet weak var listenersGrowthLabel: UILabel!
    @IBOutlet weak var playsLabel: UILabel!
    @IBOutlet weak var playsGrowthLabel: UILabel!
    @IBOutlet weak var ratingLabel: UILabel!
    @IBOutlet weak var ratingStarsLabel: UILabel!
    
    // Chart Containers
    @IBOutlet weak var playsChartContainerView: UIView!
    @IBOutlet weak var listeningHoursChartContainerView: UIView!
    
    // Top Books Table
    @IBOutlet weak var booksTableView: UITableView!
    @IBOutlet weak var booksTableHeightConstraint: NSLayoutConstraint!
    @IBOutlet weak var topCountriesTitleLabel: UILabel!
    @IBOutlet weak var topCountriesTableView: UITableView!
    @IBOutlet weak var topCountriesTableHeightConstraint: NSLayoutConstraint!
    
    // MARK: - Properties
    
    private var authorId: UUID?
    private var currentPeriodDays: Int = 7
    private var analyticsData: AuthorAnalytics?
    private var timeSeriesData: [AnalyticsSnapshot] = []
    private var topBooks: [Book] = []
    private let bookCellHeight: CGFloat = 92
    private lazy var documentsDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
    private var analyticsLoadTask: Task<Void, Never>?
    
    // MARK: - Lifecycle
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        title = "Analytics"
        navigationController?.navigationBar.prefersLargeTitles = true
        navigationItem.largeTitleDisplayMode = .always
            
        scrollView.contentInsetAdjustmentBehavior = .automatic
        
        setupTableView()
        removeCountrySectionFromAnalytics()
        loadAuthorId()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        loadAnalyticsData()
    }

    deinit {
        analyticsLoadTask?.cancel()
    }
    
    // MARK: - Setup
    
    private func setupTableView() {
        booksTableView.delegate = self
        booksTableView.dataSource = self
        booksTableView.isScrollEnabled = false
        booksTableView.separatorStyle = .none
        booksTableView.backgroundColor = .clear
        booksTableView.showsVerticalScrollIndicator = false
        booksTableView.register(TopBookTableViewCell.self, forCellReuseIdentifier: TopBookTableViewCell.reuseIdentifier)
    }

    private func removeCountrySectionFromAnalytics() {
        topCountriesTitleLabel.isHidden = true
        topCountriesTableView.isHidden = true
        topCountriesTableHeightConstraint.constant = 0
    }
    
    private func loadAuthorId() {
        guard let currentUser = UserDataModel.shared.getCurrentUser() else {
            authorId = nil
            return
        }

        if let localAuthor = AuthorDataModel.shared.getAuthor(for: currentUser.id) {
            self.authorId = localAuthor.id
        } else {
            self.authorId = nil
        }

        Task {
            do {
                let resolvedAuthor = try await AuthorDataModelSupabase.shared.resolveBestAuthorMatch(
                    for: currentUser,
                    localAuthor: AuthorDataModel.shared.getAuthor(for: currentUser.id),
                    allowCreate: false
                )

                guard let resolvedAuthor, resolvedAuthor.userId == currentUser.id else {
                    await MainActor.run {
                        self.authorId = nil
                        self.loadAnalyticsData()
                    }
                    return
                }

                AuthorDataModel.shared.replaceLocalAuthor(for: currentUser.id, with: resolvedAuthor)
                await MainActor.run {
                    self.authorId = resolvedAuthor.id
                    self.loadAnalyticsData()
                }
            } catch {
            }
        }
    }
    
    // MARK: - Data Loading
    
    private func loadAnalyticsData() {
        analyticsLoadTask?.cancel()

        guard let authorId = authorId else {
            clearLoadedData()
            updateUI()
            return
        }

        analyticsData = AuthorAnalytics()
        timeSeriesData = buildSnapshots(from: [], days: currentPeriodDays)
        topBooks = []
        updateUI()

        analyticsLoadTask = Task { [weak self] in
            guard let self = self else { return }
            let payload = await self.fetchLiveAnalyticsPayload(authorId: authorId, days: self.currentPeriodDays)
            guard !Task.isCancelled else { return }

            await MainActor.run {
                guard self.authorId == authorId else { return }
                self.analyticsData = payload.analytics
                self.timeSeriesData = payload.timeSeries
                self.topBooks = payload.topBooks
                self.updateUI()
            }
        }
    }
    
    private func clearLoadedData() {
        analyticsLoadTask?.cancel()
        analyticsData = nil
        timeSeriesData = []
        topBooks = []
    }

    private struct LiveAnalyticsPayload {
        let analytics: AuthorAnalytics
        let timeSeries: [AnalyticsSnapshot]
        let topBooks: [Book]
    }

    private func fetchLiveAnalyticsPayload(authorId: UUID, days: Int) async -> LiveAnalyticsPayload {
        async let followersTask = SupabaseDataService.shared.getFollowers(for: authorId)
        async let publishedBooksTask = SupabaseDataService.shared.getPublishedBooks(byAuthorId: authorId)
        async let dailyRowsTask = AnalyticsService.shared.getDailyAnalytics(authorId: authorId, days: days)

        let followerAuthIds = (try? await followersTask) ?? []
        let publishedBooks = (try? await publishedBooksTask) ?? []
        let materializedDailyRows = (try? await dailyRowsTask) ?? []

        let followerCount = await resolveFollowerCount(forAuthIds: followerAuthIds)
        let allPublishedBooks = await buildBooksWithLiveMetrics(from: publishedBooks)
        let sortedBooks = allPublishedBooks.sorted { lhs, rhs in
            if lhs.totalPlays == rhs.totalPlays {
                return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }
            return lhs.totalPlays > rhs.totalPlays
        }
        let topBooks = Array(sortedBooks.prefix(5))
        let totalPlays = allPublishedBooks.reduce(0) { $0 + $1.totalPlays }
        let summedBookListeners = allPublishedBooks.reduce(0) { $0 + $1.totalListeners }
        let totalListeners = summedBookListeners
        let fallbackDailyRows = (try? await SupabaseDataService.shared.getDailyAnalyticsFromPlayHistory(authorId: authorId, days: days)) ?? []
        let resolvedDailyRows = resolveEffectiveDailyRows(
            authorId: authorId,
            days: days,
            materializedRows: materializedDailyRows,
            playHistoryRows: fallbackDailyRows,
            totalPlays: totalPlays,
            totalListeners: totalListeners
        )
        let effectiveDailyRows: [SupabaseDataService.AnalyticsDailyRow]
        if let firstTimeListenerCounts = try? await SupabaseDataService.shared.getDailyFirstTimeListeners(authorId: authorId, days: days) {
            effectiveDailyRows = applyingFirstTimeListenerCounts(firstTimeListenerCounts, to: resolvedDailyRows)
        } else {
            effectiveDailyRows = resolvedDailyRows
        }

        var analytics = AuthorAnalytics()
        analytics.totalFollowers = followerCount
        analytics.totalPlays = totalPlays
        analytics.totalStreams = totalPlays
        analytics.totalListeners = totalListeners
        analytics.monthlyGrowth = MonthlyGrowth(
            followersGrowth: AnalyticsService.shared.calculateGrowthRate(snapshots: effectiveDailyRows, metric: "followers"),
            listenersGrowth: AnalyticsService.shared.calculateGrowthRate(snapshots: effectiveDailyRows, metric: "listeners"),
            playsGrowth: AnalyticsService.shared.calculateGrowthRate(snapshots: effectiveDailyRows, metric: "plays")
        )
        let ratedBooks = allPublishedBooks.filter { $0.averageRating > 0 }
        if !ratedBooks.isEmpty {
            let ratingsTotal = ratedBooks.reduce(0.0) { $0 + $1.averageRating }
            analytics.averageRating = ratingsTotal / Double(ratedBooks.count)
        } else if let latestRating = materializedDailyRows.last(where: { $0.averageRating > 0 })?.averageRating {
            analytics.averageRating = latestRating
        }
        if analytics.totalFollowers > 0 {
            analytics.engagementRate = (Double(analytics.totalPlays) / Double(analytics.totalFollowers)) * 100.0
        }

        return LiveAnalyticsPayload(
            analytics: analytics,
            timeSeries: buildSnapshots(from: effectiveDailyRows, days: days),
            topBooks: topBooks
        )
    }

    private func resolveEffectiveDailyRows(
        authorId: UUID,
        days: Int,
        materializedRows: [SupabaseDataService.AnalyticsDailyRow],
        playHistoryRows: [SupabaseDataService.AnalyticsDailyRow],
        totalPlays: Int,
        totalListeners: Int
    ) -> [SupabaseDataService.AnalyticsDailyRow] {
        if hasDailySignal(materializedRows) {
            return materializedRows
        }

        if hasDailySignal(playHistoryRows) {
            return playHistoryRows
        }

        if totalPlays > 0 || totalListeners > 0 {
            return synthesizeDailyRowsFromTotals(
                authorId: authorId,
                days: days,
                totalPlays: totalPlays,
                totalListeners: totalListeners
            )
        }

        return materializedRows
    }

    private func applyingFirstTimeListenerCounts(
        _ countsByDate: [String: Int],
        to rows: [SupabaseDataService.AnalyticsDailyRow]
    ) -> [SupabaseDataService.AnalyticsDailyRow] {
        return rows.map { row in
            var updatedRow = row
            updatedRow.uniqueListeners = countsByDate[row.date] ?? 0
            return updatedRow
        }
    }

    private func hasDailySignal(_ rows: [SupabaseDataService.AnalyticsDailyRow]) -> Bool {
        return rows.contains { row in
            row.plays > 0 ||
            row.uniqueListeners > 0 ||
            row.listeningMinutes > 0 ||
            row.newFollowers > 0 ||
            row.bookViews > 0 ||
            row.bookCompletions > 0 ||
            row.averageRating > 0 ||
            !(row.countries?.isEmpty ?? true)
        }
    }

    private func synthesizeDailyRowsFromTotals(
        authorId: UUID,
        days: Int,
        totalPlays: Int,
        totalListeners: Int
    ) -> [SupabaseDataService.AnalyticsDailyRow] {
        let calendar = Calendar.current
        let normalizedDays = max(1, days)
        let today = calendar.startOfDay(for: Date())
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"

        var rows: [SupabaseDataService.AnalyticsDailyRow] = []
        for dayOffset in stride(from: normalizedDays - 1, through: 0, by: -1) {
            guard let date = calendar.date(byAdding: .day, value: -dayOffset, to: today) else { continue }
            let isToday = calendar.isDate(date, inSameDayAs: today)
            rows.append(
                SupabaseDataService.AnalyticsDailyRow(
                    id: UUID(),
                    authorId: authorId,
                    date: formatter.string(from: date),
                    plays: isToday ? totalPlays : 0,
                    uniqueListeners: isToday ? totalListeners : 0,
                    listeningMinutes: 0,
                    newFollowers: 0,
                    bookViews: 0,
                    bookCompletions: 0,
                    averageRating: 0,
                    countries: nil
                )
            )
        }
        return rows
    }

    private func resolveFollowerCount(forAuthIds authUserIds: [UUID]) async -> Int {
        guard !authUserIds.isEmpty else { return 0 }

        return await withTaskGroup(of: Bool.self, returning: Int.self) { group in
            for authUserId in authUserIds {
                group.addTask {
                    (try? await SupabaseDataService.shared.getUser(byAuthId: authUserId)) != nil
                }
            }

            var validCount = 0
            for await isValidFollower in group where isValidFollower {
                validCount += 1
            }
            return validCount
        }
    }

    private func buildBooksWithLiveMetrics(from publishedBooks: [SupabasePublishedBook]) async -> [Book] {
        guard !publishedBooks.isEmpty else { return [] }

        return await withTaskGroup(of: Book.self, returning: [Book].self) { group in
            for publishedBook in publishedBooks {
                group.addTask {
                    let livePlays = (try? await AuthorDataModelSupabase.shared.getBookTotalPlays(bookId: publishedBook.bookId)) ?? publishedBook.totalPlays
                    let liveListeners = (try? await AuthorDataModelSupabase.shared.getBookUniqueListeners(bookId: publishedBook.bookId)) ?? publishedBook.totalListeners
                    let ratingStats = try? await SupabaseDataService.shared.getRatingStats(forPublishedBookId: publishedBook.id)
                    let liveAverageRating = ratingStats?.averageRating ?? publishedBook.averageRating
                    return await MainActor.run {
                        self.analyticsBook(
                            from: publishedBook,
                            plays: livePlays,
                            listeners: liveListeners,
                            averageRating: liveAverageRating
                        )
                    }
                }
            }

            var resolvedBooks: [Book] = []
            for await book in group {
                resolvedBooks.append(book)
            }
            return resolvedBooks
        }
    }

    private func analyticsBook(from publishedBook: SupabasePublishedBook, plays: Int, listeners: Int, averageRating: Double) -> Book {
        let normalizedGenre = AuthorGenre(rawValue: publishedBook.genre) ?? .fiction
        var book = Book(
            id: publishedBook.bookId,
            authorId: publishedBook.authorId,
            title: publishedBook.title,
            description: publishedBook.bookDescription,
            genre: normalizedGenre,
            status: .published
        )
        book.coverImageURL = publishedBook.coverImageURL
        book.totalPlays = plays
        book.totalListeners = listeners
        book.averageRating = averageRating
        book.publishedDate = publishedBook.publishedDate
        book.wordCount = publishedBook.wordCount
        return book
    }

    private func buildSnapshots(from dailyRows: [SupabaseDataService.AnalyticsDailyRow], days: Int) -> [AnalyticsSnapshot] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"

        let rowsByDate = Dictionary(uniqueKeysWithValues: dailyRows.map { ($0.date, $0) })
        var snapshots: [AnalyticsSnapshot] = []

        for dayOffset in stride(from: days - 1, through: 0, by: -1) {
            guard let date = calendar.date(byAdding: .day, value: -dayOffset, to: today) else { continue }
            let dateKey = formatter.string(from: date)
            let row = rowsByDate[dateKey]

            var snapshot = AnalyticsSnapshot(date: date)
            snapshot.plays = row?.plays ?? 0
            snapshot.uniqueListeners = row?.uniqueListeners ?? 0
            snapshot.listeningMinutes = Int((row?.listeningMinutes ?? 0).rounded())
            snapshot.newFollowers = row?.newFollowers ?? 0
            snapshot.countries = row?.countries ?? [:]
            snapshot.bookCompletions = row?.bookCompletions ?? 0
            snapshot.averageRating = row?.averageRating ?? 0
            snapshots.append(snapshot)
        }

        return snapshots
    }

    // MARK: - UI Updates
    
    private func updateUI() {
        updateStatsCards()
        updateCharts()
        booksTableView.reloadData()
        updateBooksTableHeight()
        updateBooksTableBackground()
    }
    
    private func updateStatsCards() {
        guard let analytics = analyticsData else {
            followersLabel.text = "0"
            followersGrowthLabel.text = "0%"
            followersGrowthLabel.textColor = .secondaryLabel
            
            listenersLabel.text = "0"
            listenersGrowthLabel.text = "0%"
            listenersGrowthLabel.textColor = .secondaryLabel
            
            playsLabel.text = "0"
            playsGrowthLabel.text = "0%"
            playsGrowthLabel.textColor = .secondaryLabel
            
            ratingLabel.text = "0.0"
            ratingStarsLabel.text = ""
            return
        }
        
        // Followers
        followersLabel.text = formatNumber(analytics.totalFollowers)
        followersGrowthLabel.text = formatGrowth(analytics.monthlyGrowth.followersGrowth)
        followersGrowthLabel.textColor = analytics.monthlyGrowth.followersGrowth >= 0 ? .systemGreen : .systemRed
        
        // Listeners
        listenersLabel.text = formatNumber(analytics.totalListeners)
        listenersGrowthLabel.text = formatGrowth(analytics.monthlyGrowth.listenersGrowth)
        listenersGrowthLabel.textColor = analytics.monthlyGrowth.listenersGrowth >= 0 ? .systemGreen : .systemRed
        
        // Plays
        playsLabel.text = formatNumber(analytics.totalPlays)
        playsGrowthLabel.text = formatGrowth(analytics.monthlyGrowth.playsGrowth)
        playsGrowthLabel.textColor = analytics.monthlyGrowth.playsGrowth >= 0 ? .systemGreen : .systemRed
        
        // Rating
        if analytics.averageRating > 0 {
            ratingLabel.text = String(format: "%.1f", analytics.averageRating)
            let starCount = Int(analytics.averageRating.rounded())
            ratingStarsLabel.text = starCount > 0 ? String(repeating: "*", count: starCount) : ""
        } else {
            ratingLabel.text = "N/A"
            ratingStarsLabel.text = ""
        }
    }
    
    private func updateCharts() {
        updatePlaysChart()
        updateListeningHoursChart()
    }
    
    private func updatePlaysChart() {
        playsChartContainerView.subviews.forEach { $0.removeFromSuperview() }
        
        let values = timeSeriesData.map { Double($0.plays) }
        let labels = timeSeriesData.map { tooltipDateLabel(for: $0.date) }
        let chartView = SimpleBarChartView(frame: playsChartContainerView.bounds)
        chartView.configure(
            values: values,
            labels: labels,
            color: UIColor(red: 0.00, green: 0.77, blue: 0.76, alpha: 1.0),
            tooltipTextProvider: { [weak self] index, value in
                guard let self else {
                    return "Plays: \(Int(value.rounded()))"
                }
                guard self.timeSeriesData.indices.contains(index) else {
                    let dateText = labels.indices.contains(index) ? labels[index] : "Unknown Date"
                    return "\(dateText)\nPlays: \(Int(value.rounded()))"
                }

                let snapshot = self.timeSeriesData[index]
                let dateText = self.tooltipDateLabel(for: snapshot.date)
                return "\(dateText)\nPlays: \(snapshot.plays) • Daily listeners: \(snapshot.uniqueListeners)"
            }
        )
        chartView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        
        playsChartContainerView.addSubview(chartView)
    }
    
    private func updateListeningHoursChart() {
        listeningHoursChartContainerView.subviews.forEach { $0.removeFromSuperview() }
        
        let values = timeSeriesData.map { Double($0.listeningMinutes) / 60.0 }
        let labels = timeSeriesData.map { tooltipDateLabel(for: $0.date) }
        let chartView = SimpleLineChartView(frame: listeningHoursChartContainerView.bounds)
        chartView.configure(
            values: values,
            labels: labels,
            color: UIColor(red: 1.00, green: 0.61, blue: 0.22, alpha: 1.0),
            fillColor: UIColor(red: 1.00, green: 0.61, blue: 0.22, alpha: 0.18),
            tooltipTextProvider: { [weak self] index, value in
                guard let self else { return "Listening: 0m" }
                let listeningText = self.listeningTooltipText(hours: value)
                guard self.timeSeriesData.indices.contains(index) else {
                    let dateText = labels.indices.contains(index) ? labels[index] : "Unknown Date"
                    return "\(dateText)\nListening: \(listeningText)"
                }

                let snapshot = self.timeSeriesData[index]
                let dateText = self.tooltipDateLabel(for: snapshot.date)
                return "\(dateText)\nListening: \(listeningText) • Plays: \(snapshot.plays) • Daily listeners: \(snapshot.uniqueListeners)"
            }
        )
        chartView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        
        listeningHoursChartContainerView.addSubview(chartView)
    }
    
    private func updateBooksTableHeight() {
        let rowCount = max(topBooks.count, 1)
        booksTableHeightConstraint.constant = CGFloat(rowCount) * bookCellHeight
    }
    
    private func updateBooksTableBackground() {
        if topBooks.isEmpty {
            let placeholder = UILabel()
            placeholder.text = "No top-performing books yet"
            placeholder.textColor = .secondaryLabel
            placeholder.textAlignment = .center
            placeholder.numberOfLines = 0
            booksTableView.backgroundView = placeholder
        } else {
            booksTableView.backgroundView = nil
        }
    }
    
    // MARK: - Actions
    
    @IBAction func periodChanged(_ sender: UISegmentedControl) {
        switch sender.selectedSegmentIndex {
        case 0: currentPeriodDays = 7
        case 1: currentPeriodDays = 30
        case 2: currentPeriodDays = 90
        case 3: currentPeriodDays = 365
        default: currentPeriodDays = 7
        }
        loadAnalyticsData()
    }
    
    // MARK: - Helpers
    
    private func formatNumber(_ number: Int) -> String {
        let absNumber = abs(number)
        
        if absNumber >= 1_000_000 {
            let millions = Double(number) / 1_000_000.0
            return String(format: "%.1fM", millions)
        } else if absNumber >= 1_000 {
            let thousands = Double(number) / 1_000.0
            if thousands >= 100 {
                return String(format: "%.0fK", thousands)
            } else if thousands >= 10 {
                return String(format: "%.1fK", thousands)
            } else {
                return String(format: "%.1fK", thousands)
            }
        } else {
            return "\(number)"
        }
    }
    
    private func formatGrowth(_ growth: Double) -> String {
        let arrow = growth >= 0 ? "↑" : "↓"
        return String(format: "%@ %.1f%%", arrow, abs(growth))
    }

    private func tooltipDateLabel(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEE, MMM d, yyyy"
        return formatter.string(from: date)
    }

    private func listeningTooltipText(hours: Double) -> String {
        let minutes = Int((hours * 60.0).rounded())
        if minutes >= 60 {
            let remainder = minutes % 60
            let hourValue = minutes / 60
            return remainder == 0 ? "\(hourValue)h" : "\(hourValue)h \(remainder)m"
        }
        return "\(minutes)m"
    }
    
    private func imageForBook(_ book: Book) -> UIImage? {
        if let coverPath = book.coverImagePath,
           !coverPath.isEmpty,
           let documentsDirectory = documentsDirectory {
            let fileURL = documentsDirectory.appendingPathComponent(coverPath)
            if let image = UIImage(contentsOfFile: fileURL.path) {
                return image
            }
        }
        
        if let coverName = book.coverImageURL, !coverName.isEmpty {
            return UIImage(named: coverName)
        }
        
        return nil
    }

    private func imageSourceForBook(_ book: Book) -> String? {
        let remoteSource = book.coverImageURL?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let remoteSource, !remoteSource.isEmpty {
            return remoteSource
        }

        let localSource = book.coverImagePath?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let localSource, !localSource.isEmpty {
            return localSource
        }

        return nil
    }
    
    private func accentColor(for rank: Int) -> UIColor {
        switch rank {
        case 1:
            return UIColor(red: 0.00, green: 0.77, blue: 0.76, alpha: 1.0)
        case 2:
            return UIColor(red: 0.40, green: 0.69, blue: 0.99, alpha: 1.0)
        case 3:
            return UIColor(red: 0.99, green: 0.69, blue: 0.36, alpha: 1.0)
        default:
            return UIColor(red: 0.60, green: 0.63, blue: 0.78, alpha: 1.0)
        }
    }
}

// MARK: - UITableViewDelegate & DataSource

extension AnalyticsViewController: UITableViewDelegate, UITableViewDataSource {
    
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return tableView == booksTableView ? topBooks.count : 0
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if tableView == booksTableView {
            guard let cell = tableView.dequeueReusableCell(withIdentifier: TopBookTableViewCell.reuseIdentifier, for: indexPath) as? TopBookTableViewCell else {
                return UITableViewCell()
            }
            let book = topBooks[indexPath.row]
            let listenersText = "\(formatNumber(book.totalListeners)) listeners"
            let playsText = "\(formatNumber(book.totalPlays)) plays"
            let coverImage = imageForBook(book)
            let imageSource = imageSourceForBook(book)
            cell.configure(rank: indexPath.row + 1,
                           title: book.title,
                           subtitle: book.genre.rawValue,
                           playsText: playsText,
                           listenersText: listenersText,
                           coverImage: coverImage,
                           coverImageSource: imageSource,
                           accentColor: accentColor(for: indexPath.row + 1))
            return cell
        }
        
        return UITableViewCell()
    }
    
    func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        return tableView == booksTableView ? bookCellHeight : 60
    }
}

// MARK: - Custom Cells

private class TopBookTableViewCell: UITableViewCell {
    
    static let reuseIdentifier = "TopBookCell"
    
    private let cardView = UIView()
    private let rankBadgeView = UIView()
    private let rankLabel = UILabel()
    private let coverImageView = UIImageView()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let playsLabel = UILabel()
    private let listenersLabel = UILabel()
    
    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupUI()
    }
    
    private func setupUI() {
        selectionStyle = .none
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        
        cardView.translatesAutoresizingMaskIntoConstraints = false
        cardView.backgroundColor = UIColor(red: 0.16, green: 0.20, blue: 0.27, alpha: 1.0)
        cardView.layer.cornerRadius = 16
        
        rankBadgeView.translatesAutoresizingMaskIntoConstraints = false
        rankBadgeView.layer.cornerRadius = 16
        rankBadgeView.backgroundColor = UIColor(red: 0.00, green: 0.77, blue: 0.76, alpha: 0.2)
        
        rankLabel.translatesAutoresizingMaskIntoConstraints = false
        rankLabel.font = .systemFont(ofSize: 16, weight: .bold)
        rankLabel.textColor = UIColor(red: 0.00, green: 0.77, blue: 0.76, alpha: 1.0)
        rankLabel.textAlignment = .center
        
        coverImageView.translatesAutoresizingMaskIntoConstraints = false
        coverImageView.layer.cornerRadius = 10
        coverImageView.clipsToBounds = true
        coverImageView.contentMode = .scaleAspectFill
        coverImageView.backgroundColor = UIColor(white: 0.2, alpha: 1.0)
        
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = .systemFont(ofSize: 17, weight: .semibold)
        titleLabel.textColor = .white
        titleLabel.numberOfLines = 1
        
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        subtitleLabel.font = .systemFont(ofSize: 14, weight: .regular)
        subtitleLabel.textColor = UIColor(white: 0.75, alpha: 1.0)
        subtitleLabel.numberOfLines = 1
        
        playsLabel.translatesAutoresizingMaskIntoConstraints = false
        playsLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        playsLabel.textColor = UIColor(red: 0.00, green: 0.77, blue: 0.76, alpha: 1.0)
        playsLabel.textAlignment = .right
        
        listenersLabel.translatesAutoresizingMaskIntoConstraints = false
        listenersLabel.font = .systemFont(ofSize: 13, weight: .regular)
        listenersLabel.textColor = UIColor(white: 0.75, alpha: 1.0)
        listenersLabel.textAlignment = .right
        
        contentView.addSubview(cardView)
        rankBadgeView.addSubview(rankLabel)
        cardView.addSubview(rankBadgeView)
        cardView.addSubview(coverImageView)
        cardView.addSubview(titleLabel)
        cardView.addSubview(subtitleLabel)
        cardView.addSubview(playsLabel)
        cardView.addSubview(listenersLabel)
        
        NSLayoutConstraint.activate([
            cardView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            cardView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            cardView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 4),
            cardView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -4),
            
            rankBadgeView.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 16),
            rankBadgeView.centerYAnchor.constraint(equalTo: cardView.centerYAnchor),
            rankBadgeView.widthAnchor.constraint(equalToConstant: 32),
            rankBadgeView.heightAnchor.constraint(equalToConstant: 32),
            
            rankLabel.leadingAnchor.constraint(equalTo: rankBadgeView.leadingAnchor),
            rankLabel.trailingAnchor.constraint(equalTo: rankBadgeView.trailingAnchor),
            rankLabel.topAnchor.constraint(equalTo: rankBadgeView.topAnchor),
            rankLabel.bottomAnchor.constraint(equalTo: rankBadgeView.bottomAnchor),
            
            coverImageView.leadingAnchor.constraint(equalTo: rankBadgeView.trailingAnchor, constant: 12),
            coverImageView.centerYAnchor.constraint(equalTo: cardView.centerYAnchor),
            coverImageView.widthAnchor.constraint(equalToConstant: 60),
            coverImageView.heightAnchor.constraint(equalToConstant: 60),
            
            playsLabel.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -16),
            playsLabel.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 16),
            
            listenersLabel.trailingAnchor.constraint(equalTo: playsLabel.trailingAnchor),
            listenersLabel.topAnchor.constraint(equalTo: playsLabel.bottomAnchor, constant: 2),
            
            titleLabel.leadingAnchor.constraint(equalTo: coverImageView.trailingAnchor, constant: 12),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: playsLabel.leadingAnchor, constant: -12),
            titleLabel.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 16),
            
            subtitleLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            subtitleLabel.trailingAnchor.constraint(equalTo: titleLabel.trailingAnchor),
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 4),
            subtitleLabel.bottomAnchor.constraint(lessThanOrEqualTo: cardView.bottomAnchor, constant: -16)
        ])
    }
    
    func configure(rank: Int,
                   title: String,
                   subtitle: String,
                   playsText: String,
                   listenersText: String,
                   coverImage: UIImage?,
                   coverImageSource: String?,
                   accentColor: UIColor) {
        rankLabel.text = "\(rank)"
        rankLabel.textColor = accentColor
        rankBadgeView.backgroundColor = accentColor.withAlphaComponent(0.2)
        titleLabel.text = title
        subtitleLabel.text = subtitle
        playsLabel.text = playsText
        listenersLabel.text = listenersText
        
        if let image = coverImage {
            coverImageView.image = image
            coverImageView.contentMode = .scaleAspectFill
            coverImageView.tintColor = nil
            coverImageView.backgroundColor = UIColor(white: 0.2, alpha: 1.0)
        } else if let coverImageSource,
                  !coverImageSource.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            coverImageView.tintColor = UIColor(white: 0.6, alpha: 1.0)
            coverImageView.backgroundColor = UIColor(white: 0.18, alpha: 1.0)
            let config = UIImage.SymbolConfiguration(pointSize: 24, weight: .regular)
            let placeholder = UIImage(systemName: "book.closed.fill", withConfiguration: config)
            coverImageView.setListenerCoverImage(
                from: coverImageSource,
                placeholder: placeholder,
                contentMode: .scaleAspectFill
            )
        } else {
            let config = UIImage.SymbolConfiguration(pointSize: 24, weight: .regular)
            coverImageView.image = UIImage(systemName: "book.closed.fill", withConfiguration: config)
            coverImageView.tintColor = UIColor(white: 0.6, alpha: 1.0)
            coverImageView.contentMode = .center
            coverImageView.backgroundColor = UIColor(white: 0.18, alpha: 1.0)
        }
    }
}

// MARK: - Simple Bar Chart View

private final class ChartTooltipLabel: UILabel {
    var contentInsets = UIEdgeInsets(top: 6, left: 10, bottom: 6, right: 10)

    override var intrinsicContentSize: CGSize {
        let size = super.intrinsicContentSize
        return CGSize(
            width: size.width + contentInsets.left + contentInsets.right,
            height: size.height + contentInsets.top + contentInsets.bottom
        )
    }

    override func drawText(in rect: CGRect) {
        super.drawText(in: rect.inset(by: contentInsets))
    }

    override func sizeThatFits(_ size: CGSize) -> CGSize {
        let insetSize = CGSize(
            width: max(0, size.width - contentInsets.left - contentInsets.right),
            height: max(0, size.height - contentInsets.top - contentInsets.bottom)
        )
        let fitting = super.sizeThatFits(insetSize)
        return CGSize(
            width: fitting.width + contentInsets.left + contentInsets.right,
            height: fitting.height + contentInsets.top + contentInsets.bottom
        )
    }
}

class SimpleBarChartView: UIView {
    
    private var values: [Double] = []
    private var labels: [String] = []
    private var barColor: UIColor = .systemTeal
    private var selectedIndex: Int?
    private var tooltipTextProvider: ((Int, Double) -> String)?
    private let tooltipLabel = ChartTooltipLabel()
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        setupTooltip()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupTooltip()
    }

    private func setupTooltip() {
        backgroundColor = .clear
        isMultipleTouchEnabled = false

        tooltipLabel.isHidden = true
        tooltipLabel.alpha = 0
        tooltipLabel.numberOfLines = 2
        tooltipLabel.lineBreakMode = .byWordWrapping
        tooltipLabel.textAlignment = .center
        tooltipLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        tooltipLabel.textColor = .white
        tooltipLabel.backgroundColor = UIColor(white: 0.08, alpha: 0.92)
        tooltipLabel.layer.cornerRadius = 10
        tooltipLabel.layer.masksToBounds = true
        addSubview(tooltipLabel)
    }

    func configure(values: [Double], labels: [String], color: UIColor, tooltipTextProvider: ((Int, Double) -> String)? = nil) {
        self.values = values
        self.labels = labels
        self.barColor = color
        self.tooltipTextProvider = tooltipTextProvider
        selectedIndex = nil
        tooltipLabel.isHidden = true
        tooltipLabel.alpha = 0
        setNeedsDisplay()
    }
    
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let point = touches.first?.location(in: self) else { return }
        updateSelection(at: point)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let point = touches.first?.location(in: self) else { return }
        updateSelection(at: point)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let point = touches.first?.location(in: self) else { return }
        updateSelection(at: point)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        clearSelection()
    }

    private func updateSelection(at point: CGPoint) {
        guard !values.isEmpty else { return }
        let index = nearestBarIndex(forX: point.x)
        selectedIndex = index
        updateTooltipForSelection()
        setNeedsDisplay()
    }

    private func clearSelection() {
        selectedIndex = nil
        setNeedsDisplay()

        UIView.animate(withDuration: 0.15, animations: {
            self.tooltipLabel.alpha = 0
        }, completion: { _ in
            self.tooltipLabel.isHidden = true
        })
    }

    private func nearestBarIndex(forX x: CGFloat) -> Int {
        guard !values.isEmpty else { return 0 }
        let rect = bounds
        let barCount = CGFloat(values.count)
        let totalSpacing = rect.width * 0.1
        let barSpacing = totalSpacing / (barCount + 1)
        let totalBarWidth = rect.width - totalSpacing
        let barWidth = totalBarWidth / barCount

        var closestIndex = 0
        var closestDistance = CGFloat.greatestFiniteMagnitude
        for index in values.indices {
            let centerX = barSpacing * CGFloat(index + 1) + barWidth * CGFloat(index) + (barWidth / 2)
            let distance = abs(centerX - x)
            if distance < closestDistance {
                closestDistance = distance
                closestIndex = index
            }
        }
        return closestIndex
    }

    private func updateTooltipForSelection() {
        guard let selectedIndex, values.indices.contains(selectedIndex) else { return }

        let rect = bounds
        let maxValue = max(0.0001, values.max() ?? 0.0)
        let barCount = CGFloat(values.count)
        let totalSpacing = rect.width * 0.1
        let barSpacing = totalSpacing / (barCount + 1)
        let totalBarWidth = rect.width - totalSpacing
        let barWidth = totalBarWidth / barCount

        let paddingBottom: CGFloat = 10
        let availableHeight = rect.height - paddingBottom
        let value = max(0, values[selectedIndex])
        let normalized = value / maxValue
        let barHeight = CGFloat(normalized) * availableHeight
        let barX = barSpacing * CGFloat(selectedIndex + 1) + barWidth * CGFloat(selectedIndex)
        let barTopY = rect.height - barHeight - paddingBottom

        let title = labels.indices.contains(selectedIndex) ? labels[selectedIndex] : "Day \(selectedIndex + 1)"
        let defaultText = "\(title)\nValue: \(Int(value.rounded()))"
        tooltipLabel.text = tooltipTextProvider?(selectedIndex, value) ?? defaultText

        let maxWidth = max(140, bounds.width - 12)
        let fitted = tooltipLabel.sizeThatFits(CGSize(width: maxWidth, height: .greatestFiniteMagnitude))
        var tooltipFrame = tooltipLabel.frame
        tooltipFrame.size.width = min(maxWidth, ceil(fitted.width))
        tooltipFrame.size.height = ceil(fitted.height)
        let centerX = barX + (barWidth / 2)
        tooltipFrame.origin.x = min(max(8, centerX - (tooltipFrame.width / 2)), bounds.width - tooltipFrame.width - 8)
        tooltipFrame.origin.y = max(8, barTopY - tooltipFrame.height - 8)
        tooltipLabel.frame = tooltipFrame
        tooltipLabel.isHidden = false
        tooltipLabel.alpha = 1
    }

    override func draw(_ rect: CGRect) {
        super.draw(rect)
        
        guard !values.isEmpty else { return }
        
        let maxValue = max(0.0001, values.max() ?? 0.0)
        
        let barCount = CGFloat(values.count)
        let totalSpacing = rect.width * 0.1 // 10% of width for spacing
        let barSpacing: CGFloat = totalSpacing / (barCount + 1)
        let totalBarWidth = rect.width - totalSpacing
        let barWidth = totalBarWidth / barCount
        
        let paddingBottom: CGFloat = 10
        let availableHeight = rect.height - paddingBottom

        if let selectedIndex, values.indices.contains(selectedIndex) {
            let selectedX = barSpacing * CGFloat(selectedIndex + 1) + barWidth * CGFloat(selectedIndex) + (barWidth / 2)
            let guidePath = UIBezierPath()
            guidePath.move(to: CGPoint(x: selectedX, y: 8))
            guidePath.addLine(to: CGPoint(x: selectedX, y: rect.height - paddingBottom))
            UIColor.white.withAlphaComponent(0.18).setStroke()
            guidePath.lineWidth = 1
            guidePath.stroke()
        }
        
        for (index, value) in values.enumerated() {
            // Normalize value against zero baseline to avoid fake mid-height bars on all-zero data.
            let normalizedValue = max(0, value) / maxValue
            let barHeight = CGFloat(normalizedValue) * availableHeight
            
            let x = barSpacing * CGFloat(index + 1) + barWidth * CGFloat(index)
            let y = rect.height - barHeight - paddingBottom
            
            // Create rounded bar
            let barRect = CGRect(x: x, y: y, width: barWidth, height: barHeight)
            let cornerRadius = min(barWidth / 2, 8.0)
            let path = UIBezierPath(roundedRect: barRect, 
                                   byRoundingCorners: [.topLeft, .topRight],
                                   cornerRadii: CGSize(width: cornerRadius, height: cornerRadius))
            
            // Add gradient effect
            let context = UIGraphicsGetCurrentContext()
            context?.saveGState()
            path.addClip()
            
            let isSelected = (index == selectedIndex)
            let colorSpace = CGColorSpaceCreateDeviceRGB()
            let colors = [
                (isSelected ? barColor.withAlphaComponent(1.0) : barColor.withAlphaComponent(0.75)).cgColor,
                (isSelected ? barColor.withAlphaComponent(0.85) : barColor.withAlphaComponent(0.55)).cgColor
            ] as CFArray
            
            let locations: [CGFloat] = [0.0, 1.0]
            
            if let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: locations) {
                let startPoint = CGPoint(x: barRect.midX, y: barRect.minY)
                let endPoint = CGPoint(x: barRect.midX, y: barRect.maxY)
                context?.drawLinearGradient(gradient, start: startPoint, end: endPoint, options: [])
            }
            
            context?.restoreGState()
            
            // Draw bar outline
            barColor.withAlphaComponent(index == selectedIndex ? 1.0 : 0.6).setStroke()
            path.lineWidth = index == selectedIndex ? 1.0 : 0.5
            path.stroke()
        }
    }
}

// MARK: - Simple Line Chart View

class SimpleLineChartView: UIView {
    
    private var values: [Double] = []
    private var labels: [String] = []
    private var lineColor: UIColor = .systemTeal
    private var fillColor: UIColor = .clear
    private var selectedIndex: Int?
    private var tooltipTextProvider: ((Int, Double) -> String)?
    private let tooltipLabel = ChartTooltipLabel()
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        setupTooltip()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupTooltip()
    }

    private func setupTooltip() {
        backgroundColor = .clear
        isMultipleTouchEnabled = false

        tooltipLabel.isHidden = true
        tooltipLabel.alpha = 0
        tooltipLabel.numberOfLines = 2
        tooltipLabel.lineBreakMode = .byWordWrapping
        tooltipLabel.textAlignment = .center
        tooltipLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        tooltipLabel.textColor = .white
        tooltipLabel.backgroundColor = UIColor(white: 0.08, alpha: 0.92)
        tooltipLabel.layer.cornerRadius = 10
        tooltipLabel.layer.masksToBounds = true
        addSubview(tooltipLabel)
    }

    func configure(
        values: [Double],
        labels: [String],
        color: UIColor,
        fillColor: UIColor = .clear,
        tooltipTextProvider: ((Int, Double) -> String)? = nil
    ) {
        self.values = values
        self.labels = labels
        self.lineColor = color
        self.fillColor = fillColor
        self.tooltipTextProvider = tooltipTextProvider
        selectedIndex = nil
        tooltipLabel.isHidden = true
        tooltipLabel.alpha = 0
        setNeedsDisplay()
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let point = touches.first?.location(in: self) else { return }
        updateSelection(at: point)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let point = touches.first?.location(in: self) else { return }
        updateSelection(at: point)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let point = touches.first?.location(in: self) else { return }
        updateSelection(at: point)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        clearSelection()
    }

    private func updateSelection(at point: CGPoint) {
        guard !values.isEmpty else { return }
        selectedIndex = nearestPointIndex(forX: point.x)
        updateTooltipForSelection()
        setNeedsDisplay()
    }

    private func clearSelection() {
        selectedIndex = nil
        setNeedsDisplay()

        UIView.animate(withDuration: 0.15, animations: {
            self.tooltipLabel.alpha = 0
        }, completion: { _ in
            self.tooltipLabel.isHidden = true
        })
    }

    private func nearestPointIndex(forX x: CGFloat) -> Int {
        guard !values.isEmpty else { return 0 }
        if values.count == 1 { return 0 }

        let spacing = bounds.width / CGFloat(values.count - 1)
        let raw = Int(round(x / spacing))
        return min(max(raw, 0), values.count - 1)
    }

    private func yPosition(for value: Double, in rect: CGRect, maxValue: Double) -> CGFloat {
        let normalizedValue = max(0, value) / maxValue
        return rect.height - (CGFloat(normalizedValue) * rect.height * 0.85) - (rect.height * 0.075)
    }

    private func xPosition(for index: Int, in rect: CGRect) -> CGFloat {
        guard values.count > 1 else { return rect.midX }
        let spacing = rect.width / CGFloat(values.count - 1)
        return CGFloat(index) * spacing
    }

    private func updateTooltipForSelection() {
        guard let selectedIndex, values.indices.contains(selectedIndex) else { return }

        let rect = bounds
        let maxValue = max(0.0001, values.max() ?? 0.0)
        let value = max(0, values[selectedIndex])
        let x = xPosition(for: selectedIndex, in: rect)
        let y = yPosition(for: value, in: rect, maxValue: maxValue)

        let title = labels.indices.contains(selectedIndex) ? labels[selectedIndex] : "Day \(selectedIndex + 1)"
        let defaultText = "\(title)\nValue: \(String(format: "%.1f", value))"
        tooltipLabel.text = tooltipTextProvider?(selectedIndex, value) ?? defaultText

        let maxWidth = max(140, bounds.width - 12)
        let fitted = tooltipLabel.sizeThatFits(CGSize(width: maxWidth, height: .greatestFiniteMagnitude))
        var tooltipFrame = tooltipLabel.frame
        tooltipFrame.size.width = min(maxWidth, ceil(fitted.width))
        tooltipFrame.size.height = ceil(fitted.height)
        tooltipFrame.origin.x = min(max(8, x - (tooltipFrame.width / 2)), bounds.width - tooltipFrame.width - 8)
        tooltipFrame.origin.y = max(8, y - tooltipFrame.height - 10)
        tooltipLabel.frame = tooltipFrame
        tooltipLabel.isHidden = false
        tooltipLabel.alpha = 1
    }
    
    override func draw(_ rect: CGRect) {
        super.draw(rect)
        
        guard !values.isEmpty else { return }
        
        let maxValue = max(0.0001, values.max() ?? 0.0)
        
        // Create the line path
        let linePath = UIBezierPath()
        let fillPath = UIBezierPath()
        
        if let selectedIndex, values.indices.contains(selectedIndex) {
            let selectedX = xPosition(for: selectedIndex, in: rect)
            let guidePath = UIBezierPath()
            guidePath.move(to: CGPoint(x: selectedX, y: 8))
            guidePath.addLine(to: CGPoint(x: selectedX, y: rect.height - 8))
            UIColor.white.withAlphaComponent(0.18).setStroke()
            guidePath.lineWidth = 1
            guidePath.stroke()
        }
        
        for (index, value) in values.enumerated() {
            let x = xPosition(for: index, in: rect)
            let y = yPosition(for: value, in: rect, maxValue: maxValue)
            
            if index == 0 {
                linePath.move(to: CGPoint(x: x, y: y))
                fillPath.move(to: CGPoint(x: x, y: rect.height))
                fillPath.addLine(to: CGPoint(x: x, y: y))
            } else {
                linePath.addLine(to: CGPoint(x: x, y: y))
                fillPath.addLine(to: CGPoint(x: x, y: y))
            }
        }
        
        // Complete the fill path
        fillPath.addLine(to: CGPoint(x: rect.width, y: rect.height))
        fillPath.close()
        
        // Draw fill with subtle gradient for more depth
        if values.count >= 2 {
            if let context = UIGraphicsGetCurrentContext() {
                context.saveGState()
                fillPath.addClip()
                let colors = [fillColor.cgColor, fillColor.withAlphaComponent(0.02).cgColor] as CFArray
                let locations: [CGFloat] = [0.0, 1.0]
                if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: locations) {
                    context.drawLinearGradient(gradient,
                                               start: CGPoint(x: rect.midX, y: rect.minY),
                                               end: CGPoint(x: rect.midX, y: rect.maxY),
                                               options: [])
                }
                context.restoreGState()
            } else {
                fillColor.setFill()
                fillPath.fill()
            }
            
            // Draw line
            lineColor.setStroke()
            linePath.lineWidth = 2.5
            linePath.lineCapStyle = .round
            linePath.lineJoinStyle = .round
            linePath.stroke()
        }
        
        // Draw points
        for (index, value) in values.enumerated() {
            let x = xPosition(for: index, in: rect)
            let y = yPosition(for: value, in: rect, maxValue: maxValue)
            let isSelected = (index == selectedIndex)
            let outerSize: CGFloat = isSelected ? 10 : 6
            let innerSize: CGFloat = isSelected ? 4 : 3
            
            let pointRect = CGRect(x: x - (outerSize / 2), y: y - (outerSize / 2), width: outerSize, height: outerSize)
            let pointPath = UIBezierPath(ovalIn: pointRect)
            lineColor.setFill()
            pointPath.fill()
            
            // White center
            let centerRect = CGRect(x: x - (innerSize / 2), y: y - (innerSize / 2), width: innerSize, height: innerSize)
            let centerPath = UIBezierPath(ovalIn: centerRect)
            UIColor.white.setFill()
            centerPath.fill()
        }
    }
}
