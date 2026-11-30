//
//  ProfileHeaderCell.swift
//  Profile
//
// 
//

import UIKit

// Cache for profile images to prevent flickering
private let profileImageCache = NSCache<NSString, UIImage>()

class ProfileHeaderCell: UITableViewCell {
    
    @IBOutlet weak var profileImageView: UIImageView!
    @IBOutlet weak var cameraButton: UIButton!
    @IBOutlet weak var nameLabel: UILabel!
    @IBOutlet weak var emailLabel: UILabel!
    @IBOutlet weak var memberSinceLabel: UILabel!
    private var activeProfileImageKey: String?

    static func invalidateCachedImage(for urlString: String?) {
        guard let urlString = urlString?.trimmingCharacters(in: .whitespacesAndNewlines),
              !urlString.isEmpty else { return }
        profileImageCache.removeObject(forKey: urlString as NSString)
    }
    
    override func awakeFromNib() {
            super.awakeFromNib()
            setupUI()
        }
        
        override func layoutSubviews() {
            super.layoutSubviews()
            applyCornerRadii()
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
            if let cachedImage = profileImageCache.object(forKey: urlString as NSString) {
                profileImageView.image = cachedImage
                return
            }
            
            // Try loading from local asset
            if let localImage = UIImage(named: urlString) {
                profileImageView.image = localImage
                profileImageCache.setObject(localImage, forKey: urlString as NSString)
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
                profileImageCache.setObject(image, forKey: urlString as NSString)
                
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
