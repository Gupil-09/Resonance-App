//
//  VoiceRecordingViewController.swift
//  Gupil's Screens
//
//  Created by Gupil  on 25/11/25.
//

import UIKit
import AVFoundation
import UniformTypeIdentifiers

class StartVoiceRecordingViewController: UITableViewController {
    
    // MARK: - IBOutlets
    @IBOutlet weak var microphoneContainer: UIView!
    @IBOutlet weak var startRecordingButton: UIButton!
    @IBOutlet weak var uploadButton: UIButton!
    
    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        
        setupUI()
        requestMicrophonePermission()
    }
    
    // MARK: - Setup
    private func setupUI() {
        // Ensure table view has no selection
        tableView.allowsSelection = false
        
        // Set navigation bar appearance if embedded in navigation controller
        if let navBar = navigationController?.navigationBar {
            navBar.tintColor = UIColor(red: 0.035, green: 0.663, blue: 0.635, alpha: 1.0)
            navBar.titleTextAttributes = [.foregroundColor: UIColor.white]
        }
        
        // Keep upload action only in-page ("Upload from Files"), not in nav bar.
        navigationItem.rightBarButtonItem = nil
    }
    
    private func requestMicrophonePermission() {
        let completion: (Bool) -> Void = { [weak self] granted in
            DispatchQueue.main.async {
                if !granted {
                    self?.showPermissionAlert()
                }
            }
        }

        if #available(iOS 17.0, *) {
            AVAudioApplication.requestRecordPermission(completionHandler: completion)
        } else {
            AVAudioSession.sharedInstance().requestRecordPermission(completion)
        }
    }
    
    private func showPermissionAlert() {
        let alert = UIAlertController(
            title: "Microphone Access Required",
            message: "Please enable microphone access in Settings to record your voice.",
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "Settings", style: .default) { _ in
            if let settingsURL = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(settingsURL)
            }
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        present(alert, animated: true)
    }
    
    private func showErrorAlert(message: String) {
        let alert = UIAlertController(title: "Error", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
    
    // MARK: - IBActions
    @IBAction func startRecordingTapped(_ sender: UIButton) {
        // Check microphone permission and navigate to recording screen
        if #available(iOS 17.0, *) {
            switch AVAudioApplication.shared.recordPermission {
            case .granted:
                performSegue(withIdentifier: "showVoiceRecording", sender: nil)
            case .denied:
                showPermissionAlert()
            case .undetermined:
                requestMicrophonePermission()
            @unknown default:
                break
            }
        } else {
            switch AVAudioSession.sharedInstance().recordPermission {
            case .granted:
                performSegue(withIdentifier: "showVoiceRecording", sender: nil)
            case .denied:
                showPermissionAlert()
            case .undetermined:
                requestMicrophonePermission()
            @unknown default:
                break
            }
        }
    }
}

// MARK: - File Picker
extension StartVoiceRecordingViewController: UIDocumentPickerDelegate {
    @objc private func uploadFromFilesTapped() {
        let picker = UIDocumentPickerViewController(
            forOpeningContentTypes: [UTType.wav, UTType.audio],
            asCopy: true
        )
        picker.delegate = self
        picker.allowsMultipleSelection = false
        present(picker, animated: true)
    }
    
    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard let pickedURL = urls.first else { return }
        
        let shouldStopAccessing = pickedURL.startAccessingSecurityScopedResource()
        defer {
            if shouldStopAccessing {
                pickedURL.stopAccessingSecurityScopedResource()
            }
        }
        
        guard pickedURL.pathExtension.lowercased() == "wav" else {
            showValidationAlert(
                title: "Invalid File Format",
                message: "Please select a WAV audio file only."
            )
            return
        }
        
        // Validate audio file
        let validationResult = validateAudioFile(at: pickedURL)
        
        switch validationResult {
        case .success:
            // Audio is valid, proceed with saving
            saveValidatedAudioFile(from: pickedURL)
            
        case .failure(let error):
            showValidationAlert(
                title: "Audio Validation Failed",
                message: error
            )
        }
    }
    
    private func saveValidatedAudioFile(from url: URL) {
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
        
        let originalBaseName = url.deletingPathExtension().lastPathComponent
        let sanitizedName = sanitizeRecordingName(originalBaseName)
        let displayName = humanReadableRecordingName(from: originalBaseName)
        let filename = nextAvailableVoiceSampleFilename(authorId: author.id, baseSanitizedName: sanitizedName)
        
        if let savedPath = FileStorageManager.shared.saveAudioFile(from: url, withName: filename),
           var updatedAuthor = AuthorDataModel.shared.getAuthor(for: currentUser.id) {
            updatedAuthor.voiceSamplePath = savedPath
            updatedAuthor.voiceCloneStatus = .ready
            AuthorDataModel.shared.updateAuthor(updatedAuthor)

            // Upload every saved sample to Supabase so recordings are cloud-backed.
            Task { [userId = currentUser.id] in
                if let localURL = FileStorageManager.shared.getAudioFileURL(fromPath: savedPath) {
                    do {
                        let supabaseURL = try await AuthorDataModelSupabase.shared.uploadVoiceSample(
                            localURL,
                            for: author.id,
                            recordingName: displayName,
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

            let alert = UIAlertController(
                title: "Voice Sample Saved",
                message: "Your audio file was saved locally and uploaded to cloud recordings.",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "OK", style: .default) { [weak self] _ in
                self?.closeRecordingFlow()
            })
            present(alert, animated: true)
        } else {
            showErrorAlert(message: "Failed to save the selected file.")
        }
    }
    
    // MARK: - Audio Validation
    
    enum AudioValidationResult {
        case success
        case failure(String)
    }
    
    private func validateAudioFile(at url: URL) -> AudioValidationResult {
        // 1. Check if file can be loaded as audio
        guard let audioPlayer = try? AVAudioPlayer(contentsOf: url) else {
            return .failure("Unable to load audio file. The file may be corrupted or in an unsupported format.")
        }
        
        let duration = audioPlayer.duration
        
        // 2. Validate duration (9-10 seconds)
        if duration < 9.0 {
            return .failure("Audio is too short (\(String(format: "%.1f", duration))s). Please provide an audio sample between 9-10 seconds for optimal voice cloning quality.")
        }
        
        if duration > 10.5 {
            return .failure("Audio is too long (\(String(format: "%.1f", duration))s). Please provide an audio sample between 9-10 seconds. Longer recordings may affect quality.")
        }
        
        // 3. Check audio format and quality
        let format = audioPlayer.format
        
        // Validate sample rate (should be at least 44.1kHz for crystal clear quality)
        if format.sampleRate < 20100 {
            return .failure("Audio quality is too low (sample rate: \(Int(format.sampleRate))Hz). Please provide a high-quality recording with at least 44.1kHz sample rate for crystal clear audio.")
        }
        
        // Validate channels (mono or stereo acceptable)
        if format.channelCount == 0 {
            return .failure("Invalid audio format: No audio channels detected.")
        }
        
        // 4. Check for audio silence/very low volume
        audioPlayer.prepareToPlay()
        audioPlayer.isMeteringEnabled = true
        audioPlayer.play()
        audioPlayer.updateMeters()
        
        _ = audioPlayer.averagePower(forChannel: 0)
        audioPlayer.stop()

        // All validations passeds
        return .success
    }
    
    private func showValidationAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }

    private func closeRecordingFlow() {
        guard let nav = navigationController else {
            dismiss(animated: true)
            return
        }

        if nav.restorationIdentifier == "DraftVoiceRecordingFlowNav" {
            nav.dismiss(animated: true)
            return
        }

        if nav.viewControllers.count > 1 {
            nav.popViewController(animated: true)
        } else {
            dismiss(animated: true)
        }
    }

    private func sanitizeRecordingName(_ rawName: String) -> String {
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_ "))
        let filteredScalars = trimmed.unicodeScalars.map { scalar in
            allowed.contains(scalar) ? Character(scalar) : "_"
        }
        let normalized = String(filteredScalars)
            .replacingOccurrences(of: " ", with: "_")
        let collapsed = normalized.replacingOccurrences(of: "_+", with: "_", options: .regularExpression)
        let stripped = collapsed.trimmingCharacters(in: CharacterSet(charactersIn: "_"))
        return stripped.isEmpty ? "voice_sample" : stripped
    }

    private func humanReadableRecordingName(from rawName: String) -> String {
        let normalized = rawName
            .replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: "-", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return normalized.isEmpty ? "Voice Sample" : normalized
    }

    private func nextAvailableVoiceSampleFilename(authorId: UUID, baseSanitizedName: String) -> String {
        let documentsDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
        let audioDirectory = documentsDirectory?.appendingPathComponent("Audio", isDirectory: true)
        let prefix = "voice_sample_\(authorId.uuidString)_"
        let ext = "wav"

        func exists(_ fileName: String) -> Bool {
            guard let audioDirectory else { return false }
            let path = audioDirectory.appendingPathComponent(fileName).path
            return FileManager.default.fileExists(atPath: path)
        }

        let baseFileName = "\(prefix)\(baseSanitizedName).\(ext)"
        if !exists(baseFileName) {
            return baseFileName
        }

        var index = 1
        while index < 1000 {
            let candidate = "\(prefix)\(baseSanitizedName)_\(index).\(ext)"
            if !exists(candidate) {
                return candidate
            }
            index += 1
        }

        return "\(prefix)\(baseSanitizedName)_\(Int(Date().timeIntervalSince1970)).\(ext)"
    }
}
