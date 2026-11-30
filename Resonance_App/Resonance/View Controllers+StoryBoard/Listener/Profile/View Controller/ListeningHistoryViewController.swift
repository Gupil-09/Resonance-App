//
//  ListeningHistoryViewController.swift
//  Profile
//
//  Created by srishti  on 26/11/25.
//

import UIKit

class ListeningHistoryViewController: UITableViewController {

    // MARK: - Data Properties
    var currentUser: User?
    var currentListener: Listener?
    var libraryItems: [LibraryItem] = []

    // MARK: - View Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()

        reloadLocalData()
        tableView.reloadData()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reloadLocalData()
        tableView.reloadData()
    }

    // MARK: - Table Structure
    override func numberOfSections(in tableView: UITableView) -> Int {
        return 3   // 0 = Title, 1 = Stats, 2 = Books
    }

    override func tableView(_ tableView: UITableView,
                            numberOfRowsInSection section: Int) -> Int {

        switch section {
        case 0:
            return 1   // SavedTitleCell
        case 1:
            return 1   // StatCell
        case 2:
            return libraryItems.count   // REAL book cells
        default:
            return 0
        }
    }

    // MARK: - Cell For Row
    override func tableView(_ tableView: UITableView,
                            cellForRowAt indexPath: IndexPath) -> UITableViewCell {

        switch indexPath.section {

        // SECTION 0: SavedTitleCell
        case 0:
            let cell = tableView.dequeueReusableCell(withIdentifier: "SavedTitleCell", for: indexPath)
            return cell

        // SECTION 1: StatCell
        case 1:
            let cell = tableView.dequeueReusableCell(withIdentifier: "StatCell", for: indexPath) as! StatCell

            let dataModel = ListenerDataModel.shared
            let totalSeconds = dataModel.totalListeningTimeAllTime()
            let formattedTime = formatTime(totalSeconds)

            let booksPlayed = libraryItems.filter { $0.progress > 0 || $0.isFinished }.count

            cell.configure(
                totalTime: formattedTime,
                booksPlayed: booksPlayed
            )
          

            return cell

        // SECTION 2: BookCell
        case 2:
            let cell = tableView.dequeueReusableCell(withIdentifier: "LHBookCell", for: indexPath) as! LHBookCell

            let item = libraryItems[indexPath.row]
            cell.configure(with: item)
            
            // Handle play button tap
            cell.onPlayTapped = { [weak self] in
                self?.navigateToNowPlaying(item.audiobook)
            }

            return cell

        default:
            return UITableViewCell()
        }
    }

    // MARK: - Row Heights
    override func tableView(_ tableView: UITableView,
                            heightForRowAt indexPath: IndexPath) -> CGFloat {

        switch indexPath.section {
        case 0: return 60      // SavedTitleCell
        case 1: return 140     // StatCell
        case 2: return 170     // BookCell
        default: return 44
        }
    }

    // MARK: - Time Conversion Helper
    func formatTime(_ seconds: TimeInterval) -> String {
        let hours = Int(seconds) / 3600
        let minutes = (Int(seconds) % 3600) / 60
        return "\(hours)h \(minutes)m"
    }
    
    // MARK: - Table Selection
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        // Selection disabled - use play button
    }
    
    // MARK: - Swipe Actions
    override func tableView(_ tableView: UITableView,
                            trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath)
    -> UISwipeActionsConfiguration? {
        
        // Only allow delete in section 2 (books)
        guard indexPath.section == 2 else { return nil }
        
        let deleteAction = UIContextualAction(style: .destructive,
                                              title: "Delete") { [weak self] (_, _, completion) in
            guard let self = self else {
                completion(false)
                return
            }
            
            let item = self.libraryItems[indexPath.row]
            
            // Remove from data model
            ListenerDataModel.shared.removeFromLibrary(item.audiobook.id)
            
            // Remove all bookmarks for this audiobook
            let bookmarks = ListenerDataModel.shared.getBookmarks(for: item.audiobook.id)
            for bookmark in bookmarks {
                ListenerDataModel.shared.deleteBookmark(bookmark.id)
            }
            
            // Remove from local array
            self.libraryItems.remove(at: indexPath.row)
            
            // Update table
            tableView.deleteRows(at: [indexPath], with: .automatic)
            
            // Update stats if listener exists
            if let listener = self.currentListener {
                self.currentListener = ListenerDataModel.shared.getListener(for: listener.id)
                tableView.reloadSections(IndexSet(integer: 1), with: .automatic)
            }
            
            completion(true)
        }
        
        return UISwipeActionsConfiguration(actions: [deleteAction])
    }
    
    // MARK: - Navigation
    func navigateToNowPlaying(_ book: ListenerAudiobook) {
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        
        if let vc = storyboard.instantiateViewController(
            withIdentifier: "NowPlayingViewController"
        ) as? NowPlayingViewController {
            
            vc.audiobook = book
            vc.experienceMode = .pureNarration
            vc.modalPresentationStyle = .fullScreen
            present(vc, animated: true)
        }
    }

    private func reloadLocalData() {
        currentUser = UserDataModel.shared.getCurrentUser()
        guard let currentUser else { return }
        currentListener = ListenerDataModel.shared.getListener(for: currentUser.id)
        libraryItems = ListenerDataModel.shared.getLibrary(for: currentUser.id)
    }
}
