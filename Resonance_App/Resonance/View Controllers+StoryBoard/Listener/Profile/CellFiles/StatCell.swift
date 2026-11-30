//
//  StatCell.swift
//  Profile
//
//  Created by srishti  on 10/12/25.
//

import UIKit

class StatCell: UITableViewCell {

    @IBOutlet weak var totalTimeLabel: UILabel!
    @IBOutlet weak var booksPlayedLabel: UILabel!

    override func awakeFromNib() {
        super.awakeFromNib()
    }

    func configure(totalTime: String, booksPlayed: Int) {
        totalTimeLabel.text = totalTime
        booksPlayedLabel.text = "\(booksPlayed)"
    }
}
