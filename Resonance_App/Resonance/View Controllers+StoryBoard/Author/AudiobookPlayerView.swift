//
//  AudiobookPlayerView.swift
//  Resonance
//
//  Created on 18/12/25.
//

import UIKit
import AVFoundation

class AudiobookPlayerView: UIView, AVAudioPlayerDelegate {
    
    // MARK: - Properties
    private var audioPlayer: AVAudioPlayer?
    private var playButton: UIButton!
    private var progressSlider: UISlider!
    private var currentTimeLabel: UILabel!
    private var totalTimeLabel: UILabel!
    private var progressUpdateTimer: Timer?
    
    // MARK: - Initialization
    
    init(audioURL: URL) {
        super.init(frame: .zero)
        setupAudioPlayer(url: audioURL)
        setupUI()
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupUI()
    }
    
    // MARK: - Setup
    
    private func setupAudioPlayer(url: URL) {
        do {
            audioPlayer = try AVAudioPlayer(contentsOf: url)
            audioPlayer?.prepareToPlay()
            audioPlayer?.delegate = self
        } catch {
        }
    }
    
    private func setupUI() {
        backgroundColor = .systemBackground
        
        // Play/Pause button
        playButton = UIButton(type: .system)
        playButton.setTitle(" Play", for: .normal)
        playButton.titleLabel?.font = .systemFont(ofSize: 16, weight: .medium)
        playButton.addTarget(self, action: #selector(togglePlayPause), for: .touchUpInside)
        playButton.translatesAutoresizingMaskIntoConstraints = false
        addSubview(playButton)
        
        // Progress slider
        progressSlider = UISlider()
        progressSlider.minimumValue = 0
        progressSlider.maximumValue = 1
        progressSlider.value = 0
        progressSlider.addTarget(self, action: #selector(seekAudio), for: .valueChanged)
        progressSlider.translatesAutoresizingMaskIntoConstraints = false
        addSubview(progressSlider)
        
        // Time labels
        currentTimeLabel = UILabel()
        currentTimeLabel.text = "0:00"
        currentTimeLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        currentTimeLabel.textColor = .secondaryLabel
        currentTimeLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(currentTimeLabel)
        
        totalTimeLabel = UILabel()
        totalTimeLabel.text = formatTime(audioPlayer?.duration ?? 0)
        totalTimeLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        totalTimeLabel.textColor = .secondaryLabel
        totalTimeLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(totalTimeLabel)
        
        // Layout constraints
        NSLayoutConstraint.activate([
            // Play button
            playButton.topAnchor.constraint(equalTo: topAnchor, constant: 16),
            playButton.centerXAnchor.constraint(equalTo: centerXAnchor),
            
            // Slider
            progressSlider.topAnchor.constraint(equalTo: playButton.bottomAnchor, constant: 16),
            progressSlider.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            progressSlider.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),
            
            // Time labels
            currentTimeLabel.topAnchor.constraint(equalTo: progressSlider.bottomAnchor, constant: 8),
            currentTimeLabel.leadingAnchor.constraint(equalTo: progressSlider.leadingAnchor),
            currentTimeLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -16),
            
            totalTimeLabel.topAnchor.constraint(equalTo: progressSlider.bottomAnchor, constant: 8),
            totalTimeLabel.trailingAnchor.constraint(equalTo: progressSlider.trailingAnchor),
            totalTimeLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -16)
        ])
    }
    
    // MARK: - Actions
    
    @objc private func togglePlayPause() {
        guard let player = audioPlayer else { return }
        
        if player.isPlaying {
            player.pause()
            playButton.setTitle(" Play", for: .normal)
            stopProgressUpdates()
        } else {
            player.play()
            playButton.setTitle(" Pause", for: .normal)
            startProgressUpdates()
        }
    }
    
    @objc private func seekAudio() {
        guard let player = audioPlayer else { return }
        let newTime = Double(progressSlider.value) * player.duration
        player.currentTime = newTime
        currentTimeLabel.text = formatTime(newTime)
    }
    
    // MARK: - Progress Updates
    
    private func startProgressUpdates() {
        stopProgressUpdates()
        progressUpdateTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] timer in
            guard let self = self, let player = self.audioPlayer else {
                timer.invalidate()
                return
            }
            
            if !player.isPlaying {
                timer.invalidate()
                return
            }
            
            self.progressSlider.value = Float(player.currentTime / player.duration)
            self.currentTimeLabel.text = self.formatTime(player.currentTime)
        }
    }
    
    private func stopProgressUpdates() {
        progressUpdateTimer?.invalidate()
        progressUpdateTimer = nil
    }
    
    // MARK: - Helpers
    
    private func formatTime(_ seconds: TimeInterval) -> String {
        let mins = Int(seconds) / 60
        let secs = Int(seconds) % 60
        return String(format: "%d:%02d", mins, secs)
    }
    
    // MARK: - AVAudioPlayerDelegate
    
    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        playButton.setTitle(" Play", for: .normal)
        stopProgressUpdates()
        progressSlider.value = 0
        currentTimeLabel.text = "0:00"
    }
    
    // MARK: - Cleanup
    
    deinit {
        stopProgressUpdates()
        audioPlayer?.stop()
    }
}
