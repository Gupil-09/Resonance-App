////
////  RecentSearchesCell.swift
////  Search
////
////  Created by srishti  on 24/11/25.
////
//
//import UIKit
//
//class RecentSearchesCell: UITableViewCell {
//
//    @IBOutlet weak var verticalStackView: UIStackView!
//    @IBOutlet weak var firstRowStackView: UIStackView!
//    @IBOutlet weak var secondRowStackView: UIStackView!
//    
//    var onSearchTap: ((String) -> Void)?
//    
//    override func awakeFromNib() {
//        super.awakeFromNib()
//        setupCell()
//    }
//    
//    private func setupCell() {
//        selectionStyle = .none
//        backgroundColor = .clear
//        contentView.backgroundColor = .clear
//    }
//    
//    func configure(with searches: [String]) {
//        // Clear existing views
//        firstRowStackView.arrangedSubviews.forEach { $0.removeFromSuperview() }
//        secondRowStackView.arrangedSubviews.forEach { $0.removeFromSuperview() }
//        
//        // Add search items to grid
//        for (index, searchTerm) in searches.prefix(6).enumerated() { // Max 6 items
//            let searchItemView = createSearchItemView(with: searchTerm)
//            
//            if index < 3 {
//                firstRowStackView.addArrangedSubview(searchItemView)
//            } else {
//                secondRowStackView.addArrangedSubview(searchItemView)
//            }
//        }
//        
//        // Hide second row if not needed
//        secondRowStackView.isHidden = searches.count <= 3
//    }
//    
//    private func createSearchItemView(with searchTerm: String) -> UIView {
//        let containerView = UIView()
//        containerView.backgroundColor = UIColor(red: 0x2C/255.0, green: 0x37/255.0, blue: 0x47/255.0, alpha: 1.0)
//        containerView.layer.cornerRadius = 18
//        containerView.heightAnchor.constraint(equalToConstant: 44).isActive = true
//        
//        let label = UILabel()
//        label.text = searchTerm
//        label.font = UIFont.systemFont(ofSize: 15, weight: .medium)
//        label.textColor = UIColor(red: 0xBB/255.0, green: 0xC5/255.0, blue: 0xD1/255.0, alpha: 1.0)
//        label.textAlignment = .center
//        
//        containerView.addSubview(label)
//        label.translatesAutoresizingMaskIntoConstraints = false
//        NSLayoutConstraint.activate([
//            label.centerXAnchor.constraint(equalTo: containerView.centerXAnchor),
//            label.centerYAnchor.constraint(equalTo: containerView.centerYAnchor),
//            label.leadingAnchor.constraint(greaterThanOrEqualTo: containerView.leadingAnchor, constant: 16),
//            label.trailingAnchor.constraint(lessThanOrEqualTo: containerView.trailingAnchor, constant: -16)
//        ])
//        
//        // Add tap gesture
//        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(searchItemTapped(_:)))
//        containerView.addGestureRecognizer(tapGesture)
//        containerView.isUserInteractionEnabled = true
//        
//        // Store search term for later use
//        containerView.accessibilityIdentifier = searchTerm
//        
//        return containerView
//    }
//    
//    @objc private func searchItemTapped(_ sender: UITapGestureRecognizer) {
//        guard let containerView = sender.view,
//              let searchTerm = containerView.accessibilityIdentifier else { return }
//        onSearchTap?(searchTerm)
//    }
//}
