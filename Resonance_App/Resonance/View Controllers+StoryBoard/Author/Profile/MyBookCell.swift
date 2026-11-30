//
//  MyBookCell.swift
//  Resonance
//
//  Created by srishti  on 15/12/25.
//
import UIKit

protocol MyBookCellDelegate: AnyObject {
    func myBookCell(_ cell: MyBookCell, didTapPlayFor book: Book)
}

class MyBookCell: UITableViewCell {

    @IBOutlet weak var coverImageView: UIImageView!
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var genreLabel: UILabel!
    @IBOutlet weak var statusLabel: UILabel!
    @IBOutlet weak var listenersLabel: UILabel!
    @IBOutlet weak var ratingLabel: UILabel!
    @IBOutlet weak var durationLabel: UILabel!
    @IBOutlet weak var playButton: UIButton!
    @IBOutlet weak var progressView: UIProgressView!
    
    weak var delegate: MyBookCellDelegate?
    private var currentBook: Book?


    override func awakeFromNib() {
        super.awakeFromNib()

        // Avoid occasional constraint breaks during offscreen sizing passes.
        coverImageView?.constraints
            .filter { $0.firstAttribute == .height && $0.relation == .equal }
            .forEach { $0.priority = .defaultHigh }

        // Keep the cell compact and robust on smaller widths.
        titleLabel?.numberOfLines = 1
        titleLabel?.lineBreakMode = .byTruncatingTail
        titleLabel?.adjustsFontSizeToFitWidth = true
        titleLabel?.minimumScaleFactor = 0.85

        genreLabel?.numberOfLines = 1
        statusLabel?.numberOfLines = 1
        listenersLabel?.numberOfLines = 1
        ratingLabel?.numberOfLines = 1
        durationLabel?.numberOfLines = 1

        // Constrain text area to the left of play button so long titles never overlap controls.
        if let playButton = playButton {
            [titleLabel, genreLabel, statusLabel].forEach { label in
                guard let label = label else { return }
                let trailing = label.trailingAnchor.constraint(lessThanOrEqualTo: playButton.leadingAnchor, constant: -12)
                trailing.priority = .required
                trailing.isActive = true
            }
        }
    }

    func configure(with book: Book) {
            self.currentBook = book
            
            titleLabel.text = book.title
            
            // Show published date instead of genre
            if let publishedDate = book.publishedDate {
                let formatter = DateFormatter()
                formatter.dateStyle = .medium
                formatter.timeStyle = .none
                genreLabel.text = "Published: \(formatter.string(from: publishedDate))"
            } else {
                genreLabel.text = "Not published yet"
            }
            
            statusLabel.text = book.status.rawValue

            applyStatusStyle(book.status)

            // Stats (always visible now)
            listenersLabel.text = book.totalListeners.formatted()
            ratingLabel.text = book.averageRating > 0 ? String(format: "%.1f", book.averageRating) : "New"

            let chapterDuration = book.chapters.reduce(0.0) { $0 + max(0, $1.duration) }
            let audiobookDuration = book.audiobook?.totalDuration ?? 0
            let resolvedDuration = max(chapterDuration, audiobookDuration)
            durationLabel.text = resolvedDuration > 0 ? formatDuration(resolvedDuration) : "0m"

            // Load cover image from assets or file path
            loadCoverImage(for: book)
            
            // Configure play button based on status
            let isProcessing = (book.status == .processing)
            playButton?.isEnabled = !isProcessing
            playButton?.alpha = isProcessing ? 0.4 : 1.0
            playButton?.setImage(UIImage(systemName: "play.circle.fill"), for: .normal)
            
            // Progress view for processing books
            if isProcessing {
                progressView?.isHidden = false
                progressView?.progress = Float(book.progress)
            } else {
                progressView?.isHidden = true
            }
        }
        
        @IBAction func playButtonTapped(_ sender: UIButton) {
            guard let book = currentBook else { return }
            delegate?.myBookCell(self, didTapPlayFor: book)
        }
        
        private func loadCoverImage(for book: Book) {
            let remoteURL = book.coverImageURL?.trimmingCharacters(in: .whitespacesAndNewlines)
            let localPath = book.coverImagePath?.trimmingCharacters(in: .whitespacesAndNewlines)
            let bookId = book.id.uuidString
            let coverCandidates: [String?] = [
                remoteURL,
                localPath,
                "covers/\(bookId).jpg",
                "covers/Book_Cover_\(bookId).jpg",
                "\(bookId).jpg",
                "Book_Cover_\(bookId).jpg"
            ]

            coverImageView.tintColor = .systemGray3
            coverImageView.clipsToBounds = true
            coverImageView.setListenerCoverImage(
                fromCandidates: coverCandidates,
                placeholder: UIImage(systemName: "book.closed.fill"),
                contentMode: .scaleAspectFill
            )
        }

        
        private func applyStatusStyle(_ status: AuthorBookStatus) {

            switch status {

            case .published:
                statusLabel.textColor = .systemGreen

            case .ready:
                statusLabel.textColor = .systemTeal

            case .processing:
                statusLabel.textColor = .systemOrange

            default:
                // Hidden for draft/in-review (not shown in list)
                statusLabel.textColor = .clear
            }
        }

        
        private func formatDuration(_ seconds: TimeInterval) -> String {
            let hours = Int(seconds) / 3600
            let minutes = (Int(seconds) % 3600) / 60
            return "\(hours)h \(minutes)m"
        }
    }
