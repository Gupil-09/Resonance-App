//
//  ProfileHeaderCell.swift
//  Profile
//
//  Created by srishti  on 25/11/25.
//

import UIKit

// Cache for listener profile images to prevent flickering
private let listenerProfileImageCache = NSCache<NSString, UIImage>()

class ListenerProfileHeaderCell: UITableViewCell {
    
    @IBOutlet weak var profileImageView: UIImageView!
    @IBOutlet weak var cameraButton: UIButton!
    @IBOutlet weak var nameLabel: UILabel!
    @IBOutlet weak var emailLabel: UILabel!
    @IBOutlet weak var memberSinceLabel: UILabel!
    private var activeProfileImageKey: String?
    
    var onCameraTapped: (() -> Void)?

    @IBAction func cameraTapped(_ sender: UIButton) {
        onCameraTapped?()
    }

    static func invalidateCachedImage(for urlString: String?) {
        guard let urlString = urlString?.trimmingCharacters(in: .whitespacesAndNewlines),
              !urlString.isEmpty else { return }
        listenerProfileImageCache.removeObject(forKey: urlString as NSString)
    }
    
    override func awakeFromNib() {
            super.awakeFromNib()
            setupUI()
            applyTheme()
        }
        
        override func layoutSubviews() {
            super.layoutSubviews()
            applyCornerRadii()
        }

        @available(iOS, introduced: 13.0, deprecated: 17.0)
        override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
            super.traitCollectionDidChange(previousTraitCollection)
            applyTheme()
        }
        
        private func setupUI() {
            // Ensure clipping so corners look correct
            profileImageView.clipsToBounds = true
            cameraButton.clipsToBounds = true
            profileImageView.image = placeholderImage()
            
            // Text alignment (optional)
            nameLabel.textAlignment = .left
            emailLabel.textAlignment = .left
            memberSinceLabel.textAlignment = .left
        }

        private func applyTheme() {
            backgroundColor = AppTheme.primaryBackground
            contentView.backgroundColor = AppTheme.primaryBackground
            nameLabel.textColor = AppTheme.primaryText
            emailLabel.textColor = AppTheme.secondaryText
            memberSinceLabel.textColor = AppTheme.secondaryText

            profileImageView.tintColor = AppTheme.secondaryText
            profileImageView.layer.borderWidth = 1
            profileImageView.layer.borderColor = AppTheme.separator.cgColor

            if #available(iOS 15.0, *) {
                var config = cameraButton.configuration ?? UIButton.Configuration.plain()
                var bgConfig = config.background
                bgConfig.backgroundColor = AppTheme.accent
                config.background = bgConfig
                config.baseForegroundColor = .white
                cameraButton.configuration = config
            } else {
                cameraButton.backgroundColor = AppTheme.accent
                cameraButton.tintColor = .white
            }
        }

        override func prepareForReuse() {
            super.prepareForReuse()
            activeProfileImageKey = nil
            profileImageView.image = placeholderImage()
        }
        
        private func applyCornerRadii() {
            // Square image with soft corners
            profileImageView.layer.cornerRadius = 12  // <<< Change radius here if needed
            
            // Camera button is circular
            cameraButton.layer.cornerRadius = cameraButton.bounds.height / 2
        }
        
        // MARK: - Public method to configure cell
        func configure(with user: User) {
            
            // Set name & email
            nameLabel.text = user.fullName
            emailLabel.text = user.email
            
            // "Member since" formatting — Month Year only
            let formatter = DateFormatter()
            formatter.dateFormat = "MMMM yyyy"
            memberSinceLabel.text = "Member since \(formatter.string(from: user.createdAt))"
            
            // Hide camera button for guest users
            cameraButton.isHidden = user.isGuest
            
            // Load Profile Image with caching to prevent flickering
            loadProfileImage(from: user.profileImageURL)
        }
        
        private func loadProfileImage(from urlString: String?) {
            let defaultImage = placeholderImage()
            
            guard let urlString = urlString?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !urlString.isEmpty else {
                activeProfileImageKey = nil
                profileImageView.image = defaultImage
                return
            }
            activeProfileImageKey = urlString
            profileImageView.image = defaultImage
            
            // Check cache first
            if let cachedImage = listenerProfileImageCache.object(forKey: urlString as NSString) {
                profileImageView.image = cachedImage
                return
            }
            
            // Try loading from local asset
            if let localImage = UIImage(named: urlString) {
                profileImageView.image = localImage
                listenerProfileImageCache.setObject(localImage, forKey: urlString as NSString)
                return
            }
            
            // Load from remote URL
            guard let url = URL(string: urlString),
                  urlString.hasPrefix("http") else {
                profileImageView.image = defaultImage
                return
            }
            
            // Only set placeholder if we don't have any image yet
            if profileImageView.image == nil {
                profileImageView.image = defaultImage
            }
            
            var request = URLRequest(url: url)
            request.cachePolicy = .reloadIgnoringLocalCacheData
            URLSession.shared.dataTask(with: request) { [weak self] data, _, _ in
                guard let self = self else { return }
                guard self.activeProfileImageKey == urlString else { return }
                
                guard let data = data, let image = UIImage(data: data) else {
                    return
                }
                
                // Cache the downloaded image
                listenerProfileImageCache.setObject(image, forKey: urlString as NSString)
                
                DispatchQueue.main.async {
                    guard self.activeProfileImageKey == urlString else { return }
                    self.profileImageView.image = image
                }
            }.resume()
        }

        private func placeholderImage() -> UIImage? {
            let config = UIImage.SymbolConfiguration(pointSize: 28, weight: .regular)
            return UIImage(systemName: "person.crop.square.fill", withConfiguration: config)
        }
}
