
import UIKit

class EditProfileViewController: UIViewController {

    // MARK: - UI Components
    private let scrollView: UIScrollView = {
        let sv = UIScrollView()
        sv.alwaysBounceVertical = true
        sv.showsVerticalScrollIndicator = false
        sv.translatesAutoresizingMaskIntoConstraints = false
        return sv
    }()
    
    private let contentView: UIView = {
        let view = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()

    private let nameField: UITextField = {
        let tf = UITextField()
        tf.placeholder = "Full Name"
        tf.backgroundColor = UIColor(white: 1.0, alpha: 0.05)
        tf.textColor = .white
        tf.font = .systemFont(ofSize: 16)
        tf.layer.cornerRadius = 12
        tf.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 15, height: 1))
        tf.leftViewMode = .always
        tf.translatesAutoresizingMaskIntoConstraints = false
        return tf
    }()

    private let fullNameLabel: UILabel = {
        let label = UILabel()
        label.text = "Full Name"
        label.textColor = UIColor(white: 1.0, alpha: 0.75)
        label.font = .systemFont(ofSize: 13, weight: .semibold)
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private let penNameContainer: UIView = {
        let view = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    private let penNameField: UITextField = {
        let tf = UITextField()
        tf.placeholder = "Pen Name"
        tf.backgroundColor = UIColor(white: 1.0, alpha: 0.05)
        tf.textColor = .white
        tf.font = .systemFont(ofSize: 16)
        tf.layer.cornerRadius = 12
        tf.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 15, height: 1))
        tf.leftViewMode = .always
        tf.translatesAutoresizingMaskIntoConstraints = false
        return tf
    }()

    private let penNameLabel: UILabel = {
        let label = UILabel()
        label.text = "Pen Name"
        label.textColor = UIColor(white: 1.0, alpha: 0.75)
        label.font = .systemFont(ofSize: 13, weight: .semibold)
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()

    private let saveButton: UIButton = {
        let button = UIButton(type: .system)
        button.setTitle("Save Changes", for: .normal)
        button.backgroundColor = UIColor(red: 64/255, green: 224/255, blue: 208/255, alpha: 1.0)
        button.setTitleColor(.white, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 15, weight: .bold)
        button.layer.cornerRadius = 12
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }()

    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        loadData()
        applyTheme()
    }

    @available(iOS, introduced: 13.0, deprecated: 17.0)
    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        applyTheme()
    }
    
    private func setupUI() {
        setupCustomNavigationTitle("Edit Your Profile")
        
        view.addSubview(scrollView)
        scrollView.addSubview(contentView)
        
        contentView.addSubview(fullNameLabel)
        contentView.addSubview(nameField)
        contentView.addSubview(penNameContainer)
        penNameContainer.addSubview(penNameLabel)
        penNameContainer.addSubview(penNameField)
        contentView.addSubview(saveButton)
        
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            
            contentView.topAnchor.constraint(equalTo: scrollView.topAnchor),
            contentView.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor),
            contentView.widthAnchor.constraint(equalTo: scrollView.widthAnchor),
            
            fullNameLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 24),
            fullNameLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            fullNameLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),

            nameField.topAnchor.constraint(equalTo: fullNameLabel.bottomAnchor, constant: 8),
            nameField.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            nameField.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            nameField.heightAnchor.constraint(equalToConstant: 54),
            
            penNameContainer.topAnchor.constraint(equalTo: nameField.bottomAnchor, constant: 16),
            penNameContainer.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            penNameContainer.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),

            penNameLabel.topAnchor.constraint(equalTo: penNameContainer.topAnchor),
            penNameLabel.leadingAnchor.constraint(equalTo: penNameContainer.leadingAnchor, constant: 20),
            penNameLabel.trailingAnchor.constraint(equalTo: penNameContainer.trailingAnchor, constant: -16),
            
            penNameField.topAnchor.constraint(equalTo: penNameLabel.bottomAnchor, constant: 8),
            penNameField.leadingAnchor.constraint(equalTo: penNameContainer.leadingAnchor, constant: 16),
            penNameField.trailingAnchor.constraint(equalTo: penNameContainer.trailingAnchor, constant: -16),
            penNameField.heightAnchor.constraint(equalToConstant: 54),
            penNameField.bottomAnchor.constraint(equalTo: penNameContainer.bottomAnchor),
            
            saveButton.topAnchor.constraint(equalTo: penNameContainer.bottomAnchor, constant: 32),
            saveButton.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            saveButton.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            saveButton.heightAnchor.constraint(equalToConstant: 54),
            saveButton.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -20)
        ])
        
        saveButton.addTarget(self, action: #selector(saveTapped), for: .touchUpInside)
    }

    private func applyTheme() {
        view.backgroundColor = AppTheme.primaryBackground
        contentView.backgroundColor = .clear
        fullNameLabel.textColor = AppTheme.secondaryText
        penNameLabel.textColor = AppTheme.secondaryText

        [nameField, penNameField].forEach { textField in
            textField.backgroundColor = AppTheme.subtleCardBackground
            textField.textColor = AppTheme.primaryText
            textField.tintColor = AppTheme.accent

            if let placeholder = textField.placeholder {
                textField.attributedPlaceholder = NSAttributedString(
                    string: placeholder,
                    attributes: [.foregroundColor: AppTheme.tertiaryText]
                )
            }
        }

        saveButton.backgroundColor = AppTheme.accent
        saveButton.setTitleColor(.white, for: .normal)
    }
    
    private func loadData() {
        let user = UserDataModelSupabase.shared.cachedCurrentUser ?? UserDataModel.shared.getCurrentUser()
        nameField.text = user?.fullName ?? ""
        
        if user?.role == .author {
            penNameContainer.isHidden = false
            Task {
                do {
                    if let author = try await AuthorDataModelSupabase.shared.getCurrentAuthor() {
                        await MainActor.run {
                            self.penNameField.text = author.penName
                        }
                    }
                } catch {
                    print("Error fetching author data: \(error)")
                }
            }
        } else {
            penNameContainer.isHidden = true
        }
    }
    
    @objc private func saveTapped() {
        let newName = nameField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let newPenName = penNameField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        
        if newName.isEmpty { return }
        
        Task {
            do {
                if var user = UserDataModelSupabase.shared.cachedCurrentUser ?? UserDataModel.shared.getCurrentUser() {
                    user.fullName = newName
                    try await UserDataModelSupabase.shared.updateUser(user)
                    UserDataModelSupabase.shared.setCurrentUser(user)
                }
                
                if !penNameContainer.isHidden {
                    if var author = try await AuthorDataModelSupabase.shared.getCurrentAuthor() {
                        author.penName = newPenName
                        try await AuthorDataModelSupabase.shared.updateAuthor(author)
                    }
                }
                
                await MainActor.run {
                    _ = navigationController?.popViewController(animated: true)
                }
            } catch {
                print("Error saving profile: \(error)")
            }
        }
    }
}
