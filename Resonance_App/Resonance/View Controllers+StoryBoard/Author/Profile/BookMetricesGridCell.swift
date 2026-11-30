//
//  BookMetricesGridCell.swift
//  Resonance
//
//  Created by srishti  on 18/12/25.
//

import UIKit

class BookMetricsGridCell: UITableViewCell {

    @IBOutlet weak var listenersValueLabel: UILabel!
    @IBOutlet weak var ratingValueLabel: UILabel!
    @IBOutlet weak var durationValueLabel: UILabel!
    @IBOutlet weak var playsValueLabel: UILabel!

    func configure(with book: Book) {

        listenersValueLabel.text = book.totalListeners.formatted()
        ratingValueLabel.text = book.averageRating > 0 ? String(format: "%.1f", book.averageRating) : "New"
        playsValueLabel.text = "\(book.totalPlays)"

        let chapterDuration = book.chapters.reduce(0.0) { $0 + max(0, $1.duration) }
        let audiobookDuration = book.audiobook?.totalDuration ?? 0
        let safeDuration = max(chapterDuration, audiobookDuration)
        let hours = Int(safeDuration) / 3600
        let minutes = (Int(safeDuration) % 3600) / 60
        durationValueLabel.text = hours > 0 ? "\(hours)h \(minutes)m" : "\(minutes)m"
    }
}
