//
//  MenuCell.swift
//  Profile
//
// 

import UIKit

class MenuCell: UITableViewCell {
    
    @IBOutlet weak var iconImageView: UIImageView!
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var chevronImageView: UIImageView!
    
    override func awakeFromNib() {
        super.awakeFromNib()
        // Keep storyboard container height aligned with 70pt row height.
        // Some older nibs use 44/55 constants that conflict with top+bottom padding.
        for subview in contentView.subviews {
            for constraint in subview.constraints where
                constraint.firstAttribute == .height &&
                constraint.relation == .equal &&
                (constraint.constant == 55 || constraint.constant == 44) {
                constraint.constant = 54
            }
        }
    }
    
    override func layoutSubviews() {
        super.layoutSubviews()
        applyCornerRadius()
    }
    
//    private func setupUI() {
//        selectionStyle = .none
//        backgroundColor = UIColor(red: 0.118, green: 0.149, blue: 0.204, alpha: 1.0)
//    }
    
    private func applyCornerRadius() {
        // Find the container view and apply corner radius
        if let container = iconImageView.superview?.superview?.superview {
            container.layer.cornerRadius = 12
            container.clipsToBounds = true
        }
        
        // Apply corner radius to icon container
        if let iconContainer = iconImageView.superview {
            iconContainer.layer.cornerRadius = iconContainer.bounds.height / 2
            iconContainer.clipsToBounds = true
        }
    }
    
    func configure(with menu: MenuItem) {
        titleLabel.text = menu.title
        iconImageView.image = UIImage(systemName: menu.iconName)
        
        // Hide chevron for Sign Out
        if menu.type == .signOut {
            chevronImageView.isHidden = true
            titleLabel.textColor = UIColor(red: 0.235, green: 0.718, blue: 0.659, alpha: 1.0)
        } else {
            chevronImageView.isHidden = false
            titleLabel.textColor = .white
        }
    }
}

// MARK: - Menu Item Model
struct MenuItem {
    let title: String
    let iconName: String
    let type: MenuItemType
}

enum MenuItemType {
    case settings
    case bookmarks
    case downloads
    case listeningHistory
    case myBooks
    case audienceInsights
    case switchRole
    case signOut
    case myRecordings
    case followers
}
