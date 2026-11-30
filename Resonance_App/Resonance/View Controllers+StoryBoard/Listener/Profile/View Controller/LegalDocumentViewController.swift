
import UIKit

struct LegalSection {
    let title: String
    let content: String
}

class LegalDocumentViewController: UIViewController {

    var pageTitle: String = ""
    var lastUpdated: String = ""
    var sections: [LegalSection] = []

    private let scrollView: UIScrollView = {
        let sv = UIScrollView()
        sv.alwaysBounceVertical = true
        sv.translatesAutoresizingMaskIntoConstraints = false
        return sv
    }()

    private let contentView: UIView = {
        let view = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()


    private let dateLabel: UILabel = {
        let label = UILabel()
        label.font = .systemFont(ofSize: 12, weight: .medium)
        label.textColor = UIColor(red: 64/255, green: 224/255, blue: 208/255, alpha: 1.0)
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()

    private let stackView: UIStackView = {
        let sv = UIStackView()
        sv.axis = .vertical
        sv.spacing = 24
        sv.alignment = .fill
        sv.translatesAutoresizingMaskIntoConstraints = false
        return sv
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
        dateLabel.text = "Last Updated: \(lastUpdated)"
        
        view.addSubview(scrollView)
        scrollView.addSubview(contentView)
        contentView.addSubview(dateLabel)
        contentView.addSubview(stackView)
        
        setupSections()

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
            
            dateLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 20),
            dateLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            
            stackView.topAnchor.constraint(equalTo: dateLabel.bottomAnchor, constant: 24),
            stackView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            stackView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            stackView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -40)
        ])
    }

    private func applyTheme() {
        view.backgroundColor = AppTheme.primaryBackground
        dateLabel.textColor = AppTheme.accent

        stackView.arrangedSubviews.forEach { subview in
            guard let sectionStack = subview as? UIStackView else { return }
            if let titleLabel = sectionStack.arrangedSubviews.first as? UILabel {
                titleLabel.textColor = AppTheme.primaryText
            }
            if sectionStack.arrangedSubviews.count > 1,
               let bodyLabel = sectionStack.arrangedSubviews[1] as? UILabel {
                bodyLabel.textColor = AppTheme.secondaryText
            }
        }
    }
    
    private func setupSections() {
        for section in sections {
            let sectionTitleLabel = UILabel()
            sectionTitleLabel.text = section.title
            sectionTitleLabel.font = .systemFont(ofSize: 18, weight: .bold)
            sectionTitleLabel.textColor = AppTheme.primaryText
            sectionTitleLabel.numberOfLines = 0
            
            let sectionContentLabel = UILabel()
            sectionContentLabel.text = section.content
            sectionContentLabel.font = .systemFont(ofSize: 14, weight: .regular)
            sectionContentLabel.textColor = AppTheme.secondaryText
            sectionContentLabel.numberOfLines = 0
            
            let sectionStack = UIStackView(arrangedSubviews: [sectionTitleLabel, sectionContentLabel])
            sectionStack.axis = .vertical
            sectionStack.spacing = 8
            
            stackView.addArrangedSubview(sectionStack)
        }
    }
}
