
import UIKit

class LegalContentViewController: UIViewController {

    var pageTitle: String = ""
    var contentText: String = ""
    var highlights: [String] = []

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
        sv.spacing = 24
        sv.alignment = .fill
        sv.translatesAutoresizingMaskIntoConstraints = false
        return sv
    }()

    private let iconImageView: UIImageView = {
        let iv = UIImageView()
        iv.image = UIImage(named: "ResonanceLogo")
        iv.layer.cornerRadius = 24
        iv.clipsToBounds = true
        iv.contentMode = .scaleAspectFit
        iv.translatesAutoresizingMaskIntoConstraints = false
        return iv
    }()

    private let appNameLabel: UILabel = {
        let label = UILabel()
        label.text = "Resonance"
        label.font = .systemFont(ofSize: 24, weight: .bold)
        label.textColor = .white
        label.textAlignment = .center
        return label
    }()

    private let sloganLabel: UILabel = {
        let label = UILabel()
        label.text = "Hear the Unspoken. Story the Unheard."
        label.font = .systemFont(ofSize: 14, weight: .medium)
        label.textColor = UIColor(red: 64/255, green: 224/255, blue: 208/255, alpha: 1.0)
        label.textAlignment = .center
        return label
    }()

    private let descriptionLabel: UILabel = {
        let label = UILabel()
        label.font = .systemFont(ofSize: 14)
        label.textColor = .lightGray
        label.numberOfLines = 0
        label.textAlignment = .center
        return label
    }()

    private let highlightsCard: UIView = {
        let view = UIView()
        view.backgroundColor = UIColor(white: 1.0, alpha: 0.05)
        view.layer.cornerRadius = 16
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()

    private let highlightsStack: UIStackView = {
        let sv = UIStackView()
        sv.axis = .vertical
        sv.spacing = 12
        sv.translatesAutoresizingMaskIntoConstraints = false
        return sv
    }()

    private let highlightsTitleLabel: UILabel = {
        let label = UILabel()
        label.text = "Key Information"
        label.font = .systemFont(ofSize: 16, weight: .bold)
        label.textColor = .white
        return label
    }()

    private let footerLabel: UILabel = {
        let label = UILabel()
        label.text = "Version 1.0.0 • Build 2026 • © 2026 Resonance"
        label.font = .systemFont(ofSize: 12)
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
        setupCustomNavigationTitle(pageTitle)
        scrollView.alwaysBounceVertical = true
        
        descriptionLabel.text = contentText
        
        view.addSubview(scrollView)
        scrollView.addSubview(contentView)
        contentView.addSubview(stackView)
        
        // Setup Icon Section
        let iconSection = UIView()
        iconSection.addSubview(iconImageView)
        NSLayoutConstraint.activate([
            iconImageView.topAnchor.constraint(equalTo: iconSection.topAnchor),
            iconImageView.centerXAnchor.constraint(equalTo: iconSection.centerXAnchor),
            iconImageView.widthAnchor.constraint(equalToConstant: 100),
            iconImageView.heightAnchor.constraint(equalToConstant: 100),
            iconImageView.bottomAnchor.constraint(equalTo: iconSection.bottomAnchor)
        ])
        
        stackView.addArrangedSubview(iconSection)
        stackView.addArrangedSubview(appNameLabel)
        stackView.addArrangedSubview(sloganLabel)
        stackView.addArrangedSubview(descriptionLabel)
        
        if !highlights.isEmpty {
            setupHighlights()
            stackView.addArrangedSubview(highlightsCard)
        }
        
        stackView.addArrangedSubview(footerLabel)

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
        appNameLabel.textColor = AppTheme.primaryText
        sloganLabel.textColor = AppTheme.accent
        descriptionLabel.textColor = AppTheme.secondaryText
        highlightsCard.backgroundColor = AppTheme.subtleCardBackground
        highlightsTitleLabel.textColor = AppTheme.primaryText
        footerLabel.textColor = AppTheme.tertiaryText

        highlightsStack.arrangedSubviews.forEach { view in
            guard let label = view as? UILabel else { return }
            label.textColor = AppTheme.secondaryText
        }
    }
    
    private func setupHighlights() {
        highlightsCard.addSubview(highlightsTitleLabel)
        highlightsCard.addSubview(highlightsStack)
        
        NSLayoutConstraint.activate([
            highlightsTitleLabel.topAnchor.constraint(equalTo: highlightsCard.topAnchor, constant: 20),
            highlightsTitleLabel.leadingAnchor.constraint(equalTo: highlightsCard.leadingAnchor, constant: 20),
            
            highlightsStack.topAnchor.constraint(equalTo: highlightsTitleLabel.bottomAnchor, constant: 16),
            highlightsStack.leadingAnchor.constraint(equalTo: highlightsCard.leadingAnchor, constant: 20),
            highlightsStack.trailingAnchor.constraint(equalTo: highlightsCard.trailingAnchor, constant: -20),
            highlightsStack.bottomAnchor.constraint(equalTo: highlightsCard.bottomAnchor, constant: -20)
        ])
        
        for item in highlights {
            let itemLabel = UILabel()
            itemLabel.text = "• \(item)"
            itemLabel.font = .systemFont(ofSize: 15)
            itemLabel.textColor = AppTheme.secondaryText
            itemLabel.numberOfLines = 0
            highlightsStack.addArrangedSubview(itemLabel)
        }
    }
}
