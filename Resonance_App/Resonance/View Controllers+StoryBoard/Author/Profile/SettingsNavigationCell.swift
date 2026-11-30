import UIKit

class SettingsNavigationCell: UITableViewCell {
    
    @IBOutlet weak var iconContainerView: UIView!
    @IBOutlet weak var iconImageView: UIImageView!
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var subtitleLabel: UILabel!
    @IBOutlet weak var chevronButton: UIButton!
    
    override func awakeFromNib() {
        super.awakeFromNib()
        setupUI()
    }
    
    private func setupUI() {
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        
        // Ensure cell and contentView don't block touches
        isUserInteractionEnabled = true
        contentView.isUserInteractionEnabled = true
        
        // Icon container
        iconContainerView.backgroundColor = UIColor(red: 20/255, green: 184/255, blue: 166/255, alpha: 1.0)
        iconContainerView.layer.cornerRadius = 16
        iconContainerView.isUserInteractionEnabled = false
        
        // Icon
        iconImageView.tintColor = .white
        iconImageView.isUserInteractionEnabled = false
        
        // Labels
        titleLabel.textColor = .white
        titleLabel.font = UIFont.systemFont(ofSize: 16, weight: .medium)
        titleLabel.isUserInteractionEnabled = false
        
        subtitleLabel.textColor = UIColor(white: 0.6, alpha: 1.0)
        subtitleLabel.font = UIFont.systemFont(ofSize: 13)
        subtitleLabel.isUserInteractionEnabled = false
        
        // Chevron Button
        chevronButton.setImage(UIImage(systemName: "chevron.right"), for: .normal)
        chevronButton.tintColor = UIColor(white: 0.4, alpha: 1.0)
        chevronButton.isUserInteractionEnabled = false
    }
    
    func configure(icon: String, title: String, subtitle: String) {
        iconImageView.image = UIImage(systemName: icon)
        titleLabel.text = title
        subtitleLabel.text = subtitle
    }
    
    // Convenience method for SettingsItem
    func configure(with item: SettingsItem) {
        configure(icon: item.icon, title: item.title, subtitle: item.subtitle)
    }
}
