//
//  MenuCell.swift
//  Profile
//
//  Created by srishti on 26/11/25.
//

import UIKit

class ListenerMenuCell: UITableViewCell {
    
    @IBOutlet weak var iconImageView: UIImageView!
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var chevronImageView: UIImageView!
    private var configuredMenuType: ListenerMenuItemType?
    
    override func awakeFromNib() {
        super.awakeFromNib()
        backgroundColor = .clear
        contentView.backgroundColor = .clear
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

    private func applyTheme() {
        if let container = iconImageView.superview?.superview?.superview {
            container.backgroundColor = AppTheme.secondaryBackground
        }

        if let iconContainer = iconImageView.superview {
            iconContainer.backgroundColor = AppTheme.accent.withAlphaComponent(0.2)
        }

        let isPrimaryAction = configuredMenuType == .signOut || configuredMenuType == .login
        titleLabel.textColor = isPrimaryAction ? AppTheme.accent : AppTheme.primaryText
        iconImageView.tintColor = isPrimaryAction ? AppTheme.accent : AppTheme.secondaryText
        chevronImageView.tintColor = AppTheme.tertiaryText
    }
    
    func configure(with menu: ListenerMenuItem) {
        configuredMenuType = menu.type
        titleLabel.text = menu.title
        iconImageView.image = UIImage(systemName: menu.iconName)
        
        // Hide chevron and apply teal color for Sign Out and Log In
        if menu.type == .signOut || menu.type == .login {
            chevronImageView.isHidden = true
        } else {
            chevronImageView.isHidden = false
        }
        applyTheme()
    }
}

// MARK: - Menu Item Model
struct ListenerMenuItem {
    let title: String
    let iconName: String
    let type: ListenerMenuItemType
}

enum ListenerMenuItemType {
    case settings
    case switchRole
    case following
    case bookmarks
    case downloads
    case listeningHistory
    case signOut
    case login
}
