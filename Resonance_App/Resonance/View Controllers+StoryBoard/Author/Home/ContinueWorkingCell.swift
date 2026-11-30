import UIKit

// MARK: - Book Item for "Continue Working" section

/// A unified item that can represent either a Book or a Draft
struct ContinueWorkingItem {
    let bookId: UUID
    let title: String
    let chapterCount: Int
    let status: AuthorBookStatus
    let awaitingVerification: Bool
    let hasVerificationRecord: Bool
    let progress: Double
    let coverImageURL: String?
    let coverImagePath: String?
    let updatedAt: Date

    var isAdminApprovedDraft: Bool {
        status == .draft && !awaitingVerification && hasVerificationRecord
    }

    init(book: Book) {
        self.bookId = book.id
        self.title = book.title
        self.chapterCount = book.chapters.count
        self.status = book.status
        self.awaitingVerification = book.awaitingVerification
        self.hasVerificationRecord = book.verificationId != nil
        self.progress = book.progress
        self.coverImageURL = book.coverImageURL
        self.coverImagePath = book.coverImagePath
        self.updatedAt = book.updatedAt
    }

    init(draft: Draft) {
        self.bookId = draft.book.id
        self.title = draft.book.title
        self.chapterCount = draft.book.chapters.count
        self.status = draft.book.status
        self.awaitingVerification = draft.book.awaitingVerification
        self.hasVerificationRecord = draft.book.verificationId != nil
        self.progress = draft.progress
        self.coverImageURL = draft.book.coverImageURL
        self.coverImagePath = draft.book.coverImagePath
        self.updatedAt = draft.lastModified
    }
}

class ContinueWorkingCell: UITableViewCell {

    // MARK: - UI Components

    private let containerView: UIView = {
        let view = UIView()
        view.backgroundColor = UIColor(red: 44/255, green: 55/255, blue: 71/255, alpha: 1)
        view.layer.cornerRadius = 16
        view.layer.masksToBounds = true
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()

    private let coverImageView: UIImageView = {
        let iv = UIImageView()
        iv.contentMode = .scaleAspectFill
        iv.clipsToBounds = true
        iv.layer.cornerRadius = 10
        iv.backgroundColor = UIColor(red: 45/255, green: 55/255, blue: 72/255, alpha: 1)
        iv.translatesAutoresizingMaskIntoConstraints = false
        return iv
    }()

    private let statusBadge: UIView = {
        let v = UIView()
        v.layer.cornerRadius = 6
        v.translatesAutoresizingMaskIntoConstraints = false
        return v
    }()

    private let statusBadgeLabel: UILabel = {
        let label = UILabel()
        label.font = .systemFont(ofSize: 10, weight: .bold)
        label.textColor = .white
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()

    private let titleLabel: UILabel = {
        let label = UILabel()
        label.font = .systemFont(ofSize: 15, weight: .semibold)
        label.textColor = .white
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()

    private let subtitleLabel: UILabel = {
        let label = UILabel()
        label.font = .systemFont(ofSize: 12, weight: .regular)
        label.textColor = UIColor(red: 156/255, green: 163/255, blue: 175/255, alpha: 1)
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()


    private let chevronImageView: UIImageView = {
        let config = UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
        let iv = UIImageView(image: UIImage(systemName: "chevron.right", withConfiguration: config))
        iv.contentMode = .scaleAspectFit
        iv.translatesAutoresizingMaskIntoConstraints = false
        return iv
    }()

    // MARK: - Initialization

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupUI()
    }

    // MARK: - Setup

    private func setupUI() {
        backgroundColor = .clear
        selectionStyle = .none

        contentView.addSubview(containerView)

        containerView.addSubview(coverImageView)
        containerView.addSubview(titleLabel)
        containerView.addSubview(subtitleLabel)
        containerView.addSubview(chevronImageView)

        coverImageView.addSubview(statusBadge)
        statusBadge.addSubview(statusBadgeLabel)

        NSLayoutConstraint.activate([
            // Container fills cell with vertical padding
            containerView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 6),
            containerView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            containerView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            containerView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -6),

            // Cover image — fixed square, centered vertically
            coverImageView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 12),
            coverImageView.centerYAnchor.constraint(equalTo: containerView.centerYAnchor),
            coverImageView.widthAnchor.constraint(equalToConstant: 56),
            coverImageView.heightAnchor.constraint(equalToConstant: 56),

            // Status badge (pill at bottom of cover image)
            statusBadge.leadingAnchor.constraint(equalTo: coverImageView.leadingAnchor, constant: 4),
            statusBadge.trailingAnchor.constraint(equalTo: coverImageView.trailingAnchor, constant: -4),
            statusBadge.bottomAnchor.constraint(equalTo: coverImageView.bottomAnchor, constant: -4),
            statusBadge.heightAnchor.constraint(equalToConstant: 14),

            statusBadgeLabel.centerXAnchor.constraint(equalTo: statusBadge.centerXAnchor),
            statusBadgeLabel.centerYAnchor.constraint(equalTo: statusBadge.centerYAnchor),

            // Chevron — anchored to the right, vertically centered
            chevronImageView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -14),
            chevronImageView.centerYAnchor.constraint(equalTo: containerView.centerYAnchor),
            chevronImageView.widthAnchor.constraint(equalToConstant: 14),

            // Title
            titleLabel.topAnchor.constraint(equalTo: containerView.topAnchor, constant: 16),
            titleLabel.leadingAnchor.constraint(equalTo: coverImageView.trailingAnchor, constant: 12),
            titleLabel.trailingAnchor.constraint(equalTo: chevronImageView.leadingAnchor, constant: -8),

            // Subtitle (status text)
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 4),
            subtitleLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            subtitleLabel.trailingAnchor.constraint(equalTo: titleLabel.trailingAnchor),
            subtitleLabel.bottomAnchor.constraint(lessThanOrEqualTo: containerView.bottomAnchor, constant: -14),
        ])
    }

    // MARK: - Chevron colour palette (cycles by card position)
    private static let chevronColors: [UIColor] = [
        UIColor(red: 0/255,   green: 183/255, blue: 147/255, alpha: 1), // Teal
        UIColor(red: 255/255, green: 149/255, blue: 0/255,   alpha: 1), // Orange
        UIColor(red: 255/255, green: 82/255,  blue: 130/255, alpha: 1), // Rose/Pink
        UIColor(red: 90/255,  green: 160/255, blue: 255/255, alpha: 1), // Blue
        UIColor(red: 255/255, green: 214/255, blue: 10/255,  alpha: 1), // Yellow
    ]

    // MARK: - Configuration

    func configure(with item: ContinueWorkingItem, index: Int = 0) {
        titleLabel.text = item.title

        let accentColor: UIColor
        let statusText: String
        let subtitleText: String

        switch item.status {
        case .ready:
            accentColor = UIColor(red: 52/255, green: 199/255, blue: 89/255, alpha: 1) // Green
            statusText = "READY"
            subtitleText = "Ready for publishing"

        case .processing:
            accentColor = UIColor(red: 0/255, green: 183/255, blue: 147/255, alpha: 1) // Teal
            statusText = "PROCESSING"
            subtitleText = "Audiobook being generated"

        case .inReview:
            accentColor = UIColor(red: 255/255, green: 149/255, blue: 0/255, alpha: 1) // Orange
            statusText = "IN REVIEW"
            subtitleText = "Admin reviewing your submission"

        case .pendingApproval:
            accentColor = UIColor(red: 255/255, green: 149/255, blue: 0/255, alpha: 1) // Orange
            statusText = "PENDING APPROVAL"
            subtitleText = "Awaiting admin approval"

        case .draft:
            if item.isAdminApprovedDraft {
                accentColor = UIColor(red: 16/255, green: 185/255, blue: 129/255, alpha: 1) // Emerald
                statusText = "APPROVED"
                subtitleText = "Book approved by admin"
            } else {
                accentColor = UIColor(red: 138/255, green: 43/255, blue: 226/255, alpha: 1) // Purple
                let chapCount = item.chapterCount
                statusText = chapCount > 0 ? "DRAFT" : "PLANNING"
                subtitleText = chapCount > 0 ? "Draft review" : ""
            }

        case .published:
            accentColor = UIColor.systemGray
            statusText = "PUBLISHED"
            subtitleText = "Your book is live"
            
        case .rejected:
            accentColor = UIColor.systemRed
            statusText = "REJECTED"
            subtitleText = "Needs revision"
        }

        subtitleLabel.text = subtitleText
        subtitleLabel.isHidden = subtitleText.isEmpty

        // Chevron colour — distinct per card position
        chevronImageView.tintColor = ContinueWorkingCell.chevronColors[index % ContinueWorkingCell.chevronColors.count]

        // Status badge
        statusBadge.backgroundColor = accentColor.withAlphaComponent(0.85)
        statusBadgeLabel.text = statusText
        statusBadgeLabel.font = .systemFont(ofSize: 9, weight: .heavy)

        // Cover image - load actual cover or use placeholder
        let placeholderImage = UIImage(systemName: "book.fill")
        coverImageView.setListenerCoverImage(
            fromCandidates: [
                item.coverImageURL,
                item.coverImagePath,
                "covers/\(item.bookId.uuidString).jpg",
                "\(item.bookId.uuidString).jpg"
            ],
            placeholder: placeholderImage,
            contentMode: .scaleAspectFill
        )
        coverImageView.tintColor = accentColor.withAlphaComponent(0.6)
    }

    // Keep backward compat if other code calls configure(with book:)
    func configure(with book: Book) {
        configure(with: ContinueWorkingItem(book: book), index: 0)
    }
}
