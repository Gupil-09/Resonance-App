//
//  ChapterTableViewCell.swift
//  Resonance
//
//  Created by Ramanjot Singh on 19/11/25.
//

import UIKit

class ChapterTableViewCell: UITableViewCell {
    
    @IBOutlet weak var containerView: UIView!
    @IBOutlet weak var numberLabel: UILabel!
    @IBOutlet weak var chapterTitleLabel: UILabel!
    @IBOutlet weak var durationLabel: UILabel!
    @IBOutlet weak var playButton: UIButton!

    var onPlayTapped: (() -> Void)?

    override func awakeFromNib() {
        super.awakeFromNib()

        chapterTitleLabel?.numberOfLines = 2
        chapterTitleLabel?.lineBreakMode = .byTruncatingTail

        durationLabel?.numberOfLines = 1
        durationLabel?.lineBreakMode = .byClipping

        chapterTitleLabel?.setContentCompressionResistancePriority(.required, for: .vertical)
        chapterTitleLabel?.setContentHuggingPriority(.defaultLow, for: .vertical)
        durationLabel?.setContentCompressionResistancePriority(.required, for: .vertical)
        durationLabel?.setContentHuggingPriority(.required, for: .vertical)

        // Keep duration within the container when titles wrap to two lines.
        if let durationLabel = durationLabel, let containerView = containerView {
            let bottomConstraint = durationLabel.bottomAnchor.constraint(lessThanOrEqualTo: containerView.bottomAnchor, constant: -8)
            bottomConstraint.priority = .required
            bottomConstraint.isActive = true
        }

        playButton?.addTarget(self, action: #selector(handlePlayButtonTapped), for: .touchUpInside)
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        onPlayTapped = nil
    }
    
    func configure(chapterNumber: Int, title: String, duration: String) {
        numberLabel?.text = "\(chapterNumber)"
        chapterTitleLabel?.text = title
        durationLabel?.text = duration
    }

    @objc private func handlePlayButtonTapped() {
        onPlayTapped?()
    }
}
