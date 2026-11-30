
import UIKit

class SupportViewController: UIViewController {

    private let scrollView: UIScrollView = {
        let sv = UIScrollView()
        sv.translatesAutoresizingMaskIntoConstraints = false
        return sv
    }()

    private let contentView: UIView = {
        let view = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()

    private let stackView: UIStackView = {
        let sv = UIStackView()
        sv.axis = .vertical
        sv.spacing = 30
        sv.alignment = .fill
        sv.translatesAutoresizingMaskIntoConstraints = false
        return sv
    }()

    private let iconImageView: UIImageView = {
        let iv = UIImageView()
        iv.image = UIImage(systemName: "lifepreserver.fill")
        iv.tintColor = UIColor(red: 64/255, green: 224/255, blue: 208/255, alpha: 1.0)
        iv.contentMode = .scaleAspectFit
        iv.translatesAutoresizingMaskIntoConstraints = false
        return iv
    }()


    private let descriptionLabel: UILabel = {
        let label = UILabel()
        label.text = "Our support team is here to ensure you have the best experience with Resonance. Reach out to us anytime."
        label.font = .systemFont(ofSize: 14)
        label.textColor = .lightGray
        label.numberOfLines = 0
        label.textAlignment = .center
        return label
    }()

    private let contactCard: UIView = {
        let view = UIView()
        view.backgroundColor = UIColor(white: 1.0, alpha: 0.05)
        view.layer.cornerRadius = 20
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()

    private let emailButton: UIButton = {
        let button = UIButton(type: .system)
        if #available(iOS 15.0, *) {
            var configuration = UIButton.Configuration.filled()
            configuration.title = "Email Support"
            configuration.image = UIImage(systemName: "envelope.fill")
            configuration.imagePlacement = .leading
            configuration.imagePadding = 10
            configuration.baseForegroundColor = .white
            configuration.baseBackgroundColor = UIColor(red: 64/255, green: 224/255, blue: 208/255, alpha: 1.0)
            button.configuration = configuration
        } else {
            button.setTitle("Email Support", for: .normal)
            button.setImage(UIImage(systemName: "envelope.fill"), for: .normal)
            button.setTitleColor(.white, for: .normal)
            button.tintColor = .white
            button.imageEdgeInsets = UIEdgeInsets(top: 0, left: 0, bottom: 0, right: 10)
            button.backgroundColor = UIColor(red: 64/255, green: 224/255, blue: 208/255, alpha: 1.0)
        }
        button.titleLabel?.font = .systemFont(ofSize: 15, weight: .bold)
        button.layer.cornerRadius = 15
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }()

    private let faqLabel: UILabel = {
        let label = UILabel()
        label.text = "Average response time: < 24 hours"
        label.font = .systemFont(ofSize: 14)
        label.textColor = .darkGray
        label.textAlignment = .center
        return label
    }()

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        applyTheme()
    }

    @available(iOS, introduced: 13.0, deprecated: 17.0)
    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        applyTheme()
    }

    private func setupUI() {
        setupCustomNavigationTitle("Support")
        scrollView.alwaysBounceVertical = true
        
        view.addSubview(scrollView)
        scrollView.addSubview(contentView)
        contentView.addSubview(stackView)
        
        let iconSection = UIView()
        iconSection.addSubview(iconImageView)
        NSLayoutConstraint.activate([
            iconImageView.topAnchor.constraint(equalTo: iconSection.topAnchor),
            iconImageView.centerXAnchor.constraint(equalTo: iconSection.centerXAnchor),
            iconImageView.widthAnchor.constraint(equalToConstant: 120),
            iconImageView.heightAnchor.constraint(equalToConstant: 120),
            iconImageView.bottomAnchor.constraint(equalTo: iconSection.bottomAnchor)
        ])
        
        stackView.addArrangedSubview(iconSection)
        stackView.addArrangedSubview(descriptionLabel)
        
        contactCard.addSubview(emailButton)
        NSLayoutConstraint.activate([
            emailButton.topAnchor.constraint(equalTo: contactCard.topAnchor, constant: 30),
            emailButton.leadingAnchor.constraint(equalTo: contactCard.leadingAnchor, constant: 20),
            emailButton.trailingAnchor.constraint(equalTo: contactCard.trailingAnchor, constant: -20),
            emailButton.bottomAnchor.constraint(equalTo: contactCard.bottomAnchor, constant: -30),
            emailButton.heightAnchor.constraint(equalToConstant: 60)
        ])
        
        stackView.addArrangedSubview(contactCard)
        stackView.addArrangedSubview(faqLabel)

        emailButton.addTarget(self, action: #selector(emailTapped), for: .touchUpInside)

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
            
            stackView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 40),
            stackView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 24),
            stackView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -24),
            stackView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -40)
        ])
    }

    private func applyTheme() {
        view.backgroundColor = AppTheme.primaryBackground
        iconImageView.tintColor = AppTheme.accent
        descriptionLabel.textColor = AppTheme.secondaryText
        contactCard.backgroundColor = AppTheme.subtleCardBackground
        faqLabel.textColor = AppTheme.tertiaryText

        if #available(iOS 15.0, *) {
            var config = emailButton.configuration ?? UIButton.Configuration.filled()
            config.baseBackgroundColor = AppTheme.accent
            config.baseForegroundColor = .white
            emailButton.configuration = config
        } else {
            emailButton.backgroundColor = AppTheme.accent
            emailButton.setTitleColor(.white, for: .normal)
            emailButton.tintColor = .white
        }
    }

    @objc private func emailTapped() {
        if let emailUrl = URL(string: "mailto:support@resonance.com") {
            UIApplication.shared.open(emailUrl)
        }
    }
}
