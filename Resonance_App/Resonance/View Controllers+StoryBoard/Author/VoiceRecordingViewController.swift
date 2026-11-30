//
//  RecordingViewController.swift
//  Gupil's Screens
//
//  Created by Gupil  on 25/11/25.
//

import UIKit
import AVFoundation

class VoiceRecordingViewController: UITableViewController {
    
    // MARK: - IBOutlets
    @IBOutlet weak var circlesContainer: UIView!
    @IBOutlet weak var outerCircle: UIView!
    @IBOutlet weak var middleCircle: UIView!
    @IBOutlet weak var innerCircle: UIView!
    @IBOutlet weak var timerLabel: UILabel!
    @IBOutlet weak var timerSubtitle: UILabel!
    @IBOutlet weak var sampleTextLabel: UILabel!
    @IBOutlet weak var stopButton: UIButton!
    
    // MARK: - Properties
    private var recordingTimer: Timer?
    private var elapsedTime: TimeInterval = 0
    private let maxDuration: TimeInterval = 10.0
    private var audioRecorder: AVAudioRecorder?
    
    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        
        setupUI()
        startRecording()
        startTimer()
        startPulseAnimation()
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopRecording()
        stopTimer()
        stopPulseAnimation()
    }
    
    // MARK: - Setup
    private func setupUI() {
        tableView.allowsSelection = false
        
        // Update timer subtitle with max duration
        timerSubtitle.text = "/0:\(Int(maxDuration)) maximum"
        
        // Navigation bar appearance
        if let navBar = navigationController?.navigationBar {
            navBar.tintColor = UIColor(red: 0.035, green: 0.663, blue: 0.635, alpha: 1.0)
            navBar.titleTextAttributes = [.foregroundColor: UIColor.white]
        }
    }
    
    // MARK: - Recording
    private func startRecording() {
        let audioSession = AVAudioSession.sharedInstance()
        
        do {
            try audioSession.setCategory(.playAndRecord, mode: .default)
            try audioSession.setActive(true)
            
            let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            let audioFilename = documentsPath.appendingPathComponent("recording_\(Date().timeIntervalSince1970).wav")
            
            let settings: [String: Any] = [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVSampleRateKey: 44100,
                AVNumberOfChannelsKey: 1,
                AVLinearPCMBitDepthKey: 16,
                AVLinearPCMIsBigEndianKey: false,
                AVLinearPCMIsFloatKey: false
            ]
            
            audioRecorder = try AVAudioRecorder(url: audioFilename, settings: settings)
            audioRecorder?.delegate = self
            audioRecorder?.isMeteringEnabled = true
            audioRecorder?.prepareToRecord()
            audioRecorder?.record()
            
        } catch {
            showErrorAlert(message: "Failed to start recording: \(error.localizedDescription)")
        }
    }
    
    private func stopRecording() {
        audioRecorder?.stop()
        
        do {
            try AVAudioSession.sharedInstance().setActive(false)
        } catch {
        }
    }
    
    // MARK: - Timer
    private func startTimer() {
        elapsedTime = 0
        updateTimerDisplay()
        
        recordingTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            
            self.elapsedTime += 1
            self.updateTimerDisplay()
            
            if self.elapsedTime >= self.maxDuration {
                self.handleRecordingComplete()
            }
        }
    }
    
    private func stopTimer() {
        recordingTimer?.invalidate()
        recordingTimer = nil
    }
    
    private func updateTimerDisplay() {
        let minutes = Int(elapsedTime) / 60
        let seconds = Int(elapsedTime) % 60
        timerLabel.text = String(format: "%d:%02d", minutes, seconds)
    }
    
    // MARK: - Animation
    private func startPulseAnimation() {
        // Pulse animation for outer circle
        let outerPulse = CABasicAnimation(keyPath: "transform.scale")
        outerPulse.fromValue = 1.0
        outerPulse.toValue = 1.15
        outerPulse.duration = 1.5
        outerPulse.autoreverses = true
        outerPulse.repeatCount = .infinity
        outerPulse.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        outerCircle.layer.add(outerPulse, forKey: "outerPulse")
        
        // Fade animation for outer circle
        let outerFade = CABasicAnimation(keyPath: "opacity")
        outerFade.fromValue = 1.0
        outerFade.toValue = 0.3
        outerFade.duration = 1.5
        outerFade.autoreverses = true
        outerFade.repeatCount = .infinity
        outerFade.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        outerCircle.layer.add(outerFade, forKey: "outerFade")
        
        // Pulse animation for middle circle
        let middlePulse = CABasicAnimation(keyPath: "transform.scale")
        middlePulse.fromValue = 1.0
        middlePulse.toValue = 1.1
        middlePulse.duration = 1.5
        middlePulse.autoreverses = true
        middlePulse.repeatCount = .infinity
        middlePulse.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        middlePulse.beginTime = CACurrentMediaTime() + 0.25
        middleCircle.layer.add(middlePulse, forKey: "middlePulse")
        
        // Fade animation for middle circle
        let middleFade = CABasicAnimation(keyPath: "opacity")
        middleFade.fromValue = 1.0
        middleFade.toValue = 0.5
        middleFade.duration = 1.5
        middleFade.autoreverses = true
        middleFade.repeatCount = .infinity
        middleFade.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        middleFade.beginTime = CACurrentMediaTime() + 0.25
        middleCircle.layer.add(middleFade, forKey: "middleFade")
        
        // Subtle pulse for inner circle
        let innerPulse = CABasicAnimation(keyPath: "transform.scale")
        innerPulse.fromValue = 1.0
        innerPulse.toValue = 1.05
        innerPulse.duration = 1.5
        innerPulse.autoreverses = true
        innerPulse.repeatCount = .infinity
        innerPulse.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        innerPulse.beginTime = CACurrentMediaTime() + 0.5
        innerCircle.layer.add(innerPulse, forKey: "innerPulse")
    }
    
    private func stopPulseAnimation() {
        outerCircle.layer.removeAllAnimations()
        middleCircle.layer.removeAllAnimations()
        innerCircle.layer.removeAllAnimations()
    }
    
    // MARK: - Actions
    @IBAction func stopRecordingTapped(_ sender: UIButton) {
        handleRecordingComplete()
    }
    
    private func handleRecordingComplete() {
        stopTimer()
        stopRecording()
        stopPulseAnimation()
        
        // Navigate to ConfirmVoiceRecording screen using segue
        performSegue(withIdentifier: "showConfirmRecording", sender: nil)
    }
    
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        if segue.identifier == "showConfirmRecording",
           let confirmVC = segue.destination as? ConfirmVoiceRecordingViewController {
            confirmVC.audioFileURL = audioRecorder?.url
        }
    }
    
    private func showErrorAlert(message: String) {
        let alert = UIAlertController(title: "Error", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}

// MARK: - AVAudioRecorderDelegate
extension VoiceRecordingViewController: AVAudioRecorderDelegate {
    func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        if !flag {
            showErrorAlert(message: "Recording failed. Please try again.")
        }
    }
    
    func audioRecorderEncodeErrorDidOccur(_ recorder: AVAudioRecorder, error: Error?) {
        if let error = error {
            showErrorAlert(message: "Recording error: \(error.localizedDescription)")
        }
    }
}
