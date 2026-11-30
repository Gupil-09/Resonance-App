//
//  DownloadCell.swift
//  Profile
//
//  Created by srishti  on 09/12/25.
//

import UIKit
import Foundation

class DownloadCell: UITableViewCell {

    // MARK: - IBOutlets
    @IBOutlet weak var coverImageView: UIImageView!
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var authorLabel: UILabel!
    @IBOutlet weak var detailsLabel: UILabel!
    @IBOutlet weak var downloadDateLabel: UILabel!

    @IBOutlet weak var progressView: UIProgressView!
    @IBOutlet weak var percentLabel: UILabel!
    @IBOutlet weak var moreButton: UIButton!
    @IBOutlet weak var playButton: UIButton!

    
    var onMoreTapped: (() -> Void)?
    var onPlayTapped: (() -> Void)?

    @IBAction func moreButtonTapped(_ sender: UIButton) {
        onMoreTapped?()
    }
    
    @IBAction func playButtonTapped(_ sender: UIButton) {
        onPlayTapped?()
    }
    
    // MARK: - Configure Cell
    func configure(download: Download, audiobook: ListenerAudiobook?) {
        
        // Title + Author
        titleLabel.text = audiobook?.title
        authorLabel.text = audiobook?.authorName
        
        // Duration + File Size
        let sizeMB = Double(download.fileSize) / (1024 * 1024)
        let duration = audiobook?.duration ?? 0
        detailsLabel.text = "\(formatDuration(duration)) • \(String(format: "%.0f MB", sizeMB))"
        
        
        // Download Date
        downloadDateLabel.text = "Downloaded \(formatDate(download.downloadedAt))"
        
        // Progress
        progressView.progress = Float(download.progress)
        percentLabel.text = "\(Int(download.progress * 100))%"
        
        
        
        if let imagePath = audiobook?.coverImageURL, !imagePath.isEmpty {
            let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            let imageURL = documentsURL.appendingPathComponent(imagePath)
            
            if FileManager.default.fileExists(atPath: imageURL.path),
               let image = UIImage(contentsOfFile: imageURL.path) {
                coverImageView.image = image
            } else if let image = UIImage(named: imagePath) {
                coverImageView.image = image
            } else {
                coverImageView.image = UIImage(named: "placeholderCover")
            }
        } else {
            coverImageView.image = UIImage(named: "placeholderCover")
        }
       

        
    }
    // MARK: - Helpers
    
    private func formatDuration(_ duration: TimeInterval) -> String {
        let safeDuration = duration.isFinite ? duration : 0
        let hours = Int(safeDuration) / 3600
        let minutes = (Int(safeDuration) % 3600) / 60
        return "\(hours)h \(minutes)m"
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter.string(from: date)
    }
    
    private func loadImage(urlString: String) {
        guard let url = URL(string: urlString) else {
            coverImageView.image = UIImage(named: "placeholder")
            return
        }

        if let data = try? Data(contentsOf: url),
           let image = UIImage(data: data) {
            coverImageView.image = image
        } else {
            coverImageView.image = UIImage(named: "placeholder")
        }
    }

}
