//
//  MiniPlayerView.swift
//  Resonate
//
//  Created by Ramanjot Singh on 19/11/25.
//

import UIKit

class MiniPlayerView: UIView {
    
    // MARK: - UI Elements
    private let containerView: UIView = {
        let view = UIView()
        view.backgroundColor = UIColor(red: 0.254, green: 0.309, blue: 0.388, alpha: 1.0) // #414F63
        view.layer.cornerRadius = 12
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    private let coverImageView: UIImageView = {
        let imageView = UIImageView()
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.layer.cornerRadius = 8
        imageView.translatesAutoresizingMaskIntoConstraints = false
        return imageView
    }()
    
    private let titleLabel: UILabel = {
        let label = UILabel()
        label.font = UIFont.boldSystemFont(ofSize: 14)
        label.textColor = .white
        label.numberOfLines = 1
        label.lineBreakMode = .byTruncatingTail
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private let authorLabel: UILabel = {
        let label = UILabel()
        label.font = UIFont.systemFont(ofSize: 12)
        label.textColor = .white
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    private let previousButton: UIButton = {
        let button = UIButton(type: .system)
        button.setImage(UIImage(systemName: "backward.fill"), for: .normal)
        button.tintColor = .white
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }()
    
    private let playPauseButton: UIButton = {
        let button = UIButton(type: .system)
        button.setImage(UIImage(systemName: "play.fill"), for: .normal)
        button.tintColor = .white
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }()
    
    private let nextButton: UIButton = {
        let button = UIButton(type: .system)
        button.setImage(UIImage(systemName: "forward.fill"), for: .normal)
        button.tintColor = .white
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }()
    
    private let bookmarkButton: UIButton = {
        let button = UIButton(type: .system)
        button.setImage(UIImage(systemName: "bookmark"), for: .normal)
        button.tintColor = .white
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }()
    
    private let progressView: UIProgressView = {
        let progress = UIProgressView(progressViewStyle: .default)
        progress.progressTintColor = UIColor(red: 0.035, green: 0.662, blue: 0.635, alpha: 1.0) // Teal
        progress.trackTintColor = UIColor.white.withAlphaComponent(0.2)
        progress.translatesAutoresizingMaskIntoConstraints = false
        return progress
    }()
    
    // MARK: - Properties
    var onTap: (() -> Void)?
    var onPlayPause: (() -> Void)?
    var onPrevious: (() -> Void)?
    var onNext: (() -> Void)?
    var onBookmark: (() -> Void)?
    var onDismiss: (() -> Void)?
    
    private let dismissThreshold: CGFloat = 70
    
    // MARK: - Initialization
    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupUI()
    }
    
    // MARK: - Setup
    private func setupUI() {
        backgroundColor = .clear
        
        addSubview(containerView)
        containerView.addSubview(coverImageView)
        containerView.addSubview(titleLabel)
        containerView.addSubview(authorLabel)
        containerView.addSubview(bookmarkButton)
        containerView.addSubview(previousButton)
        containerView.addSubview(playPauseButton)
        containerView.addSubview(nextButton)
        containerView.addSubview(progressView)
        
        NSLayoutConstraint.activate([
            // Container
            containerView.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            containerView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            containerView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            containerView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
            containerView.heightAnchor.constraint(equalToConstant: 64),
            
            // Cover Image
            coverImageView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 12),
            coverImageView.centerYAnchor.constraint(equalTo: containerView.centerYAnchor),
            coverImageView.widthAnchor.constraint(equalToConstant: 48),
            coverImageView.heightAnchor.constraint(equalToConstant: 48),
            
            // Title Label
            titleLabel.leadingAnchor.constraint(equalTo: coverImageView.trailingAnchor, constant: 12),
            titleLabel.topAnchor.constraint(equalTo: containerView.topAnchor, constant: 12),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: previousButton.leadingAnchor, constant: -12),
            
            // Author Label
            authorLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            authorLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 4),
            authorLabel.trailingAnchor.constraint(lessThanOrEqualTo: previousButton.leadingAnchor, constant: -12),
            
            // Bookmark Button
            bookmarkButton.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -12),
            bookmarkButton.centerYAnchor.constraint(equalTo: containerView.centerYAnchor),
            bookmarkButton.widthAnchor.constraint(equalToConstant: 32),
            bookmarkButton.heightAnchor.constraint(equalToConstant: 32),
            
            // Next Button
            nextButton.trailingAnchor.constraint(equalTo: bookmarkButton.leadingAnchor, constant: -8),
            nextButton.centerYAnchor.constraint(equalTo: containerView.centerYAnchor),
            nextButton.widthAnchor.constraint(equalToConstant: 32),
            nextButton.heightAnchor.constraint(equalToConstant: 32),
            
            // Play/Pause Button
            playPauseButton.trailingAnchor.constraint(equalTo: nextButton.leadingAnchor, constant: -8),
            playPauseButton.centerYAnchor.constraint(equalTo: containerView.centerYAnchor),
            playPauseButton.widthAnchor.constraint(equalToConstant: 36),
            playPauseButton.heightAnchor.constraint(equalToConstant: 36),
            
            // Previous Button
            previousButton.trailingAnchor.constraint(equalTo: playPauseButton.leadingAnchor, constant: -8),
            previousButton.centerYAnchor.constraint(equalTo: containerView.centerYAnchor),
            previousButton.widthAnchor.constraint(equalToConstant: 32),
            previousButton.heightAnchor.constraint(equalToConstant: 32),
            
            // Progress View
            progressView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            progressView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
            progressView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor),
            progressView.heightAnchor.constraint(equalToConstant: 3)
        ])
        
        // Add pan gesture for swipe-to-dismiss
        let panGesture = UIPanGestureRecognizer(target: self, action: #selector(handleSwipe(_:)))
        panGesture.cancelsTouchesInView = false
        addGestureRecognizer(panGesture)
        
        // Add tap gesture
        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(handleTap))
        containerView.addGestureRecognizer(tapGesture)

        let swipeLeft = UISwipeGestureRecognizer(target: self, action: #selector(handleSwipeLeft))
        swipeLeft.direction = .left
        containerView.addGestureRecognizer(swipeLeft)

        let swipeRight = UISwipeGestureRecognizer(target: self, action: #selector(handleSwipeRight))
        swipeRight.direction = .right
        containerView.addGestureRecognizer(swipeRight)
        
        // Add button actions
        previousButton.addTarget(self, action: #selector(handlePrevious), for: .touchUpInside)
        playPauseButton.addTarget(self, action: #selector(handlePlayPause), for: .touchUpInside)
        nextButton.addTarget(self, action: #selector(handleNext), for: .touchUpInside)
        bookmarkButton.addTarget(self, action: #selector(handleBookmark), for: .touchUpInside)
    }
    
    // MARK: - Actions
    @objc private func handleTap() {
        onTap?()
    }
    
    @objc private func handlePlayPause() {
        onPlayPause?()
    }
    
    @objc private func handlePrevious() {
        onPrevious?()
    }
    
    @objc private func handleNext() {
        onNext?()
    }
    
    @objc private func handleBookmark() {
        onBookmark?()
    }

    @objc private func handleSwipeLeft() {
        onNext?()
    }

    @objc private func handleSwipeRight() {
        onPrevious?()
    }
    
    @objc private func handleSwipe(_ gesture: UIPanGestureRecognizer) {
        let translation = gesture.translation(in: self)
        let velocity = gesture.velocity(in: self)
        
        switch gesture.state {
        case .changed:
            if translation.y > 0 {
                transform = CGAffineTransform(translationX: 0, y: translation.y)
                let fadeProgress = min(translation.y / dismissThreshold, 1.0)
                alpha = 1.0 - (fadeProgress * 0.5)
            }
            
        case .ended, .cancelled:
            let shouldDismiss = translation.y > dismissThreshold || velocity.y > 500
            
            if shouldDismiss {
                let distanceRemaining = frame.height - translation.y
                let velocityAdjusted = max(abs(velocity.y), 800)
                let duration = min(Double(distanceRemaining / velocityAdjusted), 0.3)
                
                UIView.animate(withDuration: duration, delay: 0, options: .curveEaseOut) {
                    self.transform = CGAffineTransform(translationX: 0, y: self.frame.height + 20)
                    self.alpha = 0
                } completion: { _ in
                    self.transform = .identity
                    self.isHidden = true
                    self.alpha = 1.0
                    self.onDismiss?()
                }
            } else {
                UIView.animate(withDuration: 0.3, delay: 0, usingSpringWithDamping: 0.7, initialSpringVelocity: 0.5, options: .curveEaseOut) {
                    self.transform = .identity
                    self.alpha = 1.0
                }
            }
            
        default:
            break
        }
    }
    
    // MARK: - Public Methods
    func configure(audiobook: ListenerAudiobook, progress: Float, isPlaying: Bool) {
        titleLabel.text = audiobook.title
        authorLabel.text = audiobook.authorName
        progressView.progress = progress
        coverImageView.setListenerCoverImage(
            fromCandidates: audiobook.coverImageCandidates,
            placeholder: UIImage(systemName: "book.closed.fill"),
            contentMode: .scaleAspectFill
        )
        
        // Update play/pause button
        let iconName = isPlaying ? "pause.fill" : "play.fill"
        playPauseButton.setImage(UIImage(systemName: iconName), for: .normal)
    }
    
    func updateProgress(_ progress: Float) {
        progressView.progress = progress
    }
    
    func updatePlayPauseState(isPlaying: Bool) {
        let iconName = isPlaying ? "pause.fill" : "play.fill"
        playPauseButton.setImage(UIImage(systemName: iconName), for: .normal)
    }
    
    func show(animated: Bool = true) {
        isHidden = false
        if animated {
            alpha = 0
            UIView.animate(withDuration: 0.3) {
                self.alpha = 1
            }
        }
    }
    
    func hide(animated: Bool = true) {
        if animated {
            UIView.animate(withDuration: 0.3) {
                self.alpha = 0
            } completion: { _ in
                self.isHidden = true
            }
        } else {
            isHidden = true
        }
    }
}
