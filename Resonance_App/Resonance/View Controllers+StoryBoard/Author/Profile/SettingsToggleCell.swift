import UIKit

class SettingsToggleCell: UITableViewCell {
    
    @IBOutlet weak var iconContainerView: UIView!
    @IBOutlet weak var iconImageView: UIImageView!
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var subtitleLabel: UILabel!
    @IBOutlet weak var toggleSwitch: UISwitch!
    
    var toggleHandler: ((Bool) -> Void)?
    
    override func awakeFromNib() {
        super.awakeFromNib()
        setupUI()
        toggleSwitch.addTarget(self, action: #selector(switchChanged), for: .valueChanged)
    }
    
    private func setupUI() {
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        
        // Icon container
        iconContainerView.backgroundColor = UIColor(red: 20/255, green: 184/255, blue: 166/255, alpha: 1.0)
        iconContainerView.layer.cornerRadius = 16
        
        // Icon
        iconImageView.tintColor = .white
        
        // Labels
        titleLabel.textColor = .white
        titleLabel.font = UIFont.systemFont(ofSize: 16, weight: .medium)
        
        subtitleLabel.textColor = UIColor(white: 0.6, alpha: 1.0)
        subtitleLabel.font = UIFont.systemFont(ofSize: 13)
        
        // Switch
        toggleSwitch.onTintColor = UIColor(red: 20/255, green: 184/255, blue: 166/255, alpha: 1.0)
    }
    
    @objc private func switchChanged() {
        toggleHandler?(toggleSwitch.isOn)
    }
    
    func configure(icon: String, title: String, subtitle: String, isOn: Bool, handler: @escaping (Bool) -> Void) {
        iconImageView.image = UIImage(systemName: icon)
        titleLabel.text = title
        subtitleLabel.text = subtitle
        toggleSwitch.isOn = isOn
        toggleHandler = handler
    }
    
    // Convenience method for SettingsItem
    func configure(with item: SettingsItem, isOn: Bool, toggleHandler: @escaping (Bool) -> Void) {
        configure(icon: item.icon, title: item.title, subtitle: item.subtitle, isOn: isOn, handler: toggleHandler)
    }
}
