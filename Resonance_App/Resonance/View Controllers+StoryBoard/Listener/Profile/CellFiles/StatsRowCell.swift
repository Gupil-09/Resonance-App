//
//  StatsRowCell.swift
//  Profile
//
//  Created by srishti  on 26/11/25.
//

import UIKit

class StatsRowCell: UITableViewCell {
    
    // MARK: - Outlets
    @IBOutlet weak var booksIcon: UIImageView!
    @IBOutlet weak var booksValue: UILabel!
    @IBOutlet weak var booksTitle: UILabel!
    
    @IBOutlet weak var timeIcon: UIImageView!
    @IBOutlet weak var timeValue: UILabel!
    @IBOutlet weak var timeTitle: UILabel!
    
    @IBOutlet weak var streakIcon: UIImageView!
    @IBOutlet weak var streakValue: UILabel!
    @IBOutlet weak var streakTitle: UILabel!
    
    override func awakeFromNib() {
        super.awakeFromNib()
        setupUI()
        applyTheme()
    }
    
    override func layoutSubviews() {
        super.layoutSubviews()
        applyCornerRadius()
        applyTheme()
    }

    @available(iOS, introduced: 13.0, deprecated: 17.0)
    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        applyTheme()
    }
    
    private func setupUI() {
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        
        // Titles
        booksTitle.text = "Books Completed"
        timeTitle.text = "Listening Time"
        streakTitle.text = "Current Streak"
    }
    
    private func applyCornerRadius() {
        // Intentionally kept no-op; card corner styling is handled in storyboard/theme.
    }

    private func applyTheme() {
        let cards = [
            booksIcon.superview?.superview,
            timeIcon.superview?.superview,
            streakIcon.superview?.superview
        ]

        cards.forEach { card in
            card?.backgroundColor = AppTheme.statCardBackground
            card?.layer.cornerRadius = 12
            card?.clipsToBounds = true
        }

        [booksValue, timeValue, streakValue].forEach { $0?.textColor = AppTheme.primaryText }
        [booksTitle, timeTitle, streakTitle].forEach { $0?.textColor = AppTheme.secondaryText }
        [booksIcon, timeIcon, streakIcon].forEach { $0?.tintColor = AppTheme.accent }
    }
    
    // MARK: - Configure
    func configure(booksCompleted: Int, listeningSeconds: TimeInterval, streakDays: Int) {
        // Books Completed
        booksValue.text = "\(booksCompleted)"
        
        // Listening Time - Convert seconds to hours and minutes with safety check
        let safeListeningTime = listeningSeconds.isFinite ? listeningSeconds : 0
        let hours = Int(safeListeningTime / 3600)
        let minutes = Int((safeListeningTime.truncatingRemainder(dividingBy: 3600)) / 60)
        timeValue.text = "\(hours)h \(minutes)m"
        
        // Current Streak
        streakValue.text = "\(streakDays) days"
        
        // Icons
        booksIcon.image = UIImage(systemName: "book.fill")
        timeIcon.image = UIImage(systemName: "headphones")
        streakIcon.image = UIImage(systemName: "flame.fill")
        
        applyTheme()
    }
}
