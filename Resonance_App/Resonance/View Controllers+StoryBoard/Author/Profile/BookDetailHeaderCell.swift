//
//  BookDetailHeaderCell.swift
//  Resonance
//
//  Created by srishti  on 18/12/25.
//

import UIKit

class BookDetailHeaderCell: UITableViewCell {

    @IBOutlet weak var coverImageView: UIImageView!
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var statusLabel: UILabel!
    @IBOutlet weak var genreLabel: UILabel!
    @IBOutlet weak var descriptionLabel: UILabel!
    @IBOutlet weak var statusFillView: UIView!
    @IBOutlet weak var statusFillWidthConstraint: NSLayoutConstraint!


    func configure(with book: Book) {

        titleLabel.text = book.title
        genreLabel.text = book.genre.rawValue
        descriptionLabel.text = book.description

       statusLabel.text = book.status.rawValue
       statusFillView.clipsToBounds = true

                // Force layout first
                contentView.layoutIfNeeded()



   }
}

