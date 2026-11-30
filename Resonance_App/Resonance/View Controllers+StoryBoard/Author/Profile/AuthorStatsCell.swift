//
//  AuthorStatsCell.swift
//  Resonance
//
//  Created on 10 December 2025.
//

import UIKit

class AuthorStatsCell: UITableViewCell {
    
    // MARK: - IBOutlets
    @IBOutlet weak var booksPublishedLabel: UILabel!
    @IBOutlet weak var booksPublishedTitleLabel: UILabel!
    @IBOutlet weak var booksIconView: UIView!
    
    @IBOutlet weak var totalListenersLabel: UILabel!
    @IBOutlet weak var totalListenersTitleLabel: UILabel!
    @IBOutlet weak var listenersIconView: UIView!
    
    @IBOutlet weak var averageRatingLabel: UILabel!
    @IBOutlet weak var averageRatingTitleLabel: UILabel!
    @IBOutlet weak var ratingIconView: UIView!
    
    override func awakeFromNib() {
        super.awakeFromNib()
        backgroundColor = .clear
        selectionStyle = .none
        applyLoadingDefaults()
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        applyLoadingDefaults()
    }
    
    func configure(booksPublished: Int, totalListeners: Int, averageRating: Double) {
        // Books Published
        booksPublishedLabel.text = "\(booksPublished)"
        booksPublishedTitleLabel.text = "Books Published"
        
        // Total Listeners
        let listenersText: String
        if totalListeners >= 1000 {
            let value = Double(totalListeners) / 1000.0
            listenersText = String(format: "%.1fK", value)
        } else {
            listenersText = "\(totalListeners)"
        }
        totalListenersLabel.text = listenersText
        totalListenersTitleLabel.text = "Total Listeners"
        
        // Average Rating
        averageRatingLabel.text = averageRating > 0 ? String(format: "%.1f", averageRating) : "N/A"
        averageRatingTitleLabel.text = "Average Rating"
    }

    func applyLoadingDefaults() {
        booksPublishedLabel.text = "00"
        booksPublishedTitleLabel.text = "Books Published"
        totalListenersLabel.text = "0"
        totalListenersTitleLabel.text = "Total Listeners"
        averageRatingLabel.text = "N/A"
        averageRatingTitleLabel.text = "Average Rating"
    }
}
