//
//  MyBooksStatsCell.swift
//  Resonance
//
//  Created by srishti  on 15/12/25.
//

import UIKit

class MyBooksStatsCell: UITableViewCell {

    @IBOutlet weak var publishedValueLabel: UILabel!
    @IBOutlet weak var listenersValueLabel: UILabel!
    @IBOutlet weak var playsValueLabel: UILabel!

    func configure(published: Int, listeners: Int, plays: Int) {
        publishedValueLabel.text = "\(published)"
        listenersValueLabel.text = "\(listeners)"
        playsValueLabel.text = formatNumber(plays)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        // Ensure all labels scale down instead of truncating
        findAllLabels(in: self).forEach { label in
            label.adjustsFontSizeToFitWidth = true
            label.minimumScaleFactor = 0.5
        }
    }
    
    private func findAllLabels(in view: UIView) -> [UILabel] {
        var labels: [UILabel] = []
        for subview in view.subviews {
            if let label = subview as? UILabel {
                labels.append(label)
            }
            labels.append(contentsOf: findAllLabels(in: subview))
        }
        return labels
    }

    private func formatNumber(_ value: Int) -> String {
        if value >= 1000 {
            return "\(value / 1000)K"
        }
        return "\(value)"
    }
}
