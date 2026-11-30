//
//  AudiobookCollectionViewCell.swift
//  Resonance_player
//
//  Created by Ramanjot Singh on 19/11/25.
//

import UIKit

class AudiobookCollectionViewCell: UICollectionViewCell {
    
    @IBOutlet weak var coverImageView: UIImageView!
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var authorLabel: UILabel!
    @IBOutlet weak var genreLabel: UILabel!
    @IBOutlet weak var durationLabel: UILabel?
    @IBOutlet weak var ratingLabel: UILabel!
    @IBOutlet weak var progressView: UIProgressView!
//    @IBOutlet weak var playButton: UIButton?
    
    var isHorizontalLayout = false
    var aspectRatioConstraint: NSLayoutConstraint?
    var progressHeightConstraint: NSLayoutConstraint?
    
    override func prepareForReuse() {
        super.prepareForReuse()
        
        // Reset all views to default state to prevent cell reuse issues
        coverImageView?.image = nil
        titleLabel?.text = nil
        titleLabel?.numberOfLines = 2
        authorLabel?.text = nil
        authorLabel?.numberOfLines = 1
        genreLabel?.text = nil
        genreLabel?.numberOfLines = 1
        durationLabel?.text = nil
        durationLabel?.numberOfLines = 1
        ratingLabel?.text = nil
        ratingLabel?.numberOfLines = 1
        progressView?.isHidden = true
        progressView?.progress = 0
//        playButton?.isHidden = true
        
        // Remove aspect ratio constraint
        if let constraint = aspectRatioConstraint {
            coverImageView?.removeConstraint(constraint)
            aspectRatioConstraint = nil
        }
        
        // Reset all labels to visible state - they will be configured properly in configure()
        if let authorLabel = authorLabel {
            authorLabel.isHidden = false
            authorLabel.alpha = 1.0
        }
        if let genreLabel = genreLabel {
            genreLabel.isHidden = false
            genreLabel.alpha = 1.0
        }
        if let durationLabel = durationLabel {
            durationLabel.isHidden = false
            durationLabel.alpha = 1.0
        }
        if let ratingLabel = ratingLabel {
            ratingLabel.isHidden = false
            ratingLabel.alpha = 1.0
        }
    }
    
    func configure(with audiobook: ListenerAudiobook, progress: Double? = nil, horizontalLayout: Bool = false, for section: DashboardSection) {
        isHorizontalLayout = horizontalLayout
//        playButton?.isHidden = !horizontalLayout
        
        // Remove existing aspect ratio constraint
        if let constraint = aspectRatioConstraint {
            coverImageView?.removeConstraint(constraint)
        }
        
        // Apply aspect ratio based on section
        let multiplier: CGFloat
        switch section {
        case .trending, .recommended:
            multiplier = 2.0/3.0  // Portrait book cover (2:3)
        case .featured, .popular:
            multiplier = 2.0/3.0  // Portrait book cover (2:3) for featured and popular
        case .recentlyAdded, .continueListening:
            multiplier = 2.0/3.0  // Portrait book cover (2:3)
        }
        
        guard let imageView = coverImageView else { return }
        aspectRatioConstraint = imageView.widthAnchor.constraint(equalTo: imageView.heightAnchor, multiplier: multiplier)
        aspectRatioConstraint?.priority = UILayoutPriority(999)  // non-required so labels can breathe
        aspectRatioConstraint?.isActive = true

        // Give labels room when the cell gets taller/wider (Popular has a larger card)
        // so the runtime line doesn't get compressed away.
        imageView.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        imageView.setContentHuggingPriority(.defaultLow, for: .vertical)
        durationLabel?.setContentCompressionResistancePriority(.required, for: .vertical)
        durationLabel?.setContentHuggingPriority(.required, for: .vertical)
        
        // Configure title based on section - Trending gets 1 line to ensure duration shows
        titleLabel?.text = audiobook.title
        titleLabel?.numberOfLines = (section == .trending) ? 1 : 2
        titleLabel?.isHidden = false
        // Lower title priority for trending to prevent it from pushing duration out
        if section == .trending {
            titleLabel?.setContentCompressionResistancePriority(.defaultHigh, for: .vertical)
        } else {
            titleLabel?.setContentCompressionResistancePriority(.required, for: .vertical)
        }
        
        // Always show author name
        authorLabel?.text = audiobook.authorName
        authorLabel?.numberOfLines = 1
        authorLabel?.isHidden = false
        
        coverImageView?.setListenerCoverImage(
            fromCandidates: audiobook.coverImageCandidates,
            placeholder: nil,
            contentMode: .scaleAspectFit
        )
        
        let durationText = TimeInterval(audiobook.duration).formattedDuration()
        
        // Always show rating (even if 0, show as New) - FORCE VISIBLE
        if audiobook.rating > 0 {
            if section == .popular {
                // Make runtime prominent for Popular This Week
                ratingLabel?.text = String(format: " %.1f | %@", audiobook.rating, durationText)
            } else {
                ratingLabel?.text = String(format: " %.1f", audiobook.rating)
            }
        } else {
            ratingLabel?.text = section == .popular ? " New | \(durationText)" : " New"
        }
        ratingLabel?.numberOfLines = 1
        ratingLabel?.isHidden = false
        ratingLabel?.setContentCompressionResistancePriority(.required, for: .vertical)
        
        // Always show genre
        genreLabel?.text = audiobook.genre.displayName
        genreLabel?.isHidden = false
        
        // Show duration - ALWAYS visible for Trending to ensure it never disappears
        durationLabel?.text = durationText
        if section == .trending {
            // For Trending section, always show duration with highest priority
            durationLabel?.isHidden = false
            durationLabel?.setContentCompressionResistancePriority(.required, for: .vertical)
            durationLabel?.setContentHuggingPriority(.defaultHigh, for: .vertical)
        } else {
            // For Popular, avoid duplicate (it's in the rating label)
            durationLabel?.isHidden = section == .popular
        }
        
        // Show progress if available and only for Continue Listening section
        if let progress = progress, section == .continueListening {
            progressView?.isHidden = false
            progressView?.progress = Float(progress)
        } else {
            progressView?.isHidden = true
        }
    }
}

// MARK: - Helper Extensions
extension TimeInterval {
    func formattedDuration() -> String {
        let hours = Int(self) / 3600
        let minutes = (Int(self) % 3600) / 60
        
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }
}

extension ListenerGenre {
    var displayName: String {
        switch self {
        case .fiction: return "Fiction"
        case .nonFiction: return "Non-Fiction"
        case .mystery: return "Mystery"
        case .thriller: return "Thriller"
        case .romance: return "Romance"
        case .sciFi: return "Sci-Fi"
        case .fantasy: return "Fantasy"
        case .biography: return "Biography"
        case .selfHelp: return "Self-Help"
        case .philosophy: return "Philosophy"
        case .crime: return "Crime"
        case .memoir: return "Memoir"
        case .adventure: return "Adventure"
        }
    }
}
