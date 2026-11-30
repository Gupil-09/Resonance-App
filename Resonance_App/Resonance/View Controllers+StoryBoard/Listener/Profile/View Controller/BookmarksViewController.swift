//
//  BookmarksViewController.swift
//  Profile
//
//  Created by srishti on 26/11/25.
//

import UIKit

class BookmarksViewController: UITableViewController {
    
    // MARK: - Properties
    var bookmarks: [Bookmark] = []
    var audiobooksById: [UUID: ListenerAudiobook] = [:]

    
    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        
        loadData()
        
        tableView.separatorStyle = .none
        tableView.showsVerticalScrollIndicator = false
        tableView.reloadData()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        
        //  SYNC FROM SUPABASE to check if books were deleted from author side
        Task {
            do {
                _ = try await ListenerDataModelSupabase.shared.syncPublishedBooks()
                await MainActor.run {
                    self.loadData()
                    self.tableView.reloadData()
                }
            } catch {
                await MainActor.run {
                    self.loadData()
                    self.tableView.reloadData()
                }
            }
        }
    }
    
    
    // MARK: - Load Data
    private func loadData() {

        let listenerId = ListenerDataModel.shared.currentListenerId ?? UUID()
        bookmarks = ListenerDataModel.shared.getBookmarks(for: listenerId)

        audiobooksById.removeAll()

        let allBooks = ListenerDataModel.shared.getAllAudiobooks()
        for book in allBooks {
            audiobooksById[book.id] = book
            audiobooksById[book.bookId] = book
        }

        if let userId = UserDataModel.shared.getCurrentUser()?.id {
            let libraryBooks = ListenerDataModel.shared.getLibrary(for: userId).map(\.audiobook)
            for book in libraryBooks {
                audiobooksById[book.id] = book
                audiobooksById[book.bookId] = book
            }
        }

        // Remove bookmarks whose books no longer exist (e.g., author deleted the book).
        var cleaned: [Bookmark] = []
        for bookmark in bookmarks {
            if resolveAudiobook(for: bookmark) != nil {
                cleaned.append(bookmark)
            } else {
                ListenerDataModel.shared.deleteBookmark(bookmark.id)
            }
        }
        bookmarks = cleaned
    }
    
    
    // MARK: - TableView Structure
    override func numberOfSections(in tableView: UITableView) -> Int {
        return 2   // Section 0 = header, Section 1 = bookmark list
    }

    override func tableView(_ tableView: UITableView,
                            numberOfRowsInSection section: Int) -> Int {
        
        if section == 0 {
            return 2   // Row 0: SavedTitleCell, Row 1: SummaryCardCell
        }
        
        return bookmarks.count   // Dynamic bookmark rows
    }
    
    override func tableView(_ tableView: UITableView,
                            heightForRowAt indexPath: IndexPath) -> CGFloat {

        if indexPath.section == 0 {
            if indexPath.row == 0 { return 60 }          // SavedTitleCell
            if indexPath.row == 1 { return 120 }         // SummaryCardCell
        }

        return 170   //  FORCE BookmarkCell height (adjust as needed)
    }

    
    // MARK: - Cell Configuration
    override func tableView(_ tableView: UITableView,
                            cellForRowAt indexPath: IndexPath) -> UITableViewCell {

        
        if indexPath.section == 0 {
            
            if indexPath.row == 0 {
                return tableView.dequeueReusableCell(
                    withIdentifier: "SavedTitleCell",
                    for: indexPath
                )
            }

            if indexPath.row == 1 {
                let cell = tableView.dequeueReusableCell(
                    withIdentifier: "SummaryCardCell",
                    for: indexPath
                ) as! SummaryCardCell

                cell.totalBookmarksLabel.text = "\(bookmarks.count)"
                return cell
            }
        }
        
        

        
        
        // SECTION 1: BOOKMARK LIST
        
        let cell = tableView.dequeueReusableCell(
            withIdentifier: "BookmarkCell",
            for: indexPath
        ) as! BookmarkCell
        
        let bookmark = bookmarks[indexPath.row]
        let audiobook = resolveAudiobook(for: bookmark)

        cell.configure(with: bookmark, audiobook: audiobook)
        


        cell.onPlayTapped = { [weak self] in
            guard let self = self, let audiobook = audiobook else { return }
            self.navigateToNowPlaying(audiobook)
        }

        
        return cell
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
    
    // MARK: - Swipe to Delete
    override func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        guard editingStyle == .delete, indexPath.section == 1 else { return }
        
        let bookmarkToDelete = bookmarks[indexPath.row]
        
        // Show confirmation alert
        let alert = UIAlertController(
            title: "Delete Bookmark?",
            message: "Are you sure you want to delete this bookmark?",
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Delete", style: .destructive) { [weak self] _ in
            self?.deleteBookmark(bookmarkToDelete, at: indexPath)
        })
        
        present(alert, animated: true)
    }
    
    private func deleteBookmark(_ bookmark: Bookmark, at indexPath: IndexPath) {
        // Delete from data model (no need for listener ID)
        ListenerDataModel.shared.deleteBookmark(bookmark.id)
        
        
        // Remove from local array
        bookmarks.remove(at: indexPath.row)
        
        // Delete row with animation
        tableView.deleteRows(at: [indexPath], with: .fade)
        
        // Reload summary card to update count
        tableView.reloadRows(at: [IndexPath(row: 1, section: 0)], with: .none)
    }
    
    private func showAlert(message: String) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }

    private func resolveAudiobook(for bookmark: Bookmark) -> ListenerAudiobook? {
        if let directMatch = audiobooksById[bookmark.audiobookId] {
            return directMatch
        }

        if let published = ListenerDataModelSupabase.shared.cachedPublishedBooks.first(where: { $0.id == bookmark.audiobookId }) {
            if let mapped = audiobooksById[published.bookId] {
                return mapped
            }

            let genre = ListenerGenre(rawValue: published.genre) ?? .fiction
            var fallback = ListenerAudiobook(
                id: published.bookId,
                bookId: published.bookId,
                title: published.title,
                authorName: published.authorName,
                authorId: published.authorId,
                genre: genre,
                duration: published.totalDuration,
                description: published.bookDescription
            )
            fallback.coverImageURL = published.coverImageURL
            fallback.audioFileURL = published.audioFileURL
            return fallback
        }

        return nil
    }
}
