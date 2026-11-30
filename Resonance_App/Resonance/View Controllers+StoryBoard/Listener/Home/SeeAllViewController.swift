//
//  SeeAllViewController.swift
//  Resonance_player
//
//  Created by Ramanjot Singh on 19/11/25.
//

import UIKit

class SeeAllViewController: UIViewController {
    
    // MARK: - Outlets
    @IBOutlet weak var tableView: UITableView!
    @IBOutlet weak var searchBar: UISearchBar!
    
    // MARK: - Properties
    var titleText: String?
    var audiobooks: [ListenerAudiobook] = []
    private var filteredAudiobooks: [ListenerAudiobook] = []
    private var isSearching = false
    
    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        
        navigationItem.title = titleText
        filteredAudiobooks = audiobooks
        
        tableView.delegate = self
        tableView.dataSource = self
        // Cell is now loaded from storyboard prototype - no need to register
        
        searchBar.delegate = self
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }
    
    // MARK: - Navigation
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        if segue.identifier == "showBookDetailFromSeeAll",
           let dest = segue.destination as? BookDetailViewController,
           let audiobook = sender as? ListenerAudiobook {
            dest.audiobook = audiobook
        }
    }
}

// MARK: - UITableView DataSource & Delegate
extension SeeAllViewController: UITableViewDataSource, UITableViewDelegate {
    
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return filteredAudiobooks.count
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "AudiobookTableCell", for: indexPath) as! AudiobookTableViewCell
        let audiobook = filteredAudiobooks[indexPath.row]
        cell.configure(with: audiobook)
        return cell
    }
    
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let audiobook = filteredAudiobooks[indexPath.row]
        
        // Use storyboard segue
        performSegue(withIdentifier: "showBookDetailFromSeeAll", sender: audiobook)
    }
}

// MARK: - UISearchBar Delegate
extension SeeAllViewController: UISearchBarDelegate {
    
    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        if searchText.isEmpty {
            isSearching = false
            filteredAudiobooks = audiobooks
        } else {
            isSearching = true
            let lowercased = searchText.lowercased()
            filteredAudiobooks = audiobooks.filter {
                $0.title.lowercased().contains(lowercased) ||
                $0.authorName.lowercased().contains(lowercased) ||
                $0.genre.rawValue.lowercased().contains(lowercased)
            }
        }
        tableView.reloadData()
    }
    
    func searchBarCancelButtonClicked(_ searchBar: UISearchBar) {
        searchBar.text = ""
        searchBar.resignFirstResponder()
        isSearching = false
        filteredAudiobooks = audiobooks
        tableView.reloadData()
    }
}
