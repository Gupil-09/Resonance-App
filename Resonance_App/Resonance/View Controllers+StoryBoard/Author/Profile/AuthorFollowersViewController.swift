//
//  AuthorFollowersViewController.swift
//  Resonance
//
//  Displays all followers for the current author
//

import UIKit

struct FollowerListItem {
    let id: UUID
    let name: String
    let subtitle: String
    let profileImageURL: String?
}

class AuthorFollowersViewController: UIViewController {
    
    // MARK: - UI Components
    private let tableView: UITableView = {
        let table = UITableView()
        table.translatesAutoresizingMaskIntoConstraints = false
        table.backgroundColor = UIColor(red: 0.12, green: 0.15, blue: 0.20, alpha: 1.0)
        table.separatorStyle = .none
        table.rowHeight = 80
        table.register(FollowerCell.self, forCellReuseIdentifier: "FollowerCell")
        return table
    }()
    
    private let emptyStateLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = "No followers yet.\nKeep publishing great content!"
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
    private var followers: [FollowerListItem] = []
    private var currentAuthorId: UUID?
    private var authorResolutionTask: Task<Void, Never>?
    var authorIdOverride: UUID?
    
    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        fetchCurrentAuthor()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        fetchCurrentAuthor()
    }

    deinit {
        authorResolutionTask?.cancel()
    }
    
    // MARK: - Setup UI
    private func setupUI() {
        view.backgroundColor = UIColor(red: 0.12, green: 0.15, blue: 0.20, alpha: 1.0)
        title = "My Followers"
        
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
    
    // MARK: - Fetch Current Author
    private func fetchCurrentAuthor() {
        if let authorIdOverride {
            currentAuthorId = authorIdOverride
            loadFollowers()
            return
        }

        guard let user = UserDataModelSupabase.shared.cachedCurrentUser ?? UserDataModel.shared.getCurrentUser() else {
            showError("Unable to identify current user")
            return
        }

        let localAuthor = AuthorDataModel.shared.getAuthor(for: user.id)
        currentAuthorId = localAuthor?.id

        authorResolutionTask?.cancel()
        authorResolutionTask = Task { [weak self] in
            guard let self = self else { return }

            do {
                let resolvedAuthor = try await AuthorDataModelSupabase.shared.resolveBestAuthorMatch(
                    for: user,
                    localAuthor: localAuthor,
                    allowCreate: false
                )

                guard !Task.isCancelled else { return }
                await MainActor.run {
                    self.currentAuthorId = resolvedAuthor?.id ?? self.currentAuthorId
                    self.loadFollowers()
                }
            } catch {
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    self.loadFollowers()
                }
            }
        }
    }
    
    // MARK: - Load Followers
    private func loadFollowers() {
        guard let authorId = currentAuthorId else {
            showEmptyState()
            return
        }
        
        activityIndicator.startAnimating()
        emptyStateLabel.isHidden = true
        tableView.isHidden = false
        
        Task {
            let candidateAuthorIds = await resolveAuthorIdsForFollowerLookup(primaryAuthorId: authorId)
            var mergedFollowerItems: [UUID: FollowerListItem] = [:]

            // Preferred path: RPC returns followers + real public.users profile fields.
            for candidateAuthorId in candidateAuthorIds {
                let profileRows = (try? await SupabaseDataService.shared.getAuthorFollowersWithProfiles(authorId: candidateAuthorId)) ?? []
                for row in profileRows {
                    let email = row.email?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    let trimmedName = row.fullName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    let fallbackName = email.split(separator: "@").first.map(String.init) ?? "Listener"
                    let displayName = trimmedName.isEmpty ? fallbackName : trimmedName
                    let subtitle = email.isEmpty ? "Listener" : email

                    mergedFollowerItems[row.userId] = FollowerListItem(
                        id: row.userId,
                        name: displayName,
                        subtitle: subtitle,
                        profileImageURL: row.profileImageURL
                    )
                }
            }

            // Fallback path (if RPC unavailable): only include fully resolved users.
            if mergedFollowerItems.isEmpty {
                var mergedFollowerIds: Set<UUID> = []
                for candidateAuthorId in candidateAuthorIds {
                    let followerIds = (try? await SupabaseDataService.shared.getFollowers(for: candidateAuthorId)) ?? []
                    mergedFollowerIds.formUnion(followerIds)
                }

                for followerId in mergedFollowerIds {
                    let userByAuthId = try? await SupabaseDataService.shared.getUser(byAuthId: followerId)
                    let userById = try? await SupabaseDataService.shared.getUser(byId: followerId)
                    let localUser = UserDataModel.shared.getUser(by: followerId)
                    guard let user = userByAuthId ?? userById ?? localUser else { continue }

                    let trimmedName = user.fullName.trimmingCharacters(in: .whitespacesAndNewlines)
                    let fallbackName = user.email.split(separator: "@").first.map(String.init) ?? "Listener"
                    let displayName = trimmedName.isEmpty ? fallbackName : trimmedName

                    mergedFollowerItems[user.id] = FollowerListItem(
                        id: user.id,
                        name: displayName,
                        subtitle: user.email,
                        profileImageURL: user.profileImageURL
                    )
                }
            }
            
            let resolvedFollowers = mergedFollowerItems.values.sorted {
                $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
            
            await MainActor.run {
                activityIndicator.stopAnimating()
                followers = resolvedFollowers
                if followers.isEmpty {
                    showEmptyState()
                } else {
                    emptyStateLabel.isHidden = true
                    tableView.isHidden = false
                    tableView.reloadData()
                }
            }
        }
    }
    
    private func resolveAuthorIdsForFollowerLookup(primaryAuthorId: UUID) async -> [UUID] {
        var ids: Set<UUID> = [primaryAuthorId]
        
        guard let user = UserDataModelSupabase.shared.cachedCurrentUser ?? UserDataModel.shared.getCurrentUser() else {
            return Array(ids)
        }
        
        if let authorsForUser = try? await AuthorDataModelSupabase.shared.getAuthors(for: user.id) {
            for author in authorsForUser {
                ids.insert(author.id)
            }
        }
        
        return Array(ids)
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
extension AuthorFollowersViewController: UITableViewDataSource {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return followers.count
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(withIdentifier: "FollowerCell", for: indexPath) as? FollowerCell else {
            return UITableViewCell()
        }
        
        let follower = followers[indexPath.row]
        cell.configure(with: follower)
        return cell
    }
}

// MARK: - UITableViewDelegate
extension AuthorFollowersViewController: UITableViewDelegate {
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        // Could navigate to listener profile if needed
    }
}

// MARK: - FollowerCell
class FollowerCell: UITableViewCell {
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
    
    private let nameLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = UIFont.boldSystemFont(ofSize: 16)
        label.textColor = .white
        return label
    }()
    
    private let emailLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = UIFont.systemFont(ofSize: 14)
        label.textColor = .systemGray
        return label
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
        profileImageView.tintColor = .systemGray4
    }
    
    private func setupUI() {
        backgroundColor = UIColor(red: 0.12, green: 0.15, blue: 0.20, alpha: 1.0)
        selectionStyle = .none
        
        contentView.addSubview(profileImageView)
        contentView.addSubview(nameLabel)
        contentView.addSubview(emailLabel)
        
        NSLayoutConstraint.activate([
            profileImageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            profileImageView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            profileImageView.widthAnchor.constraint(equalToConstant: 60),
            profileImageView.heightAnchor.constraint(equalToConstant: 60),
            
            nameLabel.leadingAnchor.constraint(equalTo: profileImageView.trailingAnchor, constant: 12),
            nameLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 20),
            nameLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            
            emailLabel.leadingAnchor.constraint(equalTo: profileImageView.trailingAnchor, constant: 12),
            emailLabel.topAnchor.constraint(equalTo: nameLabel.bottomAnchor, constant: 4),
            emailLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16)
        ])
    }
    
    func configure(with item: FollowerListItem) {
        nameLabel.text = item.name
        emailLabel.text = item.subtitle

        guard let urlString = item.profileImageURL?
            .trimmingCharacters(in: .whitespacesAndNewlines),
              !urlString.isEmpty,
              urlString.hasPrefix("http"),
              let url = URL(string: urlString) else {
            activeImageURL = nil
            profileImageView.image = placeholderImage()
            profileImageView.tintColor = .systemGray4
            return
        }

        activeImageURL = urlString

        if let cachedImage = Self.imageCache.object(forKey: urlString as NSString) {
            profileImageView.image = cachedImage
            profileImageView.tintColor = nil
            return
        }

        profileImageView.image = placeholderImage()
        profileImageView.tintColor = .systemGray4

        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        URLSession.shared.dataTask(with: request) { [weak self] data, _, _ in
            guard let self,
                  let data = data,
                  let image = UIImage(data: data) else { return }

            Self.imageCache.setObject(image, forKey: urlString as NSString)
            DispatchQueue.main.async {
                guard self.activeImageURL == urlString else { return }
                self.profileImageView.image = image
                self.profileImageView.tintColor = nil
            }
        }.resume()
    }

    private func placeholderImage() -> UIImage? {
        return UIImage(systemName: "person.crop.circle.fill")
    }
}
