//
//  FollowingAuthorsViewController.swift
//  Resonance
//
//  Displays all authors that the current listener is following
//

import UIKit

class FollowingAuthorsViewController: UIViewController {
    
    // MARK: - UI Components
    private let tableView: UITableView = {
        let table = UITableView()
        table.translatesAutoresizingMaskIntoConstraints = false
        table.backgroundColor = UIColor(red: 0.12, green: 0.15, blue: 0.20, alpha: 1.0)
        table.separatorStyle = .none
        table.rowHeight = 80
        table.register(FollowingAuthorCell.self, forCellReuseIdentifier: "FollowingAuthorCell")
        return table
    }()
    
    private let emptyStateLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = "You're not following any authors yet.\nExplore books to find authors to follow!"
        label.textAlignment = .center
        label.textColor = .systemGray
        label.numberOfLines = 0
        label.font = UIFont.systemFont(ofSize: 16, weight: .regular)
        label.isHidden = true
        return label
    }()
    
    private let activityIndicator: UIActivityIndicatorView = {
        let indicator = UIActivityIndicatorView(style: .large)
        indicator.translatesAutoresizingMaskIntoConstraints = false
        indicator.color = .white
        indicator.hidesWhenStopped = true
        return indicator
    }()
    
    // MARK: - Data
    private var followedAuthors: [Author] = []
    private var followerCounts: [UUID: Int] = [:]  // authorId -> follower count
    private var currentUserId: UUID?
    
    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        applyTheme()
        fetchCurrentUser()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        applyTheme()
        loadFollowedAuthors()
    }

    @available(iOS, introduced: 13.0, deprecated: 17.0)
    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        applyTheme()
        tableView.reloadData()
    }
    
    // MARK: - Setup UI
    private func setupUI() {
        setupCustomNavigationTitle("Following")
        
        // Add subviews
        view.addSubview(tableView)
        view.addSubview(emptyStateLabel)
        view.addSubview(activityIndicator)
        
        // Layout
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            
            emptyStateLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            emptyStateLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            emptyStateLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 40),
            emptyStateLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -40),
            
            activityIndicator.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            activityIndicator.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
        
        // Set delegates
        tableView.delegate = self
        tableView.dataSource = self
    }

    private func applyTheme() {
        view.backgroundColor = AppTheme.primaryBackground
        tableView.backgroundColor = AppTheme.primaryBackground
        emptyStateLabel.textColor = AppTheme.secondaryText
        activityIndicator.color = AppTheme.activityIndicator
    }
    
    // MARK: - Fetch Current User
    private func fetchCurrentUser() {
        if let supabaseUser = UserDataModelSupabase.shared.cachedCurrentUser {
            currentUserId = supabaseUser.id
        } else if let localUser = UserDataModel.shared.getCurrentUser() {
            currentUserId = localUser.id
        }
    }
    
    // MARK: - Load Followed Authors
    private func loadFollowedAuthors() {
        guard let userId = currentUserId else {
            showEmptyState()
            return
        }
        
        activityIndicator.startAnimating()
        emptyStateLabel.isHidden = true
        
        Task {
            do {
                // Fetch list of followed authors from Supabase
                let authors = try await AuthorDataModelSupabase.shared.getFollowingAuthors(for: userId)
                
                followedAuthors = authors
                
                // Fetch follower counts for each author
                for author in authors {
                    let count = try? await AuthorDataModelSupabase.shared.getFollowerCount(authorId: author.id)
                    followerCounts[author.id] = count ?? 0
                }
                
                await MainActor.run {
                    activityIndicator.stopAnimating()
                    if followedAuthors.isEmpty {
                        showEmptyState()
                    } else {
                        emptyStateLabel.isHidden = true
                        tableView.isHidden = false
                        tableView.reloadData()
                    }
                }
                
            } catch {
                await MainActor.run {
                    activityIndicator.stopAnimating()
                    showError("Failed to load followed authors: \(error.localizedDescription)")
                }
            }
        }
    }
    
    // MARK: - Empty State
    private func showEmptyState() {
        emptyStateLabel.isHidden = false
        tableView.isHidden = true
    }
    
    // MARK: - Error Alert
    private func showError(_ message: String) {
        let alert = UIAlertController(title: "Error", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}

// MARK: - UITableViewDataSource
extension FollowingAuthorsViewController: UITableViewDataSource {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return followedAuthors.count
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(withIdentifier: "FollowingAuthorCell", for: indexPath) as? FollowingAuthorCell else {
            return UITableViewCell()
        }
        
        let author = followedAuthors[indexPath.row]
        let followerCount = followerCounts[author.id] ?? 0
        
        cell.configure(with: author, followerCount: followerCount)
        return cell
    }
}

// MARK: - UITableViewDelegate
extension FollowingAuthorsViewController: UITableViewDelegate {
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        
        let author = followedAuthors[indexPath.row]
        
        // Navigate to author profile
        let authorProfileVC = AuthorFollowViewController()
        authorProfileVC.authorId = author.id
        navigationController?.pushViewController(authorProfileVC, animated: true)
    }
    
    // Swipe to unfollow
    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        let author = followedAuthors[indexPath.row]
        
        let unfollowAction = UIContextualAction(style: .destructive, title: "Unfollow") { [weak self] _, _, completion in
            self?.unfollowAuthor(at: indexPath, author: author)
            completion(true)
        }
        unfollowAction.backgroundColor = .systemRed
        
        let config = UISwipeActionsConfiguration(actions: [unfollowAction])
        return config
    }
    
    // MARK: - Unfollow Author
    private func unfollowAuthor(at indexPath: IndexPath, author: Author) {
        guard let userId = currentUserId else { return }
        
        Task {
            do {
                try await AuthorDataModelSupabase.shared.unfollowAuthor(userId: userId, authorId: author.id)
                
                await MainActor.run {
                    followedAuthors.remove(at: indexPath.row)
                    tableView.deleteRows(at: [indexPath], with: .automatic)
                    
                    if followedAuthors.isEmpty {
                        showEmptyState()
                    }
                }
                
            } catch {
                await MainActor.run {
                    showError("Failed to unfollow: \(error.localizedDescription)")
                }
            }
        }
    }
}

// MARK: - FollowingAuthorCell
class FollowingAuthorCell: UITableViewCell {
    private static let imageCache = NSCache<NSString, UIImage>()
    private var activeImageURL: String?
    
    private let profileImageView: UIImageView = {
        let imageView = UIImageView()
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.layer.cornerRadius = 30
        imageView.backgroundColor = .systemGray5
        return imageView
    }()
    
    private let penNameLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = UIFont.boldSystemFont(ofSize: 16)
        label.textColor = UIColor(red: 0.0, green: 0.85, blue: 0.75, alpha: 1.0)  // Greenish tint
        label.layer.shadowColor = UIColor(red: 0.0, green: 0.85, blue: 0.75, alpha: 0.6).cgColor
        label.layer.shadowRadius = 4
        label.layer.shadowOpacity = 0.8
        label.layer.shadowOffset = CGSize(width: 0, height: 0)
        return label
    }()
    
    private let followerCountLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = UIFont.systemFont(ofSize: 14)
        label.textColor = .systemGray
        return label
    }()
    
    private let chevronImageView: UIImageView = {
        let imageView = UIImageView()
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.image = UIImage(systemName: "chevron.right")
        imageView.tintColor = .systemGray
        imageView.contentMode = .scaleAspectFit
        return imageView
    }()
    
    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        activeImageURL = nil
        profileImageView.image = placeholderImage()
    }

    @available(iOS, introduced: 13.0, deprecated: 17.0)
    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        applyTheme()
    }
    
    private func setupUI() {
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        selectionStyle = .none
        
        contentView.addSubview(profileImageView)
        contentView.addSubview(penNameLabel)
        contentView.addSubview(followerCountLabel)
        contentView.addSubview(chevronImageView)
        
        NSLayoutConstraint.activate([
            profileImageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            profileImageView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            profileImageView.widthAnchor.constraint(equalToConstant: 60),
            profileImageView.heightAnchor.constraint(equalToConstant: 60),
            
            penNameLabel.leadingAnchor.constraint(equalTo: profileImageView.trailingAnchor, constant: 12),
            penNameLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 20),
            penNameLabel.trailingAnchor.constraint(equalTo: chevronImageView.leadingAnchor, constant: -8),
            
            followerCountLabel.leadingAnchor.constraint(equalTo: profileImageView.trailingAnchor, constant: 12),
            followerCountLabel.topAnchor.constraint(equalTo: penNameLabel.bottomAnchor, constant: 4),
            followerCountLabel.trailingAnchor.constraint(equalTo: chevronImageView.leadingAnchor, constant: -8),
            
            chevronImageView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            chevronImageView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            chevronImageView.widthAnchor.constraint(equalToConstant: 20),
            chevronImageView.heightAnchor.constraint(equalToConstant: 20)
        ])
        
        applyTheme()
    }

    private func applyTheme() {
        backgroundColor = AppTheme.primaryBackground
        contentView.backgroundColor = AppTheme.primaryBackground
        profileImageView.backgroundColor = AppTheme.subtleCardBackground
        penNameLabel.textColor = AppTheme.accent
        penNameLabel.layer.shadowOpacity = 0
        followerCountLabel.textColor = AppTheme.secondaryText
        chevronImageView.tintColor = AppTheme.tertiaryText
    }
    
    func configure(with author: Author, followerCount: Int) {
        penNameLabel.text = author.penName
        
        let followerText = followerCount == 1 ? "1 follower" : "\(followerCount) followers"
        followerCountLabel.text = followerText
        applyTheme()

        guard let urlString = author.profileImageURL,
              urlString.hasPrefix("http"),
              let url = URL(string: urlString) else {
            activeImageURL = nil
            profileImageView.image = placeholderImage()
            return
        }

        activeImageURL = urlString

        if let cachedImage = Self.imageCache.object(forKey: urlString as NSString) {
            profileImageView.image = cachedImage
            return
        }

        profileImageView.image = placeholderImage()
        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let self,
                  let data = data,
                  let image = UIImage(data: data) else { return }

            Self.imageCache.setObject(image, forKey: urlString as NSString)
            DispatchQueue.main.async {
                guard self.activeImageURL == urlString else { return }
                self.profileImageView.image = image
            }
        }.resume()
    }

    private func placeholderImage() -> UIImage? {
        return UIImage(systemName: "person.crop.circle.fill")
    }
}
