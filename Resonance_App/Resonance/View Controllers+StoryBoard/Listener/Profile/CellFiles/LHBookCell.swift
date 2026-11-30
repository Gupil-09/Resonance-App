//
//  BookCell.swift
//  Profile
//
//  Created by srishti  on 10/12/25.
//

import UIKit

class LHBookCell: UITableViewCell {

    // MARK: - Outlets (match EXACTLY with storyboard)
    @IBOutlet weak var containerView: UIView!
    @IBOutlet weak var coverImageView: UIImageView!
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var authorLabel: UILabel!
    @IBOutlet weak var progressLabel: UILabel!
    @IBOutlet weak var progressView: UIProgressView!
    @IBOutlet weak var playButton: UIButton!
    @IBOutlet weak var listenedLabel: UILabel!
    @IBOutlet weak var timeAgoLabel: UILabel!

    
    var onPlayTapped: (() -> Void)?

    override func awakeFromNib() {
        super.awakeFromNib()
        // Add target for play button
        playButton.addTarget(self, action: #selector(playButtonAction), for: .touchUpInside)
    }

    @objc private func playButtonAction() {
        onPlayTapped?()
    }
    
    // MARK: - Configure Cell Using Real Data
    func configure(with item: LibraryItem) {

        // Title & Author
        titleLabel.text = item.audiobook.title
        authorLabel.text = item.audiobook.authorName

        // Progress
        let percent = Int(item.progress * 100)
        progressLabel.text = "\(percent)% complete"
        progressView.progress = Float(item.progress)

        // Time labels
        let listenedSeconds = max(item.currentPosition, item.audiobook.duration * item.progress)
        listenedLabel.text = "Listened \(formatTime(listenedSeconds))"
        timeAgoLabel.text = formatTimeAgo(item.lastListened)

        let placeholder = UIImage(named: "placeholderCover") ?? UIImage(systemName: "book.closed.fill")
        coverImageView.setListenerCoverImage(fromCandidates: item.audiobook.coverImageCandidates, placeholder: placeholder)
    }


    
    // MARK: - Helper Formatters

    private func formatTime(_ seconds: TimeInterval) -> String {
        let h = Int(seconds) / 3600
        let m = (Int(seconds) % 3600) / 60
        return "\(h)h \(m)m"
    }

    private func formatTimeAgo(_ date: Date) -> String {
        let days = Int(Date().timeIntervalSince(date)) / 86400
        if days == 0 { return "Today" }
        if days == 1 { return "1 day ago" }
        return "\(days) days ago"
    }
}
