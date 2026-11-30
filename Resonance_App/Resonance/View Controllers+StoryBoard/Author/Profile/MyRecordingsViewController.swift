import UIKit
import AVFoundation

fileprivate struct RecordingItem {
    var id: String
    var title: String
    var createdAt: Date?
    var localURL: URL?
    var remotePath: String?
    var remoteURL: URL?
    var remoteSourceFileName: String?

    var canPlay: Bool {
        return localURL != nil || remoteURL != nil
    }
}

class MyRecordingsViewController: UITableViewController, AVAudioPlayerDelegate {

    private var recordings: [RecordingItem] = []
    private var fetchTask: Task<Void, Never>?
    private var currentFetchToken = UUID()
    private var currentlyPlayingRecordingId: String?
    private var isPlaybackPaused = false

    private var audioPlayer: AVAudioPlayer?
    private var streamPlayer: AVPlayer?
    private var playbackTask: Task<Void, Never>?
    private var streamEndObserver: NSObjectProtocol?
    private var emptyStateStack: UIStackView?

    private lazy var dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()

    override func viewDidLoad() {
        super.viewDidLoad()

        setupCustomNavigationTitle("My Recordings")
        let appBackgroundColor = UIColor(red: 11/255, green: 17/255, blue: 24/255, alpha: 1)
        view.backgroundColor = appBackgroundColor
        tableView.backgroundColor = appBackgroundColor
        tableView.separatorStyle = .none
        tableView.contentInset = UIEdgeInsets(top: 12, left: 0, bottom: 20, right: 0)
        tableView.register(RecordingCardCell.self, forCellReuseIdentifier: RecordingCardCell.reuseIdentifier)

        navigationController?.navigationBar.tintColor = .white
        navigationController?.navigationBar.prefersLargeTitles = false

        configureRefreshControl()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        fetchRecordings()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopPlayback()
    }

    deinit {
        fetchTask?.cancel()
        playbackTask?.cancel()
        stopPlayback()
    }

    private func configureRefreshControl() {
        let control = UIRefreshControl()
        control.tintColor = UIColor(red: 0/255, green: 183/255, blue: 147/255, alpha: 1)
        control.addTarget(self, action: #selector(handlePullToRefresh), for: .valueChanged)
        refreshControl = control
    }

    @objc private func handlePullToRefresh() {
        fetchRecordings()
    }

    private func fetchRecordings() {
        fetchTask?.cancel()
        currentFetchToken = UUID()
        let fetchToken = currentFetchToken

        let localEntries = loadLocalRecordingItems()

        guard let currentUser = UserDataModel.shared.getCurrentUser() else {
            recordings = applyDisplayIndex(to: localEntries)
            tableView.reloadData()
            updateEmptyState()
            refreshControl?.endRefreshing()
            return
        }

        fetchTask = Task { [weak self] in
            guard let self else { return }
            do {
                let localAuthor = AuthorDataModel.shared.getAuthor(for: currentUser.id)
                let author = try await AuthorDataModelSupabase.shared.resolveBestAuthorMatch(
                    for: currentUser,
                    localAuthor: localAuthor,
                    allowCreate: false
                )
                guard let author else {
                    await MainActor.run {
                        if self.currentFetchToken == fetchToken {
                            if let localAuthorId = localAuthor?.id {
                                let filtered = self.filterLocalEntries(localEntries, authorId: localAuthorId)
                                self.recordings = self.applyDisplayIndex(to: filtered.isEmpty ? localEntries : filtered)
                            } else {
                                self.recordings = self.applyDisplayIndex(to: localEntries)
                            }
                            self.tableView.reloadData()
                            self.updateEmptyState()
                            self.refreshControl?.endRefreshing()
                        }
                    }
                    return
                }

                AuthorDataModel.shared.replaceLocalAuthor(for: currentUser.id, with: author)
                let authorLocalEntries = self.filterLocalEntries(localEntries, authorId: author.id)
                let displayLocalEntries = authorLocalEntries.isEmpty ? localEntries : authorLocalEntries

                try await self.syncLocalRecordingsToCloudIfNeeded(authorLocalEntries, authorId: author.id)
                let cloudSamples = try await SupabaseDataService.shared.listVoiceSamples(authorId: author.id)

                let cloudEntries: [RecordingItem] = cloudSamples.compactMap { sample in
                    guard let url = URL(string: sample.publicURL) else { return nil }
                    return RecordingItem(
                        id: "remote:\(sample.path)",
                        title: self.recordingTitle(fromName: sample.name, date: sample.createdAt),
                        createdAt: sample.createdAt,
                        localURL: nil,
                        remotePath: sample.path,
                        remoteURL: url,
                        remoteSourceFileName: sample.sourceFileName
                    )
                }

                let merged = self.deduplicateForDisplay(self.mergeRecordings(remote: cloudEntries, local: displayLocalEntries))
                let indexed = self.applyDisplayIndex(to: merged)
                await MainActor.run {
                    guard self.currentFetchToken == fetchToken else { return }
                    self.recordings = indexed
                    self.tableView.reloadData()
                    self.updateEmptyState()
                    self.refreshControl?.endRefreshing()
                }
            } catch {
                guard !self.isCancelledRequest(error) else { return }
                await MainActor.run {
                    if self.currentFetchToken == fetchToken {
                        if let localAuthorId = AuthorDataModel.shared.getAuthor(for: currentUser.id)?.id {
                            self.recordings = self.applyDisplayIndex(to: self.filterLocalEntries(localEntries, authorId: localAuthorId))
                        } else {
                            self.recordings = self.applyDisplayIndex(to: localEntries)
                        }
                        self.tableView.reloadData()
                        self.updateEmptyState()
                        self.refreshControl?.endRefreshing()
                    }
                }
            }
        }
    }

    private func filterLocalEntries(_ entries: [RecordingItem], authorId: UUID) -> [RecordingItem] {
        let token = authorId.uuidString.lowercased()
        return entries.filter { item in
            guard let name = item.localURL?.lastPathComponent.lowercased() else { return false }
            return name.contains(token)
        }
    }

    private func syncLocalRecordingsToCloudIfNeeded(_ localEntries: [RecordingItem], authorId: UUID) async throws {
        for entry in localEntries {
            guard let localURL = entry.localURL else { continue }
            let fingerprint = try localFileFingerprint(for: localURL)
            let syncKey = "voice_sample_sync_\(authorId.uuidString)_\(localURL.lastPathComponent)"

            if UserDefaults.standard.string(forKey: syncKey) == fingerprint {
                continue
            }

            let displayName = recordingNameForCloudMetadata(fromLocalFileName: localURL.lastPathComponent)
            _ = try await AuthorDataModelSupabase.shared.uploadVoiceSample(
                localURL,
                for: authorId,
                recordingName: displayName,
                sourceFileName: localURL.lastPathComponent
            )
            UserDefaults.standard.set(fingerprint, forKey: syncKey)
        }
    }

    private func localFileFingerprint(for url: URL) throws -> String {
        let attrs = try FileManager.default.attributesOfItem(atPath: url.path)
        let fileSize = (attrs[.size] as? NSNumber)?.int64Value ?? 0
        let modifiedAt = (attrs[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0
        return "\(fileSize)-\(Int(modifiedAt))"
    }

    private func loadLocalRecordingItems() -> [RecordingItem] {
        let fileManager = FileManager.default
        guard let documentsDirectory = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first else {
            return []
        }

        let enumerator = fileManager.enumerator(
            at: documentsDirectory,
            includingPropertiesForKeys: [.isRegularFileKey, .creationDateKey],
            options: [.skipsHiddenFiles]
        )
        let urls = (enumerator?.allObjects as? [URL]) ?? []

        let localFiles = urls.filter { url in
            let isRegular = (try? url.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile ?? false
            guard isRegular else { return false }
            let ext = url.pathExtension.lowercased()
            guard ext == "wav" || ext == "m4a" else { return false }
            let name = url.lastPathComponent.lowercased()
            // Only surface canonical voice samples in this screen.
            return name.hasPrefix("voice_sample_")
        }

        let items = localFiles.map { url -> RecordingItem in
            let createdAt = (try? url.resourceValues(forKeys: [.creationDateKey]))?.creationDate
            return RecordingItem(
                id: "local:\(url.path)",
                title: recordingTitle(fromName: url.lastPathComponent, date: createdAt),
                createdAt: createdAt,
                localURL: url,
                remotePath: nil,
                remoteURL: nil,
                remoteSourceFileName: url.lastPathComponent
            )
        }

        return items.sorted { ($0.createdAt ?? Date.distantPast) > ($1.createdAt ?? Date.distantPast) }
    }

    private func mergeRecordings(remote: [RecordingItem], local: [RecordingItem]) -> [RecordingItem] {
        var mergedByKey: [String: RecordingItem] = [:]

        for remoteItem in remote {
            mergedByKey[recordingMergeKey(for: remoteItem)] = remoteItem
        }

        for localItem in local {
            let key = recordingMergeKey(for: localItem)
            if var existing = mergedByKey[key] {
                existing.localURL = localItem.localURL ?? existing.localURL
                existing.remotePath = existing.remotePath ?? localItem.remotePath
                existing.remoteURL = existing.remoteURL ?? localItem.remoteURL
                existing.remoteSourceFileName = existing.remoteSourceFileName ?? localItem.remoteSourceFileName

                // Keep user-entered local recording names visible in My Recordings.
                if localItem.localURL != nil {
                    existing.title = localItem.title
                }

                if let localDate = localItem.createdAt {
                    let existingDate = existing.createdAt ?? Date.distantPast
                    if localDate > existingDate {
                        existing.createdAt = localDate
                    }
                }
                mergedByKey[key] = existing
            } else {
                mergedByKey[key] = localItem
            }
        }

        return mergedByKey.values.sorted { ($0.createdAt ?? Date.distantPast) > ($1.createdAt ?? Date.distantPast) }
    }

    private func recordingMergeKey(for item: RecordingItem) -> String {
        if let sourceName = item.remoteSourceFileName?.lowercased(), !sourceName.isEmpty {
            return "file:\(sourceName)"
        }
        if let localName = item.localURL?.lastPathComponent.lowercased(), !localName.isEmpty {
            return "file:\(localName)"
        }
        if let remotePath = item.remotePath?.lowercased(), !remotePath.isEmpty {
            return "remote:\(remotePath)"
        }
        if let remoteName = item.remoteURL?.lastPathComponent.lowercased(), !remoteName.isEmpty {
            return "url:\(remoteName)"
        }
        return item.id.lowercased()
    }

    private func deduplicateForDisplay(_ items: [RecordingItem]) -> [RecordingItem] {
        var map: [String: RecordingItem] = [:]

        for item in items {
            let key = displayDedupKey(for: item)
            if var existing = map[key] {
                // Prefer keeping the local file path for more reliable playback.
                existing.localURL = existing.localURL ?? item.localURL
                existing.remotePath = existing.remotePath ?? item.remotePath
                existing.remoteURL = existing.remoteURL ?? item.remoteURL
                existing.remoteSourceFileName = existing.remoteSourceFileName ?? item.remoteSourceFileName
                let existingDate = existing.createdAt ?? .distantPast
                let candidateDate = item.createdAt ?? .distantPast
                if candidateDate > existingDate {
                    existing.createdAt = item.createdAt
                    existing.title = item.title
                }
                map[key] = existing
            } else {
                map[key] = item
            }
        }

        return map.values.sorted { ($0.createdAt ?? Date.distantPast) > ($1.createdAt ?? Date.distantPast) }
    }

    private func displayDedupKey(for item: RecordingItem) -> String {
        // Local and cloud copies of the same recording should collapse by file identity.
        return recordingMergeKey(for: item)
    }

    private func recordingTitle(fromName name: String, date: Date?) -> String {
        let trimmedInput = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let fileName = trimmedInput
            .replacingOccurrences(of: ".wav", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: ".m4a", with: "", options: .caseInsensitive)

        if fileName.lowercased().hasPrefix("voice_sample_") {
            let payload = String(fileName.dropFirst("voice_sample_".count))
            let components = payload.split(separator: "_", maxSplits: 1, omittingEmptySubsequences: true)

            if components.count == 2 {
                let customPayload = String(components[1]).split(separator: "__", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? ""
                let customName = customPayload
                    .replacingOccurrences(of: "_", with: " ")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if !customName.isEmpty {
                    return customName
                }
            }

            return "Voice Sample"
        }

        let cleaned = trimmedInput
            .replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: ".wav", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: ".m4a", with: "", options: .caseInsensitive)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? "Voice Sample" : cleaned
    }

    private func recordingNameForCloudMetadata(fromLocalFileName fileName: String) -> String {
        let title = recordingTitle(fromName: fileName, date: nil)
        return stripRecordingIndexPrefix(from: title)
    }

    private func applyDisplayIndex(to items: [RecordingItem]) -> [RecordingItem] {
        var indexed = items
        for idx in indexed.indices {
            let baseTitle = stripRecordingIndexPrefix(from: indexed[idx].title)
            indexed[idx].title = "\(idx + 1). \(baseTitle)"
        }
        return indexed
    }

    private func stripRecordingIndexPrefix(from title: String) -> String {
        let withoutLegacyPrefix = title.replacingOccurrences(
            of: "^Recording\\s+#\\d+\\s+[-•]\\s+",
            with: "",
            options: .regularExpression
        )
        return withoutLegacyPrefix.replacingOccurrences(
            of: "^\\d+\\.\\s+",
            with: "",
            options: .regularExpression
        )
    }

    // MARK: - Table View Data Source

    override func numberOfSections(in tableView: UITableView) -> Int {
        return 1
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return recordings.count
    }

    override func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        return 76
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(withIdentifier: RecordingCardCell.reuseIdentifier, for: indexPath) as? RecordingCardCell else {
            return UITableViewCell()
        }

        let recording = recordings[indexPath.row]
        let isCurrent = recording.id == currentlyPlayingRecordingId
        cell.configure(with: recording, isPlaying: isCurrent, isPaused: isPlaybackPaused)
        cell.onPlayTapped = { [weak self] in
            self?.playAudio(recording)
        }
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        playAudio(recordings[indexPath.row])
    }

    override func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        guard editingStyle == .delete else { return }
        deleteRecording(at: indexPath)
    }

    // MARK: - Empty State

    private func showEmptyState() {
        if emptyStateStack == nil {
            let icon = UIImageView(image: UIImage(systemName: "waveform.circle"))
            icon.tintColor = UIColor(red: 90/255, green: 108/255, blue: 128/255, alpha: 1)
            icon.contentMode = .scaleAspectFit
            icon.translatesAutoresizingMaskIntoConstraints = false
            icon.heightAnchor.constraint(equalToConstant: 56).isActive = true
            icon.widthAnchor.constraint(equalToConstant: 56).isActive = true

            let titleLabel = UILabel()
            titleLabel.text = "No Recordings Yet"
            titleLabel.textColor = .white
            titleLabel.font = .systemFont(ofSize: 22, weight: .semibold)
            titleLabel.textAlignment = .center

            let subtitleLabel = UILabel()
            subtitleLabel.text = "Record a voice sample and it will appear here."
            subtitleLabel.textColor = UIColor(red: 138/255, green: 153/255, blue: 169/255, alpha: 1)
            subtitleLabel.font = .systemFont(ofSize: 14, weight: .regular)
            subtitleLabel.textAlignment = .center
            subtitleLabel.numberOfLines = 0

            let stack = UIStackView(arrangedSubviews: [icon, titleLabel, subtitleLabel])
            stack.axis = .vertical
            stack.spacing = 12
            stack.alignment = .center
            stack.translatesAutoresizingMaskIntoConstraints = false

            view.addSubview(stack)
            NSLayoutConstraint.activate([
                stack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
                stack.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -40),
                stack.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 24),
                stack.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -24)
            ])

            emptyStateStack = stack
        }

        emptyStateStack?.isHidden = false
    }

    private func hideEmptyState() {
        emptyStateStack?.isHidden = true
    }

    private func updateEmptyState() {
        recordings.isEmpty ? showEmptyState() : hideEmptyState()
    }

    private func showError(_ message: String) {
        let alert = UIAlertController(title: "Error", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }

    // MARK: - Delete

    private func deleteRecording(at indexPath: IndexPath) {
        let recording = recordings[indexPath.row]

        Task { [weak self] in
            guard let self else { return }

            do {
                if self.currentlyPlayingRecordingId == recording.id {
                    self.stopPlayback()
                }

                let sourceFileName = self.normalizedSourceFileName(for: recording)
                var remotePaths = Set<String>()

                if let remotePath = recording.remotePath?.trimmingCharacters(in: .whitespacesAndNewlines), !remotePath.isEmpty {
                    remotePaths.insert(remotePath)
                }

                if let sourceFileName,
                   let authorId = await self.resolveCurrentAuthorId(),
                   let cloudSamples = try? await SupabaseDataService.shared.listVoiceSamples(authorId: authorId) {
                    for sample in cloudSamples {
                        let candidate = sample.sourceFileName?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                        if candidate == sourceFileName {
                            remotePaths.insert(sample.path)
                        }
                    }
                }

                if let localURL = recording.localURL {
                    try FileManager.default.removeItem(at: localURL)

                    if let authorId = await self.resolveCurrentAuthorId() {
                        let syncKey = "voice_sample_sync_\(authorId.uuidString)_\(localURL.lastPathComponent)"
                        UserDefaults.standard.removeObject(forKey: syncKey)
                    }
                }

                for remotePath in remotePaths {
                    try await SupabaseManager.shared.deleteFile(bucket: "voice-samples", path: remotePath)
                    await SupabaseDataService.shared.deleteVoiceRecordingMetadata(storagePath: remotePath)
                }

                await MainActor.run {
                    if let sourceFileName {
                        self.recordings.removeAll { self.normalizedSourceFileName(for: $0) == sourceFileName }
                    } else {
                        self.recordings.removeAll { $0.id == recording.id }
                    }
                    self.tableView.reloadData()
                    self.updateEmptyState()
                }
            } catch {
                await MainActor.run {
                    self.showError("Failed to delete recording.")
                }
            }
        }
    }

    // MARK: - Playback

    private func playAudio(_ recording: RecordingItem) {
        if currentlyPlayingRecordingId == recording.id {
            toggleCurrentPlayback()
            return
        }

        stopPlayback(clearSelection: false)
        currentlyPlayingRecordingId = recording.id
        isPlaybackPaused = false

        if let localURL = recording.localURL {
            playLocalAudio(localURL)
        } else if let remotePath = recording.remotePath {
            playRemoteAudio(path: remotePath, fallbackURL: recording.remoteURL)
        } else if let remoteURL = recording.remoteURL {
            playRemoteAudio(path: nil, fallbackURL: remoteURL)
        } else {
            currentlyPlayingRecordingId = nil
            showError("No playable audio source found.")
        }

        tableView.reloadData()
    }

    private func stopPlayback(clearSelection: Bool = true) {
        playbackTask?.cancel()
        playbackTask = nil
        audioPlayer?.stop()
        audioPlayer = nil
        streamPlayer?.pause()
        streamPlayer = nil
        if let observer = streamEndObserver {
            NotificationCenter.default.removeObserver(observer)
            streamEndObserver = nil
        }
        isPlaybackPaused = false
        if clearSelection {
            currentlyPlayingRecordingId = nil
        }
    }

    private func toggleCurrentPlayback() {
        if let audioPlayer {
            if audioPlayer.isPlaying {
                audioPlayer.pause()
                isPlaybackPaused = true
            } else {
                audioPlayer.play()
                isPlaybackPaused = false
            }
            tableView.reloadData()
            return
        }

        if let streamPlayer {
            if streamPlayer.timeControlStatus == .playing {
                streamPlayer.pause()
                isPlaybackPaused = true
            } else {
                streamPlayer.play()
                isPlaybackPaused = false
            }
            tableView.reloadData()
            return
        }

        currentlyPlayingRecordingId = nil
        isPlaybackPaused = false
        tableView.reloadData()
    }

    private func handlePlaybackDidFinish() {
        currentlyPlayingRecordingId = nil
        isPlaybackPaused = false
        audioPlayer = nil
        streamPlayer = nil
        if let observer = streamEndObserver {
            NotificationCenter.default.removeObserver(observer)
            streamEndObserver = nil
        }
        tableView.reloadData()
    }

    private func configurePlaybackSession() {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
        }
    }

    private func playLocalAudio(_ url: URL) {
        do {
            configurePlaybackSession()
            audioPlayer = try AVAudioPlayer(contentsOf: url)
            audioPlayer?.delegate = self
            audioPlayer?.prepareToPlay()
            audioPlayer?.play()
            isPlaybackPaused = false
            tableView.reloadData()
        } catch {
            currentlyPlayingRecordingId = nil
            showError("Failed to play local recording.")
            tableView.reloadData()
        }
    }

    private func playRemoteAudio(path: String?, fallbackURL: URL?) {
        playbackTask?.cancel()
        playbackTask = Task { [weak self] in
            guard let self else { return }
            configurePlaybackSession()

            if let path {
                do {
                    let data = try await SupabaseManager.shared.downloadFile(bucket: "voice-samples", path: path)
                    await MainActor.run {
                        do {
                            self.audioPlayer = try AVAudioPlayer(data: data)
                            self.audioPlayer?.delegate = self
                            self.audioPlayer?.prepareToPlay()
                            self.audioPlayer?.play()
                            self.isPlaybackPaused = false
                            self.tableView.reloadData()
                        } catch {
                            self.tryRemoteStreamFallback(fallbackURL)
                        }
                    }
                    return
                } catch {
                }
            }

            await MainActor.run {
                self.tryRemoteStreamFallback(fallbackURL)
            }
        }
    }

    private func tryRemoteStreamFallback(_ url: URL?) {
        guard let url else {
            currentlyPlayingRecordingId = nil
            showError("Failed to play cloud recording.")
            tableView.reloadData()
            return
        }

        let player = AVPlayer(url: url)
        streamPlayer = player
        player.play()
        isPlaybackPaused = false
        if let observer = streamEndObserver {
            NotificationCenter.default.removeObserver(observer)
            streamEndObserver = nil
        }
        streamEndObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: player.currentItem,
            queue: .main
        ) { [weak self] _ in
            self?.handlePlaybackDidFinish()
        }
        tableView.reloadData()
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        handlePlaybackDidFinish()
    }

    private func isCancelledRequest(_ error: Error) -> Bool {
        if error is CancellationError { return true }
        let nsError = error as NSError
        return nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled
    }

    private func normalizedSourceFileName(for item: RecordingItem) -> String? {
        if let source = item.remoteSourceFileName?.trimmingCharacters(in: .whitespacesAndNewlines), !source.isEmpty {
            return source.lowercased()
        }
        if let localName = item.localURL?.lastPathComponent.trimmingCharacters(in: .whitespacesAndNewlines), !localName.isEmpty {
            return localName.lowercased()
        }
        return nil
    }

    private func resolveCurrentAuthorId() async -> UUID? {
        guard let currentUser = UserDataModel.shared.getCurrentUser() else { return nil }

        let localAuthor = AuthorDataModel.shared.getAuthor(for: currentUser.id)
        if let author = try? await AuthorDataModelSupabase.shared.resolveBestAuthorMatch(
            for: currentUser,
            localAuthor: localAuthor,
            allowCreate: false
        ) {
            return author.id
        }

        return localAuthor?.id
    }
}

private final class RecordingCardCell: UITableViewCell {
    static let reuseIdentifier = "RecordingCardCell"

    var onPlayTapped: (() -> Void)?

    private let cardView = UIView()
    private let waveformIcon = UIImageView()
    private let titleLabel = UILabel()
    private let metaLabel = UILabel()
    private let playButton = UIButton(type: .system)
    private let separatorView = UIView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupUI()
    }

    private func setupUI() {
        backgroundColor = .clear
        selectionStyle = .none
        contentView.backgroundColor = .clear

        cardView.translatesAutoresizingMaskIntoConstraints = false
        cardView.backgroundColor = .clear

        waveformIcon.translatesAutoresizingMaskIntoConstraints = false
        waveformIcon.image = UIImage(systemName: "waveform")
        waveformIcon.tintColor = UIColor(red: 0/255, green: 183/255, blue: 147/255, alpha: 1)
        waveformIcon.contentMode = .scaleAspectFit

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.textColor = .white
        titleLabel.font = .systemFont(ofSize: 18, weight: .semibold)
        titleLabel.numberOfLines = 1

        metaLabel.translatesAutoresizingMaskIntoConstraints = false
        metaLabel.textColor = UIColor(red: 147/255, green: 162/255, blue: 180/255, alpha: 1)
        metaLabel.font = .systemFont(ofSize: 13, weight: .medium)

        playButton.translatesAutoresizingMaskIntoConstraints = false
        playButton.setImage(UIImage(systemName: "play.circle.fill"), for: .normal)
        playButton.tintColor = UIColor(red: 0/255, green: 183/255, blue: 147/255, alpha: 1)
        playButton.addTarget(self, action: #selector(playTapped), for: .touchUpInside)

        separatorView.translatesAutoresizingMaskIntoConstraints = false
        separatorView.backgroundColor = UIColor(red: 30/255, green: 38/255, blue: 44/255, alpha: 1)

        contentView.addSubview(cardView)
        cardView.addSubview(waveformIcon)
        cardView.addSubview(titleLabel)
        cardView.addSubview(metaLabel)
        cardView.addSubview(playButton)
        cardView.addSubview(separatorView)

        NSLayoutConstraint.activate([
            cardView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            cardView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            cardView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 0),
            cardView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: 0),

            waveformIcon.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 0),
            waveformIcon.centerYAnchor.constraint(equalTo: cardView.centerYAnchor),
            waveformIcon.widthAnchor.constraint(equalToConstant: 20),
            waveformIcon.heightAnchor.constraint(equalToConstant: 20),

            titleLabel.leadingAnchor.constraint(equalTo: waveformIcon.trailingAnchor, constant: 10),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: playButton.leadingAnchor, constant: -10),
            titleLabel.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 12),

            metaLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            metaLabel.trailingAnchor.constraint(lessThanOrEqualTo: playButton.leadingAnchor, constant: -10),
            metaLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 3),

            playButton.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: 0),
            playButton.centerYAnchor.constraint(equalTo: cardView.centerYAnchor),
            playButton.widthAnchor.constraint(equalToConstant: 28),
            playButton.heightAnchor.constraint(equalToConstant: 28),

            separatorView.leadingAnchor.constraint(equalTo: cardView.leadingAnchor),
            separatorView.trailingAnchor.constraint(equalTo: cardView.trailingAnchor),
            separatorView.bottomAnchor.constraint(equalTo: cardView.bottomAnchor),
            separatorView.heightAnchor.constraint(equalToConstant: 1)
        ])
    }

    func configure(with recording: RecordingItem, isPlaying: Bool, isPaused: Bool) {
        titleLabel.text = recording.title

        if let createdAt = recording.createdAt {
            let formatter = DateFormatter()
            formatter.dateStyle = .medium
            formatter.timeStyle = .short
            metaLabel.text = formatter.string(from: createdAt)
        } else {
            metaLabel.text = "Unknown date"
        }

        playButton.isEnabled = recording.canPlay
        playButton.alpha = recording.canPlay ? 1.0 : 0.45
        let iconName = (isPlaying && !isPaused) ? "pause.circle.fill" : "play.circle.fill"
        playButton.setImage(UIImage(systemName: iconName), for: .normal)
    }

    @objc private func playTapped() {
        onPlayTapped?()
    }
}
