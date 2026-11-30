
import UIKit

protocol BookCardTableViewCellDelegate: AnyObject {
    func bookCardCell(_ cell: BookCardTableViewCell, didTapActionFor book: Book)
}

class BookCardTableViewCell: UITableViewCell {

    @IBOutlet weak var containerView: UIView!
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var subtitleLabel: UILabel!
    @IBOutlet weak var progressView: UIProgressView!
    @IBOutlet weak var lastUpdatedLabel: UILabel!
    @IBOutlet weak var ctaButton: UIButton!
    @IBOutlet weak var coverImageView: UIImageView!
    // Optional outlets (may not be connected)
    @IBOutlet weak var statusBadgeView: UIView?
    @IBOutlet weak var horizontalMetaStack: UIStackView?
    @IBOutlet weak var statusLabel: UILabel?
    
    weak var delegate: BookCardTableViewCellDelegate?
    private var currentBook: Book?

    private enum Style {
        static let cardBackground = UIColor(red: 0.156, green: 0.204, blue: 0.274, alpha: 1.0)
        static let cardBorder = UIColor(red: 0.290, green: 0.368, blue: 0.474, alpha: 0.45)
        static let title = UIColor(white: 0.96, alpha: 1.0)
        static let subtitle = UIColor(red: 0.635, green: 0.718, blue: 0.808, alpha: 1.0)
        static let muted = UIColor(red: 0.530, green: 0.610, blue: 0.710, alpha: 1.0)
        static let accent = UIColor(red: 0.035, green: 0.663, blue: 0.635, alpha: 1.0)
        static let success = UIColor(red: 0.212, green: 0.807, blue: 0.390, alpha: 1.0)
        static let warning = UIColor(red: 0.585, green: 0.627, blue: 0.700, alpha: 1.0)
        static let danger = UIColor(red: 0.900, green: 0.300, blue: 0.330, alpha: 1.0)
    }

    override func awakeFromNib() {
        super.awakeFromNib()
        selectionStyle = .none
        applyBaseStyling()
        // Prevent hard-height conflicts during table view measurement passes.
        ctaButton.constraints
            .filter { $0.firstAttribute == .height && $0.relation == .equal }
            .forEach { $0.priority = .defaultHigh }
        ctaButton.addTarget(self, action: #selector(ctaButtonTapped), for: .touchUpInside)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        containerView.layer.shadowPath = UIBezierPath(
            roundedRect: containerView.bounds,
            cornerRadius: containerView.layer.cornerRadius
        ).cgPath
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        currentBook = nil
        coverImageView.image = UIImage(systemName: "book.closed.fill")
        coverImageView.accessibilityIdentifier = nil
    }

    private func applyBaseStyling() {
        backgroundColor = .clear
        contentView.backgroundColor = .clear

        containerView.backgroundColor = Style.cardBackground
        containerView.layer.cornerRadius = 18
        containerView.layer.borderWidth = 1
        containerView.layer.borderColor = Style.cardBorder.cgColor
        containerView.layer.shadowColor = UIColor.black.withAlphaComponent(0.40).cgColor
        containerView.layer.shadowOpacity = 1
        containerView.layer.shadowRadius = 12
        containerView.layer.shadowOffset = CGSize(width: 0, height: 8)
        containerView.layer.masksToBounds = false

        titleLabel.textColor = Style.title
        titleLabel.font = .systemFont(ofSize: 17, weight: .semibold)

        subtitleLabel.textColor = Style.subtitle
        subtitleLabel.font = .systemFont(ofSize: 14, weight: .regular)

        lastUpdatedLabel.textColor = Style.muted
        lastUpdatedLabel.font = .systemFont(ofSize: 12, weight: .medium)

        progressView.trackTintColor = Style.cardBorder.withAlphaComponent(0.45)
        progressView.progressTintColor = Style.accent
        progressView.layer.cornerRadius = 3
        progressView.clipsToBounds = true

        coverImageView.layer.cornerRadius = 14
        coverImageView.layer.borderWidth = 0.8
        coverImageView.layer.borderColor = UIColor.white.withAlphaComponent(0.12).cgColor
        coverImageView.clipsToBounds = true

        ctaButton.layer.cornerRadius = 12
        ctaButton.clipsToBounds = true
    }

    func configure(with book: Book) {
        currentBook = book
        titleLabel.text = book.title
        if book.awaitingVerification || book.status == .pendingApproval {
            subtitleLabel.text = "\(book.genre.rawValue)  Pending admin approval"
        } else if book.status == .rejected {
            if let reason = book.rejectionReason, !reason.isEmpty {
                subtitleLabel.text = "Rejected: \(reason)"
            } else {
                subtitleLabel.text = "\(book.genre.rawValue)  Rejected by admin"
            }
        } else {
            let chapterCount = book.chapters.count
            if chapterCount > 0 {
                let chapterText = chapterCount == 1 ? "1 chapter" : "\(chapterCount) chapters"
                subtitleLabel.text = "\(book.genre.rawValue)  \(chapterText)"
            } else {
                subtitleLabel.text = book.genre.rawValue
            }
        }
        
        // Load book cover image - prioritize Supabase URL over local path
        let remoteURL = book.coverImageURL?.trimmingCharacters(in: .whitespacesAndNewlines)
        let localPath = book.coverImagePath?.trimmingCharacters(in: .whitespacesAndNewlines)
        let coverCandidates: [String?] = [
            remoteURL,
            localPath,
            "covers/\(book.id.uuidString).jpg",
            "\(book.id.uuidString).jpg"
        ]
        
        coverImageView.contentMode = .scaleAspectFill
        coverImageView.clipsToBounds = true
        
        let placeholderConfig = UIImage.SymbolConfiguration(pointSize: 28, weight: .regular)
        let placeholder = UIImage(systemName: "book.closed.fill", withConfiguration: placeholderConfig)
        
        coverImageView.setListenerCoverImage(
            fromCandidates: coverCandidates,
            placeholder: placeholder,
            contentMode: .scaleAspectFill
        )

        if let statusBadgeView, let statusLabel {
            if book.awaitingVerification || book.status == .pendingApproval {
                statusBadgeView.isHidden = false
                statusBadgeView.backgroundColor = Style.warning
                statusLabel.text = "Pending Approval"
                statusLabel.textColor = .white
            } else if book.status == .rejected {
                statusBadgeView.isHidden = false
                statusBadgeView.backgroundColor = Style.danger
                statusLabel.text = "Rejected"
                statusLabel.textColor = .white
            } else {
                statusBadgeView.isHidden = true
                statusLabel.text = nil
            }
        }
        
        // Configure button based on book status
        configureButton(for: book)
        
        // Show progress for books being processed
        if book.status == .processing, let audiobook = book.audiobook {
            progressView.progress = Float(audiobook.generationProgress)
            progressView.isHidden = false
        } else {
            progressView.progress = Float(book.progress)
            progressView.isHidden = true
        }
        
        let df = DateFormatter()
        df.dateStyle = .medium
        df.timeStyle = .none
        lastUpdatedLabel.text = "Last modified " + df.string(from: book.updatedAt)

    }
    
    private func makeButtonConfiguration(
        title: String,
        background: UIColor,
        foreground: UIColor
    ) -> UIButton.Configuration {
        var config = UIButton.Configuration.filled()
        config.cornerStyle = .medium
        config.baseBackgroundColor = background
        config.baseForegroundColor = foreground
        config.title = title
        config.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 14, bottom: 10, trailing: 14)
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var outgoing = incoming
            outgoing.font = UIFont.systemFont(ofSize: 14, weight: .semibold)
            return outgoing
        }
        return config
    }

    private func configureButton(for book: Book) {
        switch book.status {
        case .draft:
            if book.awaitingVerification {
                ctaButton.configuration = makeButtonConfiguration(
                    title: "Pending Approval",
                    background: Style.warning,
                    foreground: .white
                )
                ctaButton.isHidden = false
                ctaButton.isEnabled = false
            } else {
                ctaButton.configuration = makeButtonConfiguration(
                    title: "Review",
                    background: Style.accent,
                    foreground: .white
                )
                ctaButton.isHidden = false
                ctaButton.isEnabled = true
            }

        case .pendingApproval:
            ctaButton.configuration = makeButtonConfiguration(
                title: "Pending Approval",
                background: Style.warning,
                foreground: .white
            )
            ctaButton.isHidden = false
            ctaButton.isEnabled = false
            
        case .inReview, .processing:
            ctaButton.configuration = makeButtonConfiguration(
                title: "Processing...",
                background: Style.warning,
                foreground: .white
            )
            ctaButton.isHidden = false
            ctaButton.isEnabled = false
            
        case .ready:
            ctaButton.configuration = makeButtonConfiguration(
                title: "Listen",
                background: Style.success,
                foreground: .white
            )
            ctaButton.isHidden = false
            ctaButton.isEnabled = true
            
        case .published:
            ctaButton.configuration = makeButtonConfiguration(
                title: "Published",
                background: UIColor.systemBlue,
                foreground: .white
            )
            ctaButton.isHidden = false
            ctaButton.isEnabled = true
            
        case .rejected:
            ctaButton.configuration = makeButtonConfiguration(
                title: "Create New Entry",
                background: Style.danger,
                foreground: .white
            )
            ctaButton.isHidden = false
            ctaButton.isEnabled = true
        }

        ctaButton.alpha = ctaButton.isEnabled ? 1.0 : 0.78
    }
    
    @objc private func ctaButtonTapped() {
        guard let book = currentBook else { return }
        delegate?.bookCardCell(self, didTapActionFor: book)
    }
}
