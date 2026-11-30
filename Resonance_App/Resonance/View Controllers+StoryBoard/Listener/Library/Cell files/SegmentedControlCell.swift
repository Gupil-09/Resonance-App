//
//  SegmentedControlCell.swift
//  Library
//
//  Created by srishti  on 20/11/25.
//

import UIKit

class SegmentedControlCell: UITableViewCell {
    
    // MARK: - Outlets
    @IBOutlet weak var segmentedControl: UISegmentedControl!
    
    // MARK: - Properties
    var onSegmentChanged: ((Int) -> Void)?
    
    // MARK: - Lifecycle
    override func awakeFromNib() {
        super.awakeFromNib()
        selectionStyle = .none
        setupSegmentedControl()
    }
    
    // MARK: - Setup
    private func setupSegmentedControl() {


        segmentedControl.selectedSegmentIndex = 0

                
                // Appearance
                segmentedControl.setTitleTextAttributes([
                    .foregroundColor: UIColor.white,
                    .font: UIFont.systemFont(ofSize: 14, weight: .medium)
                ], for: .selected)
                
                segmentedControl.setTitleTextAttributes([
                    .foregroundColor: UIColor.systemGray,
                    .font: UIFont.systemFont(ofSize: 14, weight: .regular)
                ], for: .normal)

        
        
        
        
    }
    
    @IBAction func segmentValueChanged(_ sender: UISegmentedControl) {
            onSegmentChanged?(sender.selectedSegmentIndex)
        }
        
    // MARK: - Configuration
    func setSelectedSegment(_ index: Int) {
        segmentedControl.selectedSegmentIndex = index
    }
}
