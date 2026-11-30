//
//  AudiobookTableViewCell.swift
//  Resonance_player
//
//  Created by Ramanjot Singh on 19/11/25.
//


import UIKit

class AudiobookTableViewCell: UITableViewCell {
    
    // Outlets connected from storyboard
    @IBOutlet weak var containerView: UIView!
    @IBOutlet weak var coverImageView: UIImageView!
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var authorLabel: UILabel!
    @IBOutlet weak var genreLabel: UILabel!
    @IBOutlet weak var durationLabel: UILabel!
    @IBOutlet weak var ratingLabel: UILabel!
    @IBOutlet weak var playButton: UIButton!
    
    var onPlayTapped: (() -> Void)?
    
    override func awakeFromNib() {
        super.awakeFromNib()
        
        // Add target for play button
        playButton?.addTarget(self, action: #selector(playButtonTapped(_:)), for: .touchUpInside)
    }
    
    @IBAction func playButtonTapped(_ sender: UIButton) {
        onPlayTapped?()
    }
    
    func configure(with audiobook: ListenerAudiobook) {
        titleLabel.text = audiobook.title
        authorLabel.text = audiobook.authorName
        genreLabel.text = audiobook.genre.rawValue
        
        let safeDuration = audiobook.duration.isFinite ? audiobook.duration : 0
        let hours = Int(safeDuration) / 3600
        let minutes = (Int(safeDuration) % 3600) / 60
        if hours > 0 {
            durationLabel.text = "\(hours)h \(minutes)m"
        } else {
            durationLabel.text = "\(minutes)m"
        }
        
        if audiobook.reviewCount > 0 && audiobook.rating > 0 {
            ratingLabel.text = String(format: " %.1f", audiobook.rating)
        } else {
            ratingLabel.text = " New"
        }
        
        coverImageView.setListenerCoverImage(fromCandidates: audiobook.coverImageCandidates)
    }
}
