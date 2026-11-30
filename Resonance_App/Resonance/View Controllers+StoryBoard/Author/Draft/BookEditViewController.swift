//
//  BookEditViewController.swift
//  Resonance
//
//  Created by Ramanjot Singh on 10/12/25.
//

import UIKit
import PhotosUI
import UniformTypeIdentifiers

class BookEditViewController: UITableViewController, UITextFieldDelegate, UITextViewDelegate {
    
    // MARK: - Outlets
    @IBOutlet weak var coverImageView: UIImageView!
    @IBOutlet weak var titleTextField: UITextField!
    @IBOutlet weak var descriptionTextView: UITextView!
    @IBOutlet weak var saveButton: UIButton!
    @IBOutlet weak var closeButton: UIButton!
    
    // MARK: - Properties
    var book: Book?
    var author: Author?
    var onBookUpdated: ((Book) -> Void)?
    
    private var selectedCoverImage: UIImage?
    private var hasUnsavedChanges = false
    
    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        loadBookData()
    }
    
    // MARK: - Setup
    private func setupUI() {
        // Cover image tap gesture - replaced with transparent button overlay in storyboard
        coverImageView.isUserInteractionEnabled = true
        
        // Text field delegate
        titleTextField.delegate = self
        titleTextField.addTarget(self, action: #selector(textFieldDidChange), for: .editingChanged)
        
        // Text view delegate
        descriptionTextView.delegate = self
        
        // Button targets
        closeButton.addTarget(self, action: #selector(closeButtonTapped), for: .touchUpInside)
        saveButton.addTarget(self, action: #selector(saveButtonTapped), for: .touchUpInside)
        
        // Table view
        tableView.keyboardDismissMode = .interactive
    }
    
    private func loadBookData() {
        guard let book = book else { return }
        
        titleTextField.text = book.title
        descriptionTextView.text = book.description

        let remoteURL = book.coverImageURL?.trimmingCharacters(in: .whitespacesAndNewlines)
        let localPath = book.coverImagePath?.trimmingCharacters(in: .whitespacesAndNewlines)
        let coverCandidates: [String?] = [
            remoteURL,
            localPath,
            "covers/\(book.id.uuidString).jpg",
            "\(book.id.uuidString).jpg"
        ]

        if coverCandidates.contains(where: { ($0?.isEmpty == false) }) {
            let placeholderConfig = UIImage.SymbolConfiguration(pointSize: 28, weight: .regular)
            let placeholder = UIImage(systemName: "book.closed.fill", withConfiguration: placeholderConfig)
            coverImageView.setListenerCoverImage(
                fromCandidates: coverCandidates,
                placeholder: placeholder,
                contentMode: .scaleAspectFill
            )
            return
        }

        setPlaceholderCover()
    }
    
    // MARK: - Actions
    @objc private func closeButtonTapped() {
        if hasUnsavedChanges {
            let alert = UIAlertController(
                title: "Unsaved Changes",
                message: "You have unsaved changes. Do you want to discard them?",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
            alert.addAction(UIAlertAction(title: "Discard", style: .destructive) { [weak self] _ in
                self?.dismiss(animated: true)
            })
            present(alert, animated: true)
        } else {
            dismiss(animated: true)
        }
    }
    
    @objc private func saveButtonTapped() {
        view.endEditing(true)
        
        // Validate
        guard let title = titleTextField.text, !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            showAlert(title: "Error", message: "Please enter a book title.")
            return
        }
        
        guard let description = descriptionTextView.text, !description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            showAlert(title: "Error", message: "Please enter a book description.")
            return
        }
        
        // Update book
        guard var updatedBook = book else { return }
        updatedBook.title = title
        updatedBook.description = description
        // Save cover image if changed - local AND Supabase
        if let newImage = selectedCoverImage {
            let filename = "cover_\(updatedBook.id.uuidString)"
            
            // Save locally
            if let savedPath = FileStorageManager.shared.saveImage(newImage, withName: filename) {
                updatedBook.coverImagePath = savedPath
            }
            
            // Upload to Supabase immediately
            Task { [bookId = updatedBook.id, authorId = author?.id] in
                guard let authorId = authorId else { return }
                do {
                    let supabaseURL = try await AuthorDataModelSupabase.shared.uploadCoverImage(newImage, for: bookId)
                    
                    // Update book with Supabase URL
                    if var bookToUpdate = AuthorDataModel.shared.getBookById(bookId, authorId: authorId) {
                        bookToUpdate.coverImageURL = supabaseURL
                        _ = AuthorDataModel.shared.updateBook(bookToUpdate, for: authorId)
                        
                        // Sync to Supabase
                        try? await AuthorDataModelSupabase.shared.updateBook(bookToUpdate)
                    }
                } catch {
                }
            }
        }

        // Save to AuthorDataModel
        if let author = author {
            _ = AuthorDataModel.shared.updateBook(updatedBook, for: author.id)
            
            // If book is published, also update SharedBookModel for listeners
            if updatedBook.status == .published {
                syncToListenerSide(book: updatedBook, author: author)
            }
        }
        
        // Notify parent
        onBookUpdated?(updatedBook)
        
        // Post notification to refresh list
        NotificationCenter.default.post(
            name: NSNotification.Name("BookStatusChanged"),
            object: nil,
            userInfo: ["bookId": updatedBook.id.uuidString]
        )
        
        hasUnsavedChanges = false
        
        showAlert(title: "Saved", message: "Your changes have been saved successfully.") { [weak self] in
            self?.dismiss(animated: true)
        }
    }
    
    @objc private func coverImageTapped() {
        var configuration = PHPickerConfiguration()
        configuration.filter = .images
        configuration.selectionLimit = 1
        
        let picker = PHPickerViewController(configuration: configuration)
        picker.delegate = self
        present(picker, animated: true)
    }
    
    @objc private func textFieldDidChange() {
        hasUnsavedChanges = true
    }
    
    // MARK: - UITextFieldDelegate
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }
    
    // MARK: - UITextViewDelegate
    func textViewDidChange(_ textView: UITextView) {
        hasUnsavedChanges = true
    }
    
    // MARK: - Helpers
    private func showAlert(title: String, message: String, completion: (() -> Void)? = nil) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in
            completion?()
        })
        present(alert, animated: true)
    }

    private func setPlaceholderCover() {
        let config = UIImage.SymbolConfiguration(pointSize: 40, weight: .regular)
        coverImageView.image = UIImage(systemName: "photo.badge.plus", withConfiguration: config)
        coverImageView.tintColor = UIColor(white: 0.5, alpha: 1)
        coverImageView.contentMode = .center
    }
    
    // MARK: - Table View Delegate
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        
        if indexPath.section == 1 && indexPath.row == 0 {
            uploadManuscriptTapped()
        }
    }

    override func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        if indexPath.section == 2 {
            return .leastNonzeroMagnitude
        }
        return super.tableView(tableView, heightForRowAt: indexPath)
    }

    override func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        if section == 2 {
            return .leastNonzeroMagnitude
        }
        return super.tableView(tableView, heightForHeaderInSection: section)
    }

    override func tableView(_ tableView: UITableView, heightForFooterInSection section: Int) -> CGFloat {
        if section == 2 {
            return .leastNonzeroMagnitude
        }
        return super.tableView(tableView, heightForFooterInSection: section)
    }
    
    @objc private func uploadManuscriptTapped() {
        let documentPicker = UIDocumentPickerViewController(forOpeningContentTypes: [UTType.pdf])
        documentPicker.delegate = self
        documentPicker.allowsMultipleSelection = false
        present(documentPicker, animated: true)
    }
}

// MARK: - PHPickerViewControllerDelegate
extension BookEditViewController: PHPickerViewControllerDelegate {
    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        
        guard let result = results.first else { return }
        
        result.itemProvider.loadObject(ofClass: UIImage.self) { [weak self] (object, error) in
            if let image = object as? UIImage {
                DispatchQueue.main.async {
                    self?.selectedCoverImage = image
                    self?.coverImageView.image = image
                    self?.coverImageView.contentMode = .scaleAspectFill
                    self?.hasUnsavedChanges = true
                }
            }
        }
    }
}

// MARK: - UIDocumentPickerDelegate
extension BookEditViewController: UIDocumentPickerDelegate {
    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard let url = urls.first, var book = book else { return }
        let fileName = "manuscript_\(book.id).pdf"
        
        do {
            guard let manuscriptPath = FileStorageManager.shared.saveDocument(from: url, withName: fileName),
                  let destinationURL = FileStorageManager.shared.getDocumentFileURL(fromPath: manuscriptPath) else {
                throw NSError(
                    domain: "FileStorage",
                    code: 500,
                    userInfo: [NSLocalizedDescriptionKey: "Could not save manuscript to local storage"]
                )
            }

            // Update book's manuscript path in the local copy
            book.manuscriptPath = manuscriptPath
            self.book = book
            hasUnsavedChanges = true
            if let authorId = author?.id {
                _ = AuthorDataModel.shared.updateBook(book, for: authorId)
            }
            
            // Upload to Supabase
            Task { [bookId = book.id, authorId = author?.id] in
                guard let authorId = authorId else { return }
                do {
                    let supabaseURL = try await AuthorDataModelSupabase.shared.uploadManuscript(destinationURL, for: bookId)
                    
                    // Persist cloud URL so other devices can use the same draft state.
                    if var bookToUpdate = AuthorDataModel.shared.getBookById(bookId, authorId: authorId) {
                        bookToUpdate.manuscriptPath = supabaseURL
                        _ = AuthorDataModel.shared.updateBook(bookToUpdate, for: authorId)
                        await MainActor.run {
                            self.book = bookToUpdate
                        }
                    }
                } catch {
                }
            }
            
            // Show success message
            let alert = UIAlertController(
                title: "Success",
                message: "Manuscript uploaded successfully!",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            present(alert, animated: true)
            
        } catch {
            let alert = UIAlertController(
                title: "Error",
                message: "Failed to upload manuscript. Please try again.",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            present(alert, animated: true)
        }
    }
    
    // MARK: - Sync to Listener Side
    
    private func syncToListenerSide(book: Book, author: Author) {
        guard let audiobookPath = book.audiobookPath else {
            return
        }
        
        // Calculate duration
        let duration = book.audiobook?.totalDuration ?? book.chapters.reduce(0) { $0 + $1.duration }
        
        // Convert chapters
        let listenerChapters = book.chapters.enumerated().map { index, chapter -> ListenerChapter in
            return ListenerChapter(
                title: chapter.title,
                duration: chapter.duration > 0 ? chapter.duration : 600,
                order: chapter.order
            )
        }
        
        // Convert genre
        let listenerGenre = convertGenre(book.genre)
        
        // Create ListenerAudiobook
        var listenerAudiobook = ListenerAudiobook(
            bookId: book.id,
            title: book.title,
            authorName: author.listenerDisplayName,
            authorId: author.id,
            genre: listenerGenre,
            duration: duration,
            description: book.description
        )
        
        listenerAudiobook.chapters = listenerChapters
        if let coverURL = book.coverImageURL, !coverURL.isEmpty {
            listenerAudiobook.coverImageURL = coverURL
        } else if let coverPath = book.coverImagePath, !coverPath.isEmpty {
            listenerAudiobook.coverImageURL = coverPath
        }
        
        // Preserve existing listener audio path if available; otherwise use the author's audiobook file
        let existingAudioPath = SharedBookModel.shared.getAudiobook(by: book.id)?.audioFileURL
        listenerAudiobook.audioFileURL = existingAudioPath ?? audiobookPath
        
        // Update in SharedBookModel
        SharedBookModel.shared.updateAudiobook(listenerAudiobook)
    }
    
    private func convertGenre(_ authorGenre: AuthorGenre) -> ListenerGenre {
        switch authorGenre {
        case .fiction: return .fiction
        case .nonFiction: return .nonFiction
        case .mystery: return .mystery
        case .romance: return .romance
        case .sciFi: return .sciFi
        case .fantasy: return .fantasy
        case .thriller: return .thriller
        case .biography: return .biography
        case .selfHelp: return .selfHelp
        case .philosophy: return .philosophy
        case .crime: return .crime
        case .memoir: return .memoir
        case .adventure: return .adventure
        }
    }
}
