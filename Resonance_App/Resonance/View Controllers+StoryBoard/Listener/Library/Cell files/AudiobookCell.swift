//
//  AudiobookCell.swift
//  Library
//
//  Created by srishti  on 20/11/25.
//

import UIKit

class AudiobookCell: UITableViewCell {
    
    // MARK: - Outlets
    @IBOutlet weak var containerView: UIView!
    @IBOutlet weak var coverImageView: UIImageView!
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var authorLabel: UILabel!
    @IBOutlet weak var progressView: UIProgressView!
    @IBOutlet weak var progressLabel: UILabel!
    @IBOutlet weak var playButton: UIButton!
    
    // Callbacks
    var playAction: (() -> Void)?
    var deleteAction: (() -> Void)?
    
    private var audiobook: ListenerAudiobook?
    
    // Download indicator badge
    private var downloadBadge: UIImageView?
    
    // MARK: - Lifecycle
    override func awakeFromNib() {
        super.awakeFromNib()
       // selectionStyle = .none
        //backgroundColor = .clear
        //contentView.backgroundColor = .clear

        coverImageView.contentMode = .scaleAspectFill
        coverImageView.layer.cornerRadius = 8
        coverImageView.layer.masksToBounds = true
        
        setupDownloadBadge()
    }
    
    // MARK: - Configuration
    func configure(
        with audiobook: ListenerAudiobook,
        progress: Double,
        playAction: (() -> Void)? = nil,
        deleteAction: (() -> Void)? = nil
    ) {
        self.audiobook = audiobook
        self.playAction = playAction
        self.deleteAction = deleteAction
        
        titleLabel.text = audiobook.title
        authorLabel.text = audiobook.authorName
        
        let progressPercent = Int(progress * 100)
        progressView.progress = Float(progress)
        progressLabel.text = "\(progressPercent)% complete"
        
        
        // Update download badge
        updateDownloadBadge(for: audiobook)
    }
    
    // MARK: - Download Badge
    
    private func setupDownloadBadge() {
        // Create download badge (positioned in top-left corner of cover image)
        let badge = UIImageView()
        badge.translatesAutoresizingMaskIntoConstraints = false
        badge.contentMode = .scaleAspectFit
        badge.backgroundColor = .clear
        badge.tintColor = UIColor(red: 0.2, green: 0.8, blue: 0.8, alpha: 1.0) // Teal to match app theme
        badge.isHidden = true
        
        // Add subtle shadow for better visibility
        badge.layer.shadowColor = UIColor.black.cgColor
        badge.layer.shadowOffset = CGSize(width: 0, height: 1)
        badge.layer.shadowRadius = 2
        badge.layer.shadowOpacity = 0.5
        
        if let containerView = containerView, let coverImageView = coverImageView {
            containerView.addSubview(badge)
            
            NSLayoutConstraint.activate([
                badge.topAnchor.constraint(equalTo: coverImageView.topAnchor, constant: 4),
                badge.leadingAnchor.constraint(equalTo: coverImageView.leadingAnchor, constant: 4),
                badge.widthAnchor.constraint(equalToConstant: 24),
                badge.heightAnchor.constraint(equalToConstant: 24)
            ])
        }
        
        downloadBadge = badge
    }
    
    private func updateDownloadBadge(for audiobook: ListenerAudiobook) {
        let downloadManager = AudiobookDownloadManager.shared
        let dataModel = ListenerDataModel.shared
        
        // App theme color
        let tealColor = UIColor(red: 0.2, green: 0.8, blue: 0.8, alpha: 1.0)
        
        // Check if downloaded
        if downloadManager.isDownloaded(bookId: audiobook.bookId) {
            // Show polished circle icon
            let config = UIImage.SymbolConfiguration(pointSize: 20, weight: .medium)
            downloadBadge?.image = UIImage(systemName: "arrow.down.circle", withConfiguration: config)
            downloadBadge?.tintColor = tealColor
            downloadBadge?.backgroundColor = .clear
            downloadBadge?.isHidden = false
        } else if let download = dataModel.getDownload(for: audiobook.bookId) {
            // Show status based on download state
            let config = UIImage.SymbolConfiguration(pointSize: 20, weight: .medium)
            switch download.status {
            case .downloading, .queued:
                downloadBadge?.image = UIImage(systemName: "arrow.down.circle", withConfiguration: config)
                downloadBadge?.tintColor = .systemBlue
                downloadBadge?.backgroundColor = .clear
                downloadBadge?.isHidden = false
            case .paused:
                downloadBadge?.image = UIImage(systemName: "pause.circle", withConfiguration: config)
                downloadBadge?.tintColor = .systemOrange
                downloadBadge?.backgroundColor = .clear
                downloadBadge?.isHidden = false
            case .failed:
                downloadBadge?.image = UIImage(systemName: "exclamationmark.triangle", withConfiguration: config)
                downloadBadge?.tintColor = .systemRed
                downloadBadge?.backgroundColor = .clear
                downloadBadge?.isHidden = false
            case .completed:
                downloadBadge?.image = UIImage(systemName: "arrow.down.circle", withConfiguration: config)
                downloadBadge?.tintColor = tealColor
                downloadBadge?.backgroundColor = .clear
                downloadBadge?.isHidden = false
            }
        } else {
            // Not downloaded, hide badge
            downloadBadge?.isHidden = true
        }
        // Load cover image
        loadCoverImage(from: audiobook.coverImageURL)
    }
    
    // MARK: - Actions
    @IBAction func playButtonTapped(_ sender: UIButton) {
        playAction?()
    }
    
//    @objc private func moreButtonTapped() {
//        showOptionsMenu()
//    }
    
    private func showOptionsMenu() {
        let alert = UIAlertController(title: nil, message: nil, preferredStyle: .actionSheet)
        alert.overrideUserInterfaceStyle = .dark
        
        // Remove from library option
        alert.addAction(UIAlertAction(title: " Remove from Library", style: .destructive) { [weak self] _ in
            self?.deleteAction?()
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        // Present from the view controller
//        if let viewController = findViewController() {
//            if let popoverController = alert.popoverPresentationController {
//                popoverController.sourceView = moreButton
//                popoverController.sourceRect = moreButton.bounds
//            }
//            viewController.present(alert, animated: true)
//        }
    }
    
    
    
    private func loadCoverImage(from urlString: String?) {
        let candidates = audiobook?.coverImageCandidates ?? [urlString]
        coverImageView.setListenerCoverImage(fromCandidates: candidates)
    }
    
    override func prepareForReuse() {
        super.prepareForReuse()
        playAction = nil
        deleteAction = nil
        audiobook = nil
        coverImageView.image = nil
    }
}
