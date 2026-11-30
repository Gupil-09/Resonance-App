//
//  CategoryGridCell.swift
//  Search
//
//  Created by srishti  on 24/11/25.
//

import UIKit

class CategoryGridCell: UITableViewCell {
    
    // MARK: - Outlets for your storyboard elements
    @IBOutlet weak var containerView: UIView!
    @IBOutlet weak var templateRowStackView: UIStackView! // Your horizontal stack view with 2 buttons
    @IBOutlet weak var templateButton1: UIButton! // First button in your template
    @IBOutlet weak var templateButton2: UIButton! // Second button in your template
    
    // MARK: - Properties
    var onCategoryTap: ((ListenerGenre) -> Void)?
    private var verticalStackView: UIStackView!
    
    override func awakeFromNib() {
        super.awakeFromNib()
        setupCell()
    }
    
    private func setupCell() {
        selectionStyle = .none
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        
        // Create vertical stack view to hold all rows
        setupVerticalStackView()
        
        // Hide the template - we'll use it as reference
        templateRowStackView.isHidden = true
    }
    
    private func setupVerticalStackView() {
        verticalStackView = UIStackView()
        verticalStackView.axis = .vertical
        verticalStackView.distribution = .fillEqually
        verticalStackView.alignment = .fill
        verticalStackView.spacing = templateRowStackView.spacing
        
        containerView.addSubview(verticalStackView)
        
        // Set constraints to fill container view
        verticalStackView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            verticalStackView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            verticalStackView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
            verticalStackView.topAnchor.constraint(equalTo: containerView.topAnchor),
            verticalStackView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor)
        ])
    }
    
    func configure(with categories: [ListenerGenre]) {
        // Clear any existing rows (except template)
        verticalStackView.arrangedSubviews.forEach { $0.removeFromSuperview() }
        
        // Create 6 rows total (your template + 5 more)
        for row in 0..<6 {
            let startIndex = row * 2
            let endIndex = min(startIndex + 2, categories.count)
            
            if startIndex < categories.count {
                let rowCategories = Array(categories[startIndex..<endIndex])
                let rowStackView = createRowStackView(with: rowCategories)
                verticalStackView.addArrangedSubview(rowStackView)
            }
        }
    }
    
    private func createRowStackView(with categories: [ListenerGenre]) -> UIStackView {
        // Create a row that matches your template style
        let rowStackView = UIStackView()
        rowStackView.axis = .horizontal
        rowStackView.distribution = .fillEqually
        rowStackView.alignment = .fill
        rowStackView.spacing = templateRowStackView.spacing
        
        // Create buttons that match your template button style
        for (index, category) in categories.enumerated() {
            let button = createCategoryButton(for: category, template: index == 0 ? templateButton1 : templateButton2)
            rowStackView.addArrangedSubview(button)
        }
        
        // Add empty views if we have less than 2 categories in this row
        while rowStackView.arrangedSubviews.count < 2 {
            let emptyView = UIView()
            rowStackView.addArrangedSubview(emptyView)
        }
        
        return rowStackView
    }
    
    private func createCategoryButton(for category: ListenerGenre, template: UIButton) -> UIButton {
        let button = UIButton(type: .custom)
        
        // Copy the style from your template button
        button.setTitle(category.rawValue, for: .normal)
        button.titleLabel?.font = template.titleLabel?.font
        button.setTitleColor(template.titleColor(for: .normal), for: .normal)
        button.backgroundColor = template.backgroundColor
        button.layer.cornerRadius = template.layer.cornerRadius
        
        // Set height constraint to match template
        if let templateHeight = template.constraints.first(where: { $0.firstAttribute == .height }) {
            button.heightAnchor.constraint(equalToConstant: templateHeight.constant).isActive = true
        } else {
            button.heightAnchor.constraint(equalToConstant: 44).isActive = true
        }
        
        button.addTarget(self, action: #selector(categoryButtonTapped(_:)), for: .touchUpInside)
        
        // Store the category for later use
        button.accessibilityIdentifier = category.rawValue
        
        return button
    }
    
    @objc private func categoryButtonTapped(_ sender: UIButton) {
        guard let categoryName = sender.accessibilityIdentifier,
              let category = ListenerGenre(rawValue: categoryName) else { return }
        onCategoryTap?(category)
    }
}
