//
//  ContinueListeningCell.swift
//  Resonance
//
//  Created by Ramanjot Singh on 19/11/25.
//

import UIKit

protocol ContinueListeningCellDelegate: AnyObject {
    func didTapPlay(for audiobook: ListenerAudiobook)
    func didTapDelete(for audiobook: ListenerAudiobook)
}

class ContinueListeningCell: UICollectionViewCell {
    
    weak var delegate: ContinueListeningCellDelegate?
    private var audiobook: ListenerAudiobook?
    
    // UI Elements to view the continue listening section
    @IBOutlet weak var containerView: UIView!
    @IBOutlet weak var playButton: UIButton!
    @IBOutlet weak var coverImageView: UIImageView!
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var authorLabel: UILabel!
    @IBOutlet weak var progressLabel: UILabel!
    @IBOutlet weak var progressBar: UIProgressView!
    @IBOutlet weak var moreButton: UIButton!
    
    override func awakeFromNib() {
        super.awakeFromNib()
        
        // Add target for play button programmatically
        playButton.addTarget(self, action: #selector(playTapped), for: .touchUpInside)
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        coverImageView.image = nil
    }
    
    func configure(with audiobook: ListenerAudiobook, progress: Double) {
        self.audiobook = audiobook
        
        titleLabel.text = audiobook.title
        authorLabel.text = audiobook.authorName
        progressLabel.text = "\(Int(progress * 100))% complete"
        progressBar.progress = Float(progress)
        
        coverImageView.setListenerCoverImage(
            fromCandidates: audiobook.coverImageCandidates,
            placeholder: nil
        )
    }
    
    @IBAction func playTapped() {
        guard let audiobook = audiobook else { return }
        delegate?.didTapPlay(for: audiobook)
    }
    
    @IBAction func moreTapped() {
        showOptionsMenu()
    }
    
    private func showOptionsMenu() {
        guard let audiobook = audiobook else { return }
        
        let alert = UIAlertController(title: nil, message: nil, preferredStyle: .actionSheet)
        alert.overrideUserInterfaceStyle = .dark
        
        // Delete option
        alert.addAction(UIAlertAction(title: "Remove from Continue Listening", style: .destructive) { [weak self] _ in
            self?.delegate?.didTapDelete(for: audiobook)
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        // Present from the view controller
        if let viewController = findViewController() {
            if let popoverController = alert.popoverPresentationController {
                popoverController.sourceView = moreButton
                popoverController.sourceRect = moreButton.bounds
            }
            viewController.present(alert, animated: true)
        }
    }
    
    private func findViewController() -> UIViewController? {
        var responder: UIResponder? = self
        while let nextResponder = responder?.next {
            if let viewController = nextResponder as? UIViewController {
                return viewController
            }
            responder = nextResponder
        }
        return nil
    }
    

}
