import UIKit

final class BackendLoadStateView: UIView {
    private let cardView = UIView()
    private let iconView = UIImageView()
    private let messageLabel = UILabel()
    private let activityIndicator = UIActivityIndicatorView(style: .large)
    private let retryButton = UIButton(type: .system)
    private var retryAction: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
        hide()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupUI()
        hide()
    }

    func install(in container: UIView) {
        guard superview == nil else { return }
        translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(self)
        NSLayoutConstraint.activate([
            topAnchor.constraint(equalTo: container.topAnchor),
            leadingAnchor.constraint(equalTo: container.leadingAnchor),
            trailingAnchor.constraint(equalTo: container.trailingAnchor),
            bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])
    }

    func showLoading(message: String) {
        retryAction = nil
        isHidden = false
        backgroundColor = UIColor.black.withAlphaComponent(0.16)

        iconView.isHidden = true
        retryButton.isHidden = true

        messageLabel.text = message
        messageLabel.textColor = .white

        activityIndicator.startAnimating()
    }

    func showNetworkError(message: String, retryTitle: String = "Retry", onRetry: @escaping () -> Void) {
        retryAction = onRetry
        isHidden = false
        backgroundColor = UIColor.black.withAlphaComponent(0.16)

        activityIndicator.stopAnimating()
        iconView.isHidden = false
        retryButton.isHidden = false

        iconView.image = UIImage(systemName: "wifi.exclamationmark")
        iconView.tintColor = UIColor(red: 1.0, green: 0.76, blue: 0.22, alpha: 1.0)

        messageLabel.text = message
        messageLabel.textColor = UIColor(white: 0.95, alpha: 1.0)

        retryButton.setTitle(retryTitle, for: .normal)
    }

    func hide() {
        retryAction = nil
        isHidden = true
        activityIndicator.stopAnimating()
    }

    @objc private func retryTapped() {
        retryAction?()
    }

    private func setupUI() {
        isUserInteractionEnabled = true

        cardView.translatesAutoresizingMaskIntoConstraints = false
        cardView.backgroundColor = UIColor(red: 0.13, green: 0.18, blue: 0.25, alpha: 0.97)
        cardView.layer.cornerRadius = 18
        cardView.layer.borderWidth = 1
        cardView.layer.borderColor = UIColor(red: 0.24, green: 0.30, blue: 0.39, alpha: 1.0).cgColor
        addSubview(cardView)

        activityIndicator.translatesAutoresizingMaskIntoConstraints = false
        activityIndicator.color = UIColor(red: 0.0, green: 0.82, blue: 0.66, alpha: 1.0)
        cardView.addSubview(activityIndicator)

        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.contentMode = .scaleAspectFit
        iconView.isHidden = true
        cardView.addSubview(iconView)

        messageLabel.translatesAutoresizingMaskIntoConstraints = false
        messageLabel.font = UIFont.systemFont(ofSize: 16, weight: .medium)
        messageLabel.numberOfLines = 0
        messageLabel.textAlignment = .center
        cardView.addSubview(messageLabel)

        retryButton.translatesAutoresizingMaskIntoConstraints = false
        retryButton.isHidden = true
        retryButton.backgroundColor = UIColor(red: 0.0, green: 0.66, blue: 0.60, alpha: 1.0)
        retryButton.setTitleColor(.white, for: .normal)
        retryButton.titleLabel?.font = UIFont.systemFont(ofSize: 15, weight: .semibold)
        retryButton.layer.cornerRadius = 10
        if #available(iOS 15.0, *) {
            var config = retryButton.configuration ?? UIButton.Configuration.plain()
            config.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 18, bottom: 10, trailing: 18)
            retryButton.configuration = config
        } else {
            retryButton.contentEdgeInsets = UIEdgeInsets(top: 10, left: 18, bottom: 10, right: 18)
        }
        retryButton.addTarget(self, action: #selector(retryTapped), for: .touchUpInside)
        cardView.addSubview(retryButton)

        NSLayoutConstraint.activate([
            cardView.centerXAnchor.constraint(equalTo: centerXAnchor),
            cardView.centerYAnchor.constraint(equalTo: centerYAnchor),
            cardView.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 24),
            cardView.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -24),
            cardView.widthAnchor.constraint(lessThanOrEqualToConstant: 360),

            activityIndicator.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 24),
            activityIndicator.centerXAnchor.constraint(equalTo: cardView.centerXAnchor),

            iconView.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 24),
            iconView.centerXAnchor.constraint(equalTo: cardView.centerXAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 34),
            iconView.heightAnchor.constraint(equalToConstant: 28),

            messageLabel.topAnchor.constraint(equalTo: iconView.bottomAnchor, constant: 14),
            messageLabel.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 16),
            messageLabel.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -16),

            retryButton.topAnchor.constraint(equalTo: messageLabel.bottomAnchor, constant: 16),
            retryButton.centerXAnchor.constraint(equalTo: cardView.centerXAnchor),
            retryButton.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -18),

            activityIndicator.bottomAnchor.constraint(equalTo: messageLabel.topAnchor, constant: -14)
        ])
    }
}
