//
//  StatsTableViewCell.swift
//  Library
//
//  Created by srishti  on 20/11/25.
//

import UIKit

class StatsTableViewCell: UITableViewCell {
    
    // MARK: - Outlets
    @IBOutlet weak var totalCountLabel: UILabel!
    @IBOutlet weak var downloadedCountLabel: UILabel!
    @IBOutlet weak var finishedCountLabel: UILabel!
    
    // MARK: - Configuration
    func configure(total: Int, downloaded: Int, finished: Int) {
        totalCountLabel.text = "\(total)"
        downloadedCountLabel.text = "\(downloaded)"
        finishedCountLabel.text = "\(finished)"
    }
    
    override func awakeFromNib() {
        super.awakeFromNib()
        selectionStyle = .none
        //setupAppearance()
    }
    

}
