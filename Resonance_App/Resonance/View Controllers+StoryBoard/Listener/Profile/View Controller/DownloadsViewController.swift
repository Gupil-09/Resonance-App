//
//  DownloadsViewController.swift
//  Profile
//
//  Created by srishti  on 26/11/25.
//

import UIKit

class DownloadsViewController: UITableViewController {

    var downloads: [Download] = []
    var audiobooksById: [UUID: ListenerAudiobook] = [:]

    override func viewDidLoad() {
        super.viewDidLoad()

//        tableView.separatorStyle = .none
//        tableView.showsVerticalScrollIndicator = false

        loadDownloads()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        
        // Sync downloads with library to ensure consistency
        ListenerDataModel.shared.syncDownloadsWithLibrary()
        
        // Reload data
        loadDownloads()
    }

    // MARK: - Data Loading
    func loadDownloads() {
        
        // Load persisted listener downloads from local model.
        downloads = ListenerDataModel.shared.getDownloads()

        // Load all audiobooks
        let allBooks = ListenerDataModel.shared.getAllAudiobooks()
        for book in allBooks {
            audiobooksById[book.id] = book
        }

        tableView.reloadData()
    }

    // MARK: - TableView DataSource
    override func tableView(_ tableView: UITableView,
                            numberOfRowsInSection section: Int) -> Int {
        return downloads.count
    }

    override func tableView(_ tableView: UITableView,
                            cellForRowAt indexPath: IndexPath)
    -> UITableViewCell {
        
        let cell = tableView.dequeueReusableCell(
            withIdentifier: "DownloadCell",
            for: indexPath
        ) as! DownloadCell

        let download = downloads[indexPath.row]
        let audiobook = audiobooksById[download.audiobookId]

        cell.configure(download: download, audiobook: audiobook)

        cell.onPlayTapped = { [weak self] in
            guard
                let self = self,
                let currentIndexPath = tableView.indexPath(for: cell),
                currentIndexPath == indexPath
            else { return }

            let download = self.downloads[currentIndexPath.row]
            guard let audiobook = self.audiobooksById[download.audiobookId] else { return }

            self.navigateToNowPlaying(audiobook)
        }

        return cell
    }

    // MARK: - TableView Delegate
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)

        let download = downloads[indexPath.row]
        guard let audiobook = audiobooksById[download.audiobookId] else { return }
        navigateToNowPlaying(audiobook)
    }
    override func tableView(_ tableView: UITableView,
                            trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath)
    -> UISwipeActionsConfiguration? {

        let deleteAction = UIContextualAction(style: .destructive,
                                              title: "Delete") { (_, _, completion) in
            
            let download = self.downloads[indexPath.row]
            self.downloads.removeAll { $0.id == download.id }
            tableView.deleteRows(at: [indexPath], with: .automatic)
            
            completion(true)
        }

        return UISwipeActionsConfiguration(actions: [deleteAction])
    }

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

}
