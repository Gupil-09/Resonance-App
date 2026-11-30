//
//  AudiobookPlayerViewController.swift
//  Resonance
//
//  Created on 18/12/25.
//

import UIKit
import AVFoundation

class AudiobookPlayerViewController: UIViewController {
    
    // MARK: - Properties
    private var audioPlayer: AVAudioPlayer?
    private var book: Book?
    private var progressUpdateTimer: Timer?
    
    // MARK: - UI Components
    private let closeButton = UIButton(type: .system)
    private let previousChapterButton = UIButton(type: .system)
    private let nextChapterButton = UIButton(type: .system)
    private let coverImageView = UIImageView()
    private let titleLabel = UILabel()
    private let authorLabel = UILabel()
    private let progressSlider = UISlider()
    private let currentTimeLabel = UILabel()
    private let totalTimeLabel = UILabel()
    private let playPauseButton = UIButton(type: .system)
    private let rewind15Button = UIButton(type: .system)
    private let forward15Button = UIButton(type: .system)
    
    // MARK: - Lifecycle
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupAudioSession()
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        audioPlayer?.stop()
        progressUpdateTimer?.invalidate()
    }
    
    // MARK: - Configuration
    
    func configure(with book: Book, audioURL: URL) {
        self.book = book
        setupAudioPlayer(url: audioURL)
        updateBookInfo()
    }
    
    // MARK: - Setup
    
    private func setupUI() {
        view.backgroundColor = .systemBackground
        
        // Close button
        closeButton.setImage(UIImage(systemName: "chevron.down"), for: .normal)
        closeButton.tintColor = .systemGray
        closeButton.addTarget(self, action: #selector(closeButtonTapped), for: .touchUpInside)
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(closeButton)
        
        // Previous chapter button (left arrow)
        previousChapterButton.setImage(UIImage(systemName: "chevron.left"), for: .normal)
        previousChapterButton.tintColor = .label
        previousChapterButton.addTarget(self, action: #selector(previousChapterTapped), for: .touchUpInside)
        previousChapterButton.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(previousChapterButton)
        
        // Next chapter button (right arrow)
        nextChapterButton.setImage(UIImage(systemName: "chevron.right"), for: .normal)
        nextChapterButton.tintColor = .label
        nextChapterButton.addTarget(self, action: #selector(nextChapterTapped), for: .touchUpInside)
        nextChapterButton.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(nextChapterButton)
        
        // Cover image
        coverImageView.contentMode = .scaleAspectFill
        coverImageView.clipsToBounds = true
        coverImageView.layer.cornerRadius = 16
        coverImageView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(coverImageView)
        
        // Title
        titleLabel.font = .systemFont(ofSize: 24, weight: .bold)
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 2
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(titleLabel)
        
        // Author
        authorLabel.font = .systemFont(ofSize: 16, weight: .regular)
        authorLabel.textColor = .secondaryLabel
        authorLabel.textAlignment = .center
        authorLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(authorLabel)
        
        // Progress slider
        progressSlider.minimumValue = 0
        progressSlider.maximumValue = 1
        progressSlider.value = 0
        progressSlider.addTarget(self, action: #selector(sliderChanged), for: .valueChanged)
        progressSlider.addTarget(self, action: #selector(sliderReleased), for: [.touchUpInside, .touchUpOutside])
        progressSlider.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(progressSlider)
        
        // Time labels
        currentTimeLabel.text = "0:00"
        currentTimeLabel.font = .monospacedDigitSystemFont(ofSize: 14, weight: .regular)
        currentTimeLabel.textColor = .secondaryLabel
        currentTimeLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(currentTimeLabel)
        
        totalTimeLabel.text = "0:00"
        totalTimeLabel.font = .monospacedDigitSystemFont(ofSize: 14, weight: .regular)
        totalTimeLabel.textColor = .secondaryLabel
        totalTimeLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(totalTimeLabel)
        
        // Rewind button
        rewind15Button.setImage(UIImage(systemName: "gobackward.15"), for: .normal)
        rewind15Button.tintColor = .label
        rewind15Button.contentVerticalAlignment = .fill
        rewind15Button.contentHorizontalAlignment = .fill
        rewind15Button.addTarget(self, action: #selector(rewind15Tapped), for: .touchUpInside)
        rewind15Button.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(rewind15Button)
        
        // Play/Pause button
        playPauseButton.setImage(UIImage(systemName: "play.circle.fill"), for: .normal)
        playPauseButton.tintColor = .label
        playPauseButton.contentVerticalAlignment = .fill
        playPauseButton.contentHorizontalAlignment = .fill
        playPauseButton.addTarget(self, action: #selector(playPauseTapped), for: .touchUpInside)
        playPauseButton.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(playPauseButton)
        
        // Forward button
        forward15Button.setImage(UIImage(systemName: "goforward.15"), for: .normal)
        forward15Button.tintColor = .label
        forward15Button.contentVerticalAlignment = .fill
        forward15Button.contentHorizontalAlignment = .fill
        forward15Button.addTarget(self, action: #selector(forward15Tapped), for: .touchUpInside)
        forward15Button.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(forward15Button)
        
        // Layout
        NSLayoutConstraint.activate([
            // Close button (top center)
            closeButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
            closeButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            closeButton.widthAnchor.constraint(equalToConstant: 32),
            closeButton.heightAnchor.constraint(equalToConstant: 32),
            
            // Previous chapter button (top left)
            previousChapterButton.centerYAnchor.constraint(equalTo: closeButton.centerYAnchor),
            previousChapterButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            previousChapterButton.widthAnchor.constraint(equalToConstant: 32),
            previousChapterButton.heightAnchor.constraint(equalToConstant: 32),
            
            // Next chapter button (top right)
            nextChapterButton.centerYAnchor.constraint(equalTo: closeButton.centerYAnchor),
            nextChapterButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            nextChapterButton.widthAnchor.constraint(equalToConstant: 32),
            nextChapterButton.heightAnchor.constraint(equalToConstant: 32),
            
            // Cover image
            coverImageView.topAnchor.constraint(equalTo: closeButton.bottomAnchor, constant: 32),
            coverImageView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            coverImageView.widthAnchor.constraint(equalToConstant: 280),
            coverImageView.heightAnchor.constraint(equalToConstant: 280),
            
            // Title
            titleLabel.topAnchor.constraint(equalTo: coverImageView.bottomAnchor, constant: 32),
            titleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 32),
            titleLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -32),
            
            // Author
            authorLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 8),
            authorLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 32),
            authorLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -32),
            
            // Progress slider
            progressSlider.topAnchor.constraint(equalTo: authorLabel.bottomAnchor, constant: 40),
            progressSlider.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 32),
            progressSlider.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -32),
            
            // Time labels
            currentTimeLabel.topAnchor.constraint(equalTo: progressSlider.bottomAnchor, constant: 8),
            currentTimeLabel.leadingAnchor.constraint(equalTo: progressSlider.leadingAnchor),
            
            totalTimeLabel.topAnchor.constraint(equalTo: progressSlider.bottomAnchor, constant: 8),
            totalTimeLabel.trailingAnchor.constraint(equalTo: progressSlider.trailingAnchor),
            
            // Controls
            playPauseButton.topAnchor.constraint(equalTo: currentTimeLabel.bottomAnchor, constant: 32),
            playPauseButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            playPauseButton.widthAnchor.constraint(equalToConstant: 80),
            playPauseButton.heightAnchor.constraint(equalToConstant: 80),
            
            rewind15Button.centerYAnchor.constraint(equalTo: playPauseButton.centerYAnchor),
            rewind15Button.trailingAnchor.constraint(equalTo: playPauseButton.leadingAnchor, constant: -40),
            rewind15Button.widthAnchor.constraint(equalToConstant: 50),
            rewind15Button.heightAnchor.constraint(equalToConstant: 50),
            
            forward15Button.centerYAnchor.constraint(equalTo: playPauseButton.centerYAnchor),
            forward15Button.leadingAnchor.constraint(equalTo: playPauseButton.trailingAnchor, constant: 40),
            forward15Button.widthAnchor.constraint(equalToConstant: 50),
            forward15Button.heightAnchor.constraint(equalToConstant: 50)
        ])
    }
    
    private func setupAudioSession() {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
        }
    }
    
    private func setupAudioPlayer(url: URL) {
        do {
            audioPlayer = try AVAudioPlayer(contentsOf: url)
            audioPlayer?.prepareToPlay()
            audioPlayer?.delegate = self
            
            if let duration = audioPlayer?.duration {
                totalTimeLabel.text = formatTime(duration)
                progressSlider.maximumValue = Float(duration)
            }
            
        } catch {
            showErrorAlert(message: "Failed to load audiobook file.")
        }
    }
    
    private func updateBookInfo() {
        guard let book = book else { return }
        
        titleLabel.text = book.title
        if let author = AuthorDataModel.shared.getAuthorById(book.authorId) {
            authorLabel.text = author.listenerDisplayName
        } else {
            authorLabel.text = "Unknown Author"
        }
        
        let remoteURL = book.coverImageURL?.trimmingCharacters(in: .whitespacesAndNewlines)
        let localPath = book.coverImagePath?.trimmingCharacters(in: .whitespacesAndNewlines)
        let preferredSource = (remoteURL?.isEmpty == false) ? remoteURL : localPath

        if let preferredSource, !preferredSource.isEmpty {
            coverImageView.setListenerCoverImage(
                from: preferredSource,
                placeholder: UIImage(systemName: "book.closed.fill"),
                contentMode: .scaleAspectFill
            )
        } else {
            setPlaceholderCover()
        }
    }
    
    private func setPlaceholderCover() {
        let config = UIImage.SymbolConfiguration(pointSize: 80, weight: .regular)
        coverImageView.image = UIImage(systemName: "book.closed.fill", withConfiguration: config)
        coverImageView.tintColor = UIColor(white: 0.5, alpha: 1)
        coverImageView.contentMode = .center
        coverImageView.backgroundColor = UIColor(white: 0.95, alpha: 1)
    }
    
    // MARK: - Actions
    
    @objc private func closeButtonTapped() {
        dismiss(animated: true)
    }
    
    @objc private func playPauseTapped() {
        guard let player = audioPlayer else { return }
        
        if player.isPlaying {
            player.pause()
            playPauseButton.setImage(UIImage(systemName: "play.circle.fill"), for: .normal)
            progressUpdateTimer?.invalidate()
        } else {
            player.play()
            playPauseButton.setImage(UIImage(systemName: "pause.circle.fill"), for: .normal)
            startProgressTimer()
        }
    }
    
    @objc private func rewind15Tapped() {
        guard let player = audioPlayer else { return }
        player.currentTime = max(0, player.currentTime - 15)
        updateProgress()
    }
    
    @objc private func forward15Tapped() {
        guard let player = audioPlayer else { return }
        player.currentTime = min(player.duration, player.currentTime + 15)
        updateProgress()
    }
    
    @objc private func previousChapterTapped() {
        // TODO: Implement previous chapter navigation
    }
    
    @objc private func nextChapterTapped() {
        // TODO: Implement next chapter navigation  
    }
    
    @objc private func sliderChanged() {
        // Pause updates while user is scrubbing
        progressUpdateTimer?.invalidate()
    }
    
    @objc private func sliderReleased() {
        guard let player = audioPlayer else { return }
        player.currentTime = TimeInterval(progressSlider.value)
        updateProgress()
        
        if player.isPlaying {
            startProgressTimer()
        }
    }
    
    // MARK: - Helpers
    
    private func startProgressTimer() {
        progressUpdateTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            self?.updateProgress()
        }
    }
    
    private func updateProgress() {
        guard let player = audioPlayer else { return }
        currentTimeLabel.text = formatTime(player.currentTime)
        progressSlider.value = Float(player.currentTime)
    }
    
    private func formatTime(_ time: TimeInterval) -> String {
        let minutes = Int(time) / 60
        let seconds = Int(time) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
    
    private func showErrorAlert(message: String) {
        let alert = UIAlertController(
            title: "Error",
            message: message,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "OK", style: .default) { [weak self] _ in
            self?.dismiss(animated: true)
        })
        present(alert, animated: true)
    }
}

// MARK: - AVAudioPlayerDelegate

extension AudiobookPlayerViewController: AVAudioPlayerDelegate {
    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        playPauseButton.setImage(UIImage(systemName: "play.circle.fill"), for: .normal)
        progressUpdateTimer?.invalidate()
        player.currentTime = 0
        updateProgress()
    }
    
    func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        showErrorAlert(message: "Failed to play audiobook.")
    }
}
