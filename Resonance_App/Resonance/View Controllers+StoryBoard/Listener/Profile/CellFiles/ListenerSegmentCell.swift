//
//  SegmentCell.swift
//  Profile
//
//  Created by srishti  on 25/11/25.
//

import UIKit

class ListenerSegmentCell: UITableViewCell {

    @IBOutlet weak var containerView: UIView!
    @IBOutlet weak var segmentControl: UISegmentedControl!

    var onRoleChanged: ((UserRole) -> Void)?

        override func awakeFromNib() {
            super.awakeFromNib()
            segmentControl.addTarget(self, action: #selector(segmentChanged), for: .valueChanged)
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

