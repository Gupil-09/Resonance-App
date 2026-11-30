//
//  ChaptersViewController.swift
//  Resonance_player
//
//  Created by Ramanjot Singh on 19/11/25.
//

import UIKit

class ChaptersViewController: UIViewController {
    
    // MARK: - Outlets
    @IBOutlet weak var tableView: UITableView!
    
    // MARK: - Properties
    var audiobook: ListenerAudiobook!
    weak var delegate: ChaptersSelectionDelegate?
    var currentChapterIndex: Int = 0  // Track currently playing chapter
    
    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Chapters"
        setupTableView()
        setupCloseButton()
        
        // Get current chapter from AudioPlayerManager if available
        if AudioPlayerManager.shared.isCurrentlyPlaying() {
            // The current chapter info is in the player manager
            currentChapterIndex = AudioPlayerManager.shared.getCurrentChapterIndex()
        }
    }
    
    // MARK: - Setup
    private func setupTableView() {
        tableView?.delegate = self
        tableView?.dataSource = self
        tableView?.rowHeight = 60
        tableView?.estimatedRowHeight = 60
        tableView?.separatorStyle = .none
    }
    
    private func setupCloseButton() {
        let closeButton = UIBarButtonItem(barButtonSystemItem: .close, target: self, action: #selector(closeTapped))
        navigationItem.leftBarButtonItem = closeButton
    }
    
    @objc private func closeTapped() {
        dismiss(animated: true)
    }
    
    // MARK: - Helpers
    private func formatTime(_ t: TimeInterval) -> String {
        let totalSeconds = Int(t)
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
}

// MARK: - UITableView DataSource & Delegate
extension ChaptersViewController: UITableViewDataSource, UITableViewDelegate {
    
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return audiobook.chapters.count
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "ChapterCell", for: indexPath)
        let chapter = audiobook.chapters[indexPath.row]
        
        // Format: "Chapter 1: Title"
        let chapterNumber = indexPath.row + 1
        cell.textLabel?.text = "Chapter \(chapterNumber): \(chapter.title)"
        cell.textLabel?.font = UIFont.systemFont(ofSize: 16, weight: .medium)
        
        // Show duration
        cell.detailTextLabel?.text = formatTime(chapter.duration)
        cell.detailTextLabel?.font = UIFont.systemFont(ofSize: 14, weight: .regular)
        cell.detailTextLabel?.textColor = .systemGray
        
        // Highlight currently playing chapter
        if indexPath.row == currentChapterIndex {
            cell.backgroundColor = UIColor.systemTeal.withAlphaComponent(0.2)
            cell.textLabel?.textColor = .systemTeal
        } else {
            cell.backgroundColor = .clear
            cell.textLabel?.textColor = .label
        }
        
        return cell
    }
    
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let chapter = audiobook.chapters[indexPath.row]
        delegate?.didSelectChapter(chapter)
    }
}
