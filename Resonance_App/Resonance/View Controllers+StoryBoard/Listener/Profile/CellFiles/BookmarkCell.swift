//
//  BookmarkCell.swift
//  Profile
//
//  Created by srishti  on 03/12/25.
//

import UIKit


class BookmarkCell: UITableViewCell {
    
   
    var onPlayTapped: (() -> Void)?
    
    // MARK: - IBOutlets (Connect these in Storyboard)
    @IBOutlet weak var coverImageView: UIImageView!
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var authorLabel: UILabel!
    @IBOutlet weak var chapterLabel: UILabel!
    @IBOutlet weak var noteLabel: UILabel!
    //@IBOutlet weak var timeLabel: UILabel!
    //@IBOutlet weak var createdAtLabel: UILabel!
    
    @IBOutlet weak var playButton: UIButton!
    @IBOutlet weak var bookmarkButton: UIButton!

    
    

       
       @IBAction func playButtonPressed(_ sender: UIButton) {
           onPlayTapped?()
       }
    
    // MARK: - Configure Cell
    func configure(with bookmark: Bookmark, audiobook: ListenerAudiobook?) {
        
        
        if let title = audiobook?.title, !title.isEmpty {
            titleLabel.text = title
        } else if !bookmark.audiobookTitle.isEmpty {
            titleLabel.text = bookmark.audiobookTitle
        } else {
            titleLabel.text = "Unknown Title"
        }
        authorLabel.text = audiobook?.authorName ?? ""
        
        
        chapterLabel.text = "Chapter \(bookmark.chapterIndex + 1)"
        
        
        if let note = bookmark.note, !note.isEmpty {
            noteLabel.text = "\"\(note)\""
        } else {
            noteLabel.text = ""
        }
        
        
        
        
        let placeholder = UIImage(named: "placeholderCover") ?? UIImage(systemName: "book.closed.fill")
        var candidates: [String?] = [audiobook?.coverImageURL]
        if let id = audiobook?.id ?? audiobook?.bookId {
            candidates.append("covers/\(id.uuidString).jpg")
        }
        coverImageView.setListenerCoverImage(fromCandidates: candidates, placeholder: placeholder)
    }
    
    
    // MARK: - Time format (HH:MM:SS)
    private func formatTime(_ seconds: TimeInterval) -> String {
        let hrs = Int(seconds) / 3600
        let mins = (Int(seconds) % 3600) / 60
        let secs = Int(seconds) % 60
        return String(format: "%d:%02d:%02d", hrs, mins, secs)
    }
    
    
    // MARK: - Time Ago Formatter
    private func timeAgo(from date: Date) -> String {
        let seconds = Int(Date().timeIntervalSince(date))

        if seconds < 60 { return "\(seconds)s ago" }

        let minutes = seconds / 60
        if minutes < 60 { return "\(minutes)m ago" }

        let hours = minutes / 60
        if hours < 24 { return "\(hours)h ago" }

        let days = hours / 24
        if days < 7 { return "\(days)d ago" }

        let weeks = days / 7
        return "\(weeks)w ago"
    }

    
 
}
