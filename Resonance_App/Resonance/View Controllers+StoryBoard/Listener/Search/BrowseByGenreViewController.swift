//
//  BrowseByGenreViewController.swift
//  Resonance
//
//  Created by Ramanjot Singh on 10/12/25.
//

import UIKit

class BrowseByGenreViewController: UITableViewController {
    
    // MARK: - Properties
    var selectedGenre: ListenerGenre?
    var sourceAudiobooks: [ListenerAudiobook] = []
    private var audiobooks: [ListenerAudiobook] = []
    
    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.title = selectedGenre?.rawValue ?? "Genre"
        loadData()
    }
    
    private func loadData() {
        guard let genre = selectedGenre else {
            audiobooks = []
            tableView.reloadData()
            return
        }

        let booksToFilter: [ListenerAudiobook]
        if sourceAudiobooks.isEmpty {
            booksToFilter = ListenerDataModel.shared.getAllAudiobooks()
        } else {
            // Keep genre browse consistent with the exact data shown on Search screen.
            booksToFilter = sourceAudiobooks
        }

        audiobooks = booksToFilter.filter { $0.genre == genre }.shuffled()  // Shuffle genre results for variety
        tableView.reloadData()
    }
}

// MARK: - Table View Data Source
extension BrowseByGenreViewController {
    
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        if audiobooks.isEmpty {
            return 1 // Show "No records found" message
        }
        return audiobooks.count
    }
    
    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        // Show "No records found" if empty
        if audiobooks.isEmpty {
            let cell = UITableViewCell(style: .default, reuseIdentifier: "NoRecordsCell")
            cell.textLabel?.text = "No Records Found"
            cell.textLabel?.textAlignment = .center
            cell.textLabel?.textColor = .systemGray
            cell.textLabel?.font = UIFont.systemFont(ofSize: 18, weight: .medium)
            cell.backgroundColor = .clear
            cell.selectionStyle = .none
            return cell
        }
        
        let cell = tableView.dequeueReusableCell(withIdentifier: "AudiobookTableCell", for: indexPath) as! AudiobookTableViewCell
        let audiobook = audiobooks[indexPath.row]
        cell.configure(with: audiobook)

        // Force full metadata visibility on genre browse cards.
        let author = audiobook.authorName.trimmingCharacters(in: .whitespacesAndNewlines)
        cell.authorLabel?.isHidden = false
        cell.authorLabel?.alpha = 1.0
        cell.authorLabel?.text = author.isEmpty ? "Unknown Author" : author

        cell.genreLabel?.isHidden = false
        cell.genreLabel?.alpha = 1.0
        cell.genreLabel?.text = audiobook.genre.rawValue
        
        cell.onPlayTapped = { [weak self] in
            self?.navigateToNowPlaying(audiobook)
        }
        
        return cell
    }
    
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        
        // Don't navigate if it's the "No records" cell
        if audiobooks.isEmpty {
            return
        }
        
        let audiobook = audiobooks[indexPath.row]
        navigateToDetail(audiobook)
    }
    
    // MARK: - Navigation
    private func navigateToDetail(_ audiobook: ListenerAudiobook) {
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        if let detailVC = storyboard.instantiateViewController(withIdentifier: "BookDetailViewController") as? BookDetailViewController {
            detailVC.audiobook = audiobook
            navigationController?.pushViewController(detailVC, animated: true)
        }
    }
    
    private func navigateToNowPlaying(_ audiobook: ListenerAudiobook) {
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        if let vc = storyboard.instantiateViewController(withIdentifier: "NowPlayingViewController") as? NowPlayingViewController {
            vc.audiobook = audiobook
            vc.experienceMode = .pureNarration
            vc.modalPresentationStyle = .fullScreen
            present(vc, animated: true)
        }
    }
}
