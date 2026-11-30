//
//  SegmentCell.swift
//  Profile
//
//  
//

import UIKit

class SegmentCell: UITableViewCell {

    @IBOutlet weak var containerView: UIView!
    @IBOutlet weak var segmentControl: UISegmentedControl!

    var onRoleChanged: ((UserRole) -> Void)?

    override func prepareForReuse() {
        super.prepareForReuse()
        onRoleChanged = nil
    }

        override func awakeFromNib() {
            super.awakeFromNib()
            setupUI()
            segmentControl.addTarget(self, action: #selector(segmentChanged), for: .valueChanged)
        }
        
        private func setupUI() {
            // Container rounded corners
            containerView.layer.cornerRadius = 8
            containerView.clipsToBounds = true
            
            // Segmented Control rounded corners
            segmentControl.layer.cornerRadius = 2
            segmentControl.clipsToBounds = true
            
            // Selected & normal appearance
            let selectedAttributes: [NSAttributedString.Key : Any] = [
                .foregroundColor: UIColor.white,
                .font: UIFont.systemFont(ofSize: 16, weight: .semibold)
            ]
            
            let normalAttributes: [NSAttributedString.Key : Any] = [
                .foregroundColor: UIColor.lightGray,
                .font: UIFont.systemFont(ofSize: 16, weight: .regular)
            ]
            
            segmentControl.setTitleTextAttributes(selectedAttributes, for: .selected)
            segmentControl.setTitleTextAttributes(normalAttributes, for: .normal)
        }
        
        // MARK: - Public Method for TableView Controller
        func updateSegment(for role: UserRole) {
            switch role {
            case .listener:
                segmentControl.selectedSegmentIndex = 0
            case .author:
                segmentControl.selectedSegmentIndex = 1
            case .admin:
                // Admin doesn't use segment control, default to listener
                segmentControl.selectedSegmentIndex = 0
            }
        }
        
        // MARK: - Action Handler
        @objc private func segmentChanged() {
            let index = segmentControl.selectedSegmentIndex
            
            let selectedRole: UserRole = (index == 0) ? .listener : .author
            
            // Notify ProfileTableViewController
            onRoleChanged?(selectedRole)
        }
}

