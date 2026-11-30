//
//  BookCell.swift
//  Search
//
//  Created by srishti  on 24/11/25.
//

import UIKit

class BookCell: UITableViewCell {

    @IBOutlet weak var containerView: UIView!
    @IBOutlet weak var bookCoverImageView: UIImageView!
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var authorLabel: UILabel!
    @IBOutlet weak var detailsLabel: UILabel!
    @IBOutlet weak var playButton: UIButton!
    
    var onPlayTapped: (() -> Void)?
    private var audiobook: ListenerAudiobook?
    
    override func awakeFromNib() {
        super.awakeFromNib()
        
        // Remove selection style
        selectionStyle = .none
        
        // Add target for play button
        playButton.addTarget(self, action: #selector(playButtonTapped(_:)), for: .touchUpInside)
    }
    
    override func layoutSubviews() {
        super.layoutSubviews()
        
        // Style book cover as rectangular with rounded corners
        bookCoverImageView.layer.cornerRadius = 8
        bookCoverImageView.clipsToBounds = true
        bookCoverImageView.contentMode = .scaleAspectFill
    }
    
    func configure(with audiobook: ListenerAudiobook, durationFormatter: (TimeInterval) -> String) {
        self.audiobook = audiobook
        
        titleLabel.text = audiobook.title
        authorLabel.text = audiobook.authorName
        
        let durationString = durationFormatter(audiobook.duration)
        let ratingString: String
        if audiobook.reviewCount > 0 && audiobook.rating > 0 {
            ratingString = String(format: "%.1f", audiobook.rating)
        } else {
            ratingString = "New"
        }
        detailsLabel.text = "\(audiobook.genre.rawValue) • \(durationString) •  \(ratingString)"
        
        bookCoverImageView.backgroundColor = UIColor(white: 0.2, alpha: 1.0)
        bookCoverImageView.setListenerCoverImage(fromCandidates: audiobook.coverImageCandidates)
    }
    
    
    @IBAction func playButtonTapped(_ sender: UIButton) {
        onPlayTapped?()
    }
}
