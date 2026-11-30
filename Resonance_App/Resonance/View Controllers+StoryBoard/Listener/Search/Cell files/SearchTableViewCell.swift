////
////  SearchTableViewCell.swift
////  Search
////
////  Created by srishti  on 25/11/25.
////
//
//import UIKit
//
//class SearchTableViewCell: UITableViewCell {
//    
//    @IBOutlet weak var searchBar: UISearchBar!
//    private var didApplyStyle = false
//
//        override func awakeFromNib() {
//            super.awakeFromNib()
//            applyStyleIfNeeded()
//        }
//
//        private func applyStyleIfNeeded() {
//            if didApplyStyle { return }   // prevent restyling
//            didApplyStyle = true
//
//            // Remove default background
//            searchBar.setBackgroundImage(UIImage(), for: .any, barMetrics: .default)
//            searchBar.backgroundColor = .clear
//
//            let textField = searchBar.searchTextField
//
//            // Rounded pill shape only once
//            textField.layer.cornerRadius = 20
//            textField.clipsToBounds = true
//
//            // Placeholder
//            textField.attributedPlaceholder = NSAttributedString(
//                string: "Search",
//                attributes: [.foregroundColor : UIColor(white: 0.85, alpha: 0.6)]
//            )
//
//            textField.textColor = .white
//
//            // Icon tint once
//            if let iconView = textField.leftView as? UIImageView {
//                iconView.image = iconView.image?.withRenderingMode(.alwaysTemplate)
//                iconView.tintColor = UIColor(white: 0.85, alpha: 0.8)
//            }
//        }
//    }
//
//
