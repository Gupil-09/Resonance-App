//
//  MyLibraryTableViewController.swift
//  Library
//
//  Created by srishti  on 20/11/25.
//

import UIKit

class MyLibraryTableViewController: UITableViewController {
    
    //  Properties
    private let dataModel = ListenerDataModel.shared
    private let userDataModel = UserDataModel.shared
    private var currentListener: Listener?
    private var currentUser: User?
    private var libraryItems: [LibraryItem] = []
    private var selectedSegment: Int = 0 // 0: All, 1: Downloaded, 2: Completed
    private var downloadObservers: [NSObjectProtocol] = []
    
    //  Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        loadData()
        setupDownloadObservers()
    }
    
    deinit {
        for observer in downloadObservers {
            NotificationCenter.default.removeObserver(observer)
        }
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        
        //  SYNC LIBRARY FROM SUPABASE
        Task {
            do {
                _ = try await ListenerDataModelSupabase.shared.getLibrary()
                
                // TODO: Merge Supabase library with local ListenerDataModel if needed
                // For now, just refresh the UI
                await MainActor.run {
                    self.refreshData()
                }
            } catch {
                // Still load local data if Supabase fails
                await MainActor.run {
                    self.refreshData()
                }
            }
        }
    }
    
    //  Data Loading (Using Current User)
    private func loadData() {
        currentUser = userDataModel.getCurrentUser()
        
        guard let user = currentUser else {
            showLoginAlert()
            return
        }
        
        currentListener = getCurrentListener(for: user)
        refreshLibraryItems()
    }
    
    private func getCurrentListener(for user: User) -> Listener? {
        if let existingListener = dataModel.getListener(for: user.id) {
            return existingListener
        } else {
            let newListener = Listener(userId: user.id)
            dataModel.createListener(newListener)
            return newListener
        }
    }
    
    private func showLoginAlert() {
        let alert = UIAlertController(
            title: "Not Logged In",
            message: "Please log in to view your library",
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
    
    private func refreshData() {
        refreshLibraryItems()
        tableView.reloadData()
    }
    
    private func refreshLibraryItems() {
        guard let userId = currentUser?.id else { return }
        switch selectedSegment {
        case 0:
            libraryItems = dataModel.getLibrary(for: userId)
        case 1:
            libraryItems = dataModel.getLibraryByCategory(category: "Downloaded", for: userId)
        case 2:
            libraryItems = dataModel.getLibraryByCategory(category: "Completed", for: userId)
        default:
            libraryItems = dataModel.getLibrary(for: userId) 
        }
    }
    // Table View Data Source
    override func numberOfSections(in tableView: UITableView) -> Int {
        return 2
    }
    
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return (section == 0) ? 2 : libraryItems.count
    }
    
    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        
        if indexPath.section == 0 {
            if indexPath.row == 0 {
                let cell = tableView.dequeueReusableCell(
                    withIdentifier: "StatsCell",
                    for: indexPath
                ) as! StatsTableViewCell
                
                configureStatsCell(cell)
                return cell
                
            } else {
                let cell = tableView.dequeueReusableCell(
                    withIdentifier: "SegmentedControlCell",
                    for: indexPath
                ) as! SegmentedControlCell
                
                configureSegmentedControlCell(cell)
                return cell
            }
        }
        
        let cell = tableView.dequeueReusableCell(
            withIdentifier: "AudiobookCell",
            for: indexPath
        ) as! AudiobookCell
        
        configureAudiobookCell(cell, at: indexPath)
        return cell
    }
    
    //  Cell Configuration
    private func configureStatsCell(_ cell: StatsTableViewCell) {
        guard let userId = currentUser?.id else { return }

        let total = dataModel.getLibrary(for: userId).count
        let downloaded = dataModel.getLibraryByCategory(category: "Downloaded", for: userId).count
        let completed = dataModel.getLibraryByCategory(category: "Completed", for: userId).count

        cell.configure(total: total, downloaded: downloaded, finished: completed)
    }

    
    private func configureSegmentedControlCell(_ cell: SegmentedControlCell) {
        cell.setSelectedSegment(selectedSegment)
        
        cell.onSegmentChanged = { [weak self] index in
            self?.selectedSegment = index
            self?.refreshLibraryItems()
            self?.tableView.reloadSections(IndexSet(integer: 1), with: .automatic)
        }
    }
    
    private func configureAudiobookCell(_ cell: AudiobookCell, at indexPath: IndexPath) {
        
        let item = libraryItems[indexPath.row]
        let book = item.audiobook
        
        cell.configure(
            with: book,
            progress: item.progress,
            playAction: { [weak self] in self?.playAudiobook(book) },
            //deleteAction: { [weak self] in self?.removeFromLibrary(at: indexPath) }
        )
    }
    
    //  Playback / Delete
    private func playAudiobook(_ audiobook: ListenerAudiobook) {
        navigateToNowPlaying(audiobook: audiobook)
    }
    
//    private func removeFromLibrary(at indexPath: IndexPath) {
//        let item = libraryItems[indexPath.row]
//        let audiobook = item.audiobook
//        
//        let alert = UIAlertController(
//            title: "Remove from Library",
//            message: "Are you sure you want to remove \"\(audiobook.title)\"?",
//            preferredStyle: .alert
//        )
//        
//        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
//        
//        alert.addAction(UIAlertAction(title: "Remove", style: .destructive) { [weak self] _ in
//            guard let self = self else { return }
//            
//            self.dataModel.removeFromLibrary(audiobook.id)
//            self.libraryItems.remove(at: indexPath.row)
//            
//            self.tableView.deleteRows(at: [indexPath], with: .fade)
//            self.tableView.reloadSections(IndexSet(integer: 0), with: .none)
//        })
//        
//        present(alert, animated: true)
//    }
    
    // Helpers
    private func formatTimeAgo(from date: Date) -> String {
        let now = Date()
        let components = Calendar.current.dateComponents([.hour, .day], from: date, to: now)
        
        if let days = components.day, days > 0 { return "\(days) day(s) ago" }
        if let hours = components.hour, hours > 0 { return "\(hours) hour(s) ago" }
        
        return "Just now"
    }
    
    //  TableView Delegate
    override func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        
        if indexPath.section == 0 {
            return (indexPath.row == 0) ? 200 : 50
        }
        
        return 136
    }
    
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        
        tableView.deselectRow(at: indexPath, animated: true)
        
        guard indexPath.section == 1 else { return }
        let audiobook = libraryItems[indexPath.row].audiobook
        navigateToBookDetail(audiobook: audiobook)
    }
    
    override func tableView(_ tableView: UITableView,
                            canEditRowAt indexPath: IndexPath) -> Bool {
        
        //  Do NOT allow swipe on stats or segmented control
        if indexPath.section == 0 {
            return false
        }
        
        //  Allow swipe delete for library items
        return true
    }

    
    override func tableView(_ tableView: UITableView,
                            commit editingStyle: UITableViewCell.EditingStyle,
                            forRowAt indexPath: IndexPath) {
        
        if editingStyle == .delete {
            
            let item = libraryItems[indexPath.row]
            let audiobook = item.audiobook
            
            // Remove from data model
            dataModel.removeFromLibrary(audiobook.id)
            
            // Remove from local array
            libraryItems.remove(at: indexPath.row)
            
            // Delete row animation
            tableView.deleteRows(at: [indexPath], with: .automatic)
            
            // Update stats cell
            tableView.reloadSections(IndexSet(integer: 0), with: .none)
        }
    }
    
    override func tableView(_ tableView: UITableView,
                            trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        
        // Only for library items
        guard indexPath.section == 1 else { return nil }
        
        let item = libraryItems[indexPath.row]
        let audiobook = item.audiobook
        
        var actions: [UIContextualAction] = []
        
        // For downloaded books: show delete download action
        // For non-downloaded books: show remove from library action
        if AudiobookDownloadManager.shared.isDownloaded(bookId: audiobook.bookId) {
            // Delete downloaded files (keeps book in library)
            let deleteDownloadAction = UIContextualAction(style: .destructive, title: nil) { [weak self] _, _, completion in
                self?.confirmDeleteDownload(audiobook: audiobook, completion: completion)
            }
            deleteDownloadAction.backgroundColor = .systemRed
            deleteDownloadAction.image = UIImage(systemName: "trash.fill")
            actions.append(deleteDownloadAction)
        } else {
            // Remove from library entirely
            let deleteAction = UIContextualAction(style: .destructive, title: nil) { [weak self] _, _, completion in
                self?.removeFromLibrary(audiobook: audiobook, at: indexPath)
                completion(true)
            }
            deleteAction.backgroundColor = .systemRed
            deleteAction.image = UIImage(systemName: "trash.fill")
            actions.append(deleteAction)
        }
        
        return UISwipeActionsConfiguration(actions: actions)
    }
    
    private func confirmDeleteDownload(audiobook: ListenerAudiobook, completion: @escaping (Bool) -> Void) {
        let alert = UIAlertController(
            title: "Delete Download?",
            message: "This will remove the downloaded audiobook from your device. The book will remain in your library.",
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "Delete", style: .destructive) { [weak self] _ in
            AudiobookDownloadManager.shared.deleteDownloadedFiles(for: audiobook.bookId)
            self?.refreshData()
            completion(true)
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in
            completion(false)
        })
        
        present(alert, animated: true)
    }
    
    private func removeFromLibrary(audiobook: ListenerAudiobook, at indexPath: IndexPath) {
        // Remove from data model
        dataModel.removeFromLibrary(audiobook.id)
        
        // Remove from local array
        libraryItems.remove(at: indexPath.row)
        
        // Delete row animation
        tableView.deleteRows(at: [indexPath], with: .automatic)
        
        // Update stats cell
        tableView.reloadSections(IndexSet(integer: 0), with: .none)
    }

    
    // Navigation
    private func navigateToBookDetail(audiobook: ListenerAudiobook) {
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        if let vc = storyboard.instantiateViewController(
            withIdentifier: "BookDetailViewController"
        ) as? BookDetailViewController {
            
            vc.audiobook = audiobook
            navigationController?.pushViewController(vc, animated: true)
        }
    }
    
    private func navigateToNowPlaying(audiobook: ListenerAudiobook) {
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        if let vc = storyboard.instantiateViewController(
            withIdentifier: "NowPlayingViewController"
        ) as? NowPlayingViewController {
            
            vc.audiobook = audiobook
            vc.modalPresentationStyle = .fullScreen
            present(vc, animated: true)
        }
    }
    
    // MARK: - Download Observers
    
    private func setupDownloadObservers() {
        // Observe download completion
        let completedObserver = NotificationCenter.default.addObserver(
            forName: .downloadCompleted,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshData()
        }
        downloadObservers.append(completedObserver)
        
        // Observe download progress for stats update
        let progressObserver = NotificationCenter.default.addObserver(
            forName: .downloadProgressUpdated,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            // Only reload stats cell, not entire table
            self?.tableView.reloadRows(at: [IndexPath(row: 0, section: 0)], with: .none)
        }
        downloadObservers.append(progressObserver)
    }
}
