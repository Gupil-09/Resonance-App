//
//  ConfirmVoiceRecordingViewController.swift
//  Gupil's Screens
//
//  Created by Gupil  on 25/11/25.
//

import UIKit
import AVFoundation

class ConfirmVoiceRecordingViewController: UITableViewController {
    
    // MARK: - IBOutlets
    @IBOutlet weak var durationLabel: UILabel!
    @IBOutlet weak var playButton: UIButton!
    @IBOutlet weak var waveformContainer: UIView!
    @IBOutlet weak var saveButton: UIButton!
    @IBOutlet weak var recordAgainButton: UIButton!
    
    // MARK: - Properties
    var audioFileURL: URL?
    private var audioPlayer: AVAudioPlayer?
    private var isPlaying = false
    private var waveformBars: [UIView] = []
    private var waveformTimer: Timer?
    private weak var namePromptAlert: UIAlertController?
    
    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        
        setupUI()
        setupWaveform()
        loadAudioFile()
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopPlayback()
    }
    
    // MARK: - Setup
    private func setupUI() {
        tableView.allowsSelection = false
        
        // Navigation bar appearance
        if let navBar = navigationController?.navigationBar {
            navBar.tintColor = UIColor(red: 0.035, green: 0.663, blue: 0.635, alpha: 1.0)
            navBar.titleTextAttributes = [.foregroundColor: UIColor.white]
        }
    }
    
    private func setupWaveform() {
        // Create animated waveform bars
        let barCount = 40
        let barSpacing: CGFloat = 3
        let tealColor = UIColor(red: 0.035, green: 0.663, blue: 0.635, alpha: 1.0)
        
        waveformContainer.subviews.forEach { $0.removeFromSuperview() }
        waveformBars.removeAll()
        
        let stackView = UIStackView()
        stackView.axis = .horizontal
        stackView.alignment = .center
        stackView.distribution = .fillEqually
        stackView.spacing = barSpacing
        stackView.translatesAutoresizingMaskIntoConstraints = false
        
        waveformContainer.addSubview(stackView)
        
        NSLayoutConstraint.activate([
            stackView.leadingAnchor.constraint(equalTo: waveformContainer.leadingAnchor),
            stackView.trailingAnchor.constraint(equalTo: waveformContainer.trailingAnchor),
            stackView.topAnchor.constraint(equalTo: waveformContainer.topAnchor),
            stackView.bottomAnchor.constraint(equalTo: waveformContainer.bottomAnchor)
        ])
        
        for _ in 0..<barCount {
            let bar = UIView()
            bar.backgroundColor = tealColor
            bar.layer.cornerRadius = 2
            bar.translatesAutoresizingMaskIntoConstraints = false
            
            stackView.addArrangedSubview(bar)
            
            // Set constraints after adding to view hierarchy
            let heightMultiplier = CGFloat.random(in: 0.3...1.0)
            bar.heightAnchor.constraint(equalTo: waveformContainer.heightAnchor, multiplier: heightMultiplier).isActive = true
            bar.widthAnchor.constraint(equalToConstant: 3).isActive = true
            
            waveformBars.append(bar)
        }
    }
    
    private func loadAudioFile() {
        // If audioFileURL is provided, load it
        // Otherwise, try to find the most recent recording
        if audioFileURL == nil {
            audioFileURL = getLatestRecording()
        }
        
        guard let url = audioFileURL else {
            showErrorAlert(message: "No audio file found.")
            return
        }
        
        do {
            audioPlayer = try AVAudioPlayer(contentsOf: url)
            audioPlayer?.delegate = self
            audioPlayer?.prepareToPlay()
            
            // Update duration label
            let duration = audioPlayer?.duration ?? 0
            let safeDuration = duration.isFinite ? duration : 0
            let minutes = Int(safeDuration) / 60
            let seconds = Int(safeDuration) % 60
            durationLabel.text = String(format: "%d:%02d", minutes, seconds)
            
        } catch {
            showErrorAlert(message: "Failed to load audio file: \(error.localizedDescription)")
        }
    }
    
    private func getLatestRecording() -> URL? {
        let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        
        do {
            let files = try FileManager.default.contentsOfDirectory(at: documentsPath, includingPropertiesForKeys: [.creationDateKey], options: .skipsHiddenFiles)
            
            let audioFiles = files.filter { ["wav", "m4a"].contains($0.pathExtension.lowercased()) }
                .sorted { file1, file2 in
                    let date1 = (try? file1.resourceValues(forKeys: [.creationDateKey]))?.creationDate ?? Date.distantPast
                    let date2 = (try? file2.resourceValues(forKeys: [.creationDateKey]))?.creationDate ?? Date.distantPast
                    return date1 > date2
                }
            
            return audioFiles.first
        } catch {
            return nil
        }
    }
    
    // MARK: - Playback
    private func startPlayback() {
        guard let player = audioPlayer else { return }
        
        player.play()
        isPlaying = true
        updatePlayButtonState()
        startWaveformAnimation()
    }
    
    private func stopPlayback() {
        audioPlayer?.stop()
        audioPlayer?.currentTime = 0
        isPlaying = false
        updatePlayButtonState()
        stopWaveformAnimation()
    }
    
    private func pausePlayback() {
        audioPlayer?.pause()
        isPlaying = false
        updatePlayButtonState()
        stopWaveformAnimation()
    }
    
    private func updatePlayButtonState() {
        let imageName = isPlaying ? "pause.circle.fill" : "play.circle.fill"
        let config = UIImage.SymbolConfiguration(pointSize: 48, weight: .regular)
        playButton.setImage(UIImage(systemName: imageName, withConfiguration: config), for: .normal)
    }
    
    // MARK: - Waveform Animation
    private func startWaveformAnimation() {
        waveformTimer?.invalidate()
        
        waveformTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            
            for bar in self.waveformBars {
                let randomScale = CGFloat.random(in: 0.5...1.2)
                UIView.animate(withDuration: 0.1) {
                    bar.transform = CGAffineTransform(scaleX: 1.0, y: randomScale)
                }
            }
        }
    }
    
    private func stopWaveformAnimation() {
        waveformTimer?.invalidate()
        waveformTimer = nil
        
        UIView.animate(withDuration: 0.3) {
            self.waveformBars.forEach { $0.transform = .identity }
        }
    }
    
    // MARK: - Alert
    private func showErrorAlert(message: String) {
        let alert = UIAlertController(title: "Error", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
    
    private func showSuccessAlert() {
        let alert = UIAlertController(
            title: "Voice Sample Saved",
            message: "Your voice sample has been saved successfully and is being processed.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "OK", style: .default) { [weak self] _ in
            guard let self, let nav = self.navigationController else { return }
            if nav.restorationIdentifier == "DraftVoiceRecordingFlowNav" {
                nav.dismiss(animated: true)
            } else {
                nav.popToRootViewController(animated: true)
            }
        })
        present(alert, animated: true)
    }
    
    // MARK: - IBActions
    @IBAction func playButtonTapped(_ sender: UIButton) {
        if isPlaying {
            pausePlayback()
        } else {
            startPlayback()
        }
    }
    
    @IBAction func saveVoiceSampleTapped(_ sender: UIButton) {
        promptForRecordingName()
    }

    private func promptForRecordingName() {
        let alert = UIAlertController(
            title: "Name Recording",
            message: "Enter a name for this voice recording.",
            preferredStyle: .alert
        )

        alert.addTextField { textField in
            textField.placeholder = "Recording name"
            textField.clearButtonMode = .whileEditing
            textField.addTarget(self, action: #selector(self.recordingNameChanged(_:)), for: .editingChanged)
        }

        let cancelAction = UIAlertAction(title: "Cancel", style: .cancel)
        let okAction = UIAlertAction(title: "OK", style: .default) { [weak self, weak alert] _ in
            guard
                let self,
                let rawName = alert?.textFields?.first?.text,
                !rawName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            else {
                return
            }
            self.saveVoiceSample(named: rawName)
        }
        okAction.isEnabled = false

        alert.addAction(cancelAction)
        alert.addAction(okAction)

        namePromptAlert = alert
        present(alert, animated: true)
    }

    @objc
    private func recordingNameChanged(_ sender: UITextField) {
        let hasText = !(sender.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        namePromptAlert?.actions.first(where: { $0.style == .default })?.isEnabled = hasText
    }

    private func saveVoiceSample(named recordingName: String) {
        guard let audioURL = audioFileURL else {
            showErrorAlert(message: "No audio file to save")
            return
        }
        
        // Get current user
        guard let currentUser = UserDataModel.shared.getCurrentUser() else {
            showErrorAlert(message: "Error: No user logged in")
            return
        }
        
        // Get or create author
        var author: Author
        if let existingAuthor = AuthorDataModel.shared.getAuthor(for: currentUser.id) {
            author = existingAuthor
        } else {
            let penName = UserDefaults.standard.string(forKey: "author_pen_name_\(currentUser.id.uuidString)") ?? currentUser.fullName
            author = Author(userId: currentUser.id, penName: penName, bio: nil, genres: [])
            AuthorDataModel.shared.createAuthor(author)
        }
        
        // Save audio file using FileStorageManager
        let sanitizedName = sanitizeRecordingName(recordingName)
        let uniqueSuffix = String(UUID().uuidString.prefix(8))
        let filename = "voice_sample_\(author.id.uuidString)_\(sanitizedName)__\(uniqueSuffix).wav"
        if let savedPath = FileStorageManager.shared.saveAudioFile(from: audioURL, withName: filename) {
            // Update author with voice sample path
            if var updatedAuthor = AuthorDataModel.shared.getAuthor(for: currentUser.id) {
                updatedAuthor.voiceSamplePath = savedPath
                updatedAuthor.voiceCloneStatus = .ready
                AuthorDataModel.shared.updateAuthor(updatedAuthor)
            }

            // Upload every saved sample to Supabase so recordings are cloud-backed.
            Task { [userId = currentUser.id] in
                if let localURL = FileStorageManager.shared.getAudioFileURL(fromPath: savedPath) {
                    do {
                        let supabaseURL = try await AuthorDataModelSupabase.shared.uploadVoiceSample(
                            localURL,
                            for: author.id,
                            recordingName: recordingName,
                            sourceFileName: localURL.lastPathComponent
                        )
                        if var cloudAuthor = AuthorDataModel.shared.getAuthor(for: userId) {
                            cloudAuthor.voiceSamplePath = supabaseURL
                            cloudAuthor.voiceCloneStatus = .ready
                            AuthorDataModel.shared.updateAuthor(cloudAuthor)
                        }
                    } catch {
                    }
                }
            }
        } else {
            showErrorAlert(message: "Failed to save voice sample.")
            return
        }
        
        stopPlayback()
        showSuccessAlert()
    }

    private func sanitizeRecordingName(_ rawName: String) -> String {
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_ "))
        let filteredScalars = trimmed.unicodeScalars.map { scalar in
            allowed.contains(scalar) ? Character(scalar) : "_"
        }
        let normalized = String(filteredScalars)
            .replacingOccurrences(of: " ", with: "_")

        let collapsedUnderscores = normalized.replacingOccurrences(of: "_+", with: "_", options: .regularExpression)
        let stripped = collapsedUnderscores.trimmingCharacters(in: CharacterSet(charactersIn: "_"))
        return stripped.isEmpty ? "voice_sample" : stripped
    }
    
    @IBAction func recordAgainTapped(_ sender: UIButton) {
        stopPlayback()
        navigationController?.popViewController(animated: true)
    }
}

// MARK: - AVAudioPlayerDelegate
extension ConfirmVoiceRecordingViewController: AVAudioPlayerDelegate {
    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        isPlaying = false
        updatePlayButtonState()
        stopWaveformAnimation()
        player.currentTime = 0
    }
    
    func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        if let error = error {
            showErrorAlert(message: "Playback error: \(error.localizedDescription)")
        }
        isPlaying = false
        updatePlayButtonState()
        stopWaveformAnimation()
    }
}
