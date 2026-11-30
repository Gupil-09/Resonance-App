//
//  DashboardSectionHeaderView.swift
//  Resonate
//
//  Created by Ramanjot Singh on 19/11/25.
//

import UIKit

class DashboardSectionHeaderView: UICollectionReusableView {
    
    @IBOutlet weak var iconImageView: UIImageView!
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var seeAllButton: UIButton!
    @IBOutlet weak var containerStackView: UIStackView!
    @IBOutlet weak var spacerView: UIView!
    
    var onSeeAllTapped: ((Int) -> Void)?
    private var sectionIndex: Int = 0

    override func awakeFromNib() {
        super.awakeFromNib()
        iconImageView?.image = nil
        iconImageView?.isHidden = true
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        iconImageView?.image = nil
        iconImageView?.isHidden = true
    }
    
    @IBAction func seeAllButtonTapped(_ sender: UIButton) { 
        onSeeAllTapped?(sectionIndex) //calling of the closure with section index
    }
    
    func configure(title: String, iconName: String, showSeeAll: Bool, section: Int) {
        self.sectionIndex = section //store section index by fetching from parameter from dashboard vc
        titleLabel.text = title
        seeAllButton.isHidden = !showSeeAll

        // Keep headers clean: no leading section icon flash on launch.
        _ = iconName
        iconImageView?.image = nil
        iconImageView?.isHidden = true
    }
}
