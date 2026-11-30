//import UIKit
//
//class BookDetailTableViewController: UITableViewController {
//    
//    // MARK: - Input
//    var book: Book!
//    
//    override func viewDidLoad() {
//        super.viewDidLoad()
//        title = book?.title ?? "Book Details"
//        tableView.separatorStyle = .none
//        
//        // Add edit button to navigation bar
//        navigationItem.rightBarButtonItem = UIBarButtonItem(
//            barButtonSystemItem: .edit,
//            target: self,
//            action: #selector(editButtonTapped)
//        )
//    }
//    
//    @objc private func editButtonTapped() {
//        // Get current user and author
//        guard let userId = UserDataModel.shared.getCurrentUser()?.id,
//              let author = AuthorDataModel.shared.getAuthor(for: userId) else {
//            showAlert(message: "Cannot edit: Author not found")
//            return
//        }
//        
//        // Try to load BookEditViewController
//        let storyboard = UIStoryboard(name: "Draft", bundle: nil)
//        if let editVC = storyboard.instantiateViewController(withIdentifier: "BookEditViewController") as? BookEditViewController {
//            editVC.book = book
//            editVC.author = author
//            editVC.onBookUpdated = { [weak self] updatedBook in
//                self?.book = updatedBook
//                self?.tableView.reloadData()
//            }
//            
//            editVC.modalPresentationStyle = .pageSheet
//            if let sheet = editVC.sheetPresentationController {
//                sheet.detents = [.large()]
//                sheet.prefersGrabberVisible = true
//            }
//            
//            present(editVC, animated: true)
//        } else {
//            // Fallback to simple edit
//            showSimpleEditAlert()
//        }
//    }
//    
//    private func showSimpleEditAlert() {
//        guard let userId = UserDataModel.shared.getCurrentUser()?.id,
//              let author = AuthorDataModel.shared.getAuthor(for: userId) else {
//            return
//        }
//        
//        let alert = UIAlertController(
//            title: "Edit Book",
//            message: "Quick edit for: \(book.title)",
//            preferredStyle: .alert
//        )
//        
//        alert.addTextField { textField in
//            textField.placeholder = "Title"
//            textField.text = self.book.title
//        }
//        
//        alert.addTextField { textField in
//            textField.placeholder = "Description"
//            textField.text = self.book.description
//        }
//        
//        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
//        alert.addAction(UIAlertAction(title: "Save", style: .default) { [weak self] _ in
//            guard let self = self,
//                  let newTitle = alert.textFields?[0].text, !newTitle.isEmpty,
//                  let newDescription = alert.textFields?[1].text else {
//                return
//            }
//            
//            var updatedBook = self.book!
//            updatedBook.title = newTitle
//            updatedBook.description = newDescription
//            updatedBook.updatedAt = Date()
//            
//            let success = AuthorDataModel.shared.updateBook(updatedBook, for: author.id)
//            if success {
//                self.book = updatedBook
//                self.title = updatedBook.title
//                self.tableView.reloadData()
//            }
//        })
//        
//        present(alert, animated: true)
//    }
//    
//    private func showAlert(message: String) {
//        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
//        alert.addAction(UIAlertAction(title: "OK", style: .default))
//        present(alert, animated: true)
//    }
//    
//    override func numberOfSections(in tableView: UITableView) -> Int {
//        return 1  // Just header for now
//    }
//    
//    override func tableView(
//        _ tableView: UITableView,
//        numberOfRowsInSection section: Int
//    ) -> Int {
//        return 1
//    }
//    
//    override func tableView(
//        _ tableView: UITableView,
//        cellForRowAt indexPath: IndexPath
//    ) -> UITableViewCell {
//        
//        let cell = tableView.dequeueReusableCell(
//            withIdentifier: "BookDetailHeaderCell",
//            for: indexPath
//        ) as! BookDetailHeaderCell
//        
//        cell.configure(with: book)
//        return cell
//    }
//    
//    override func tableView(
//        _ tableView: UITableView,
//        heightForRowAt indexPath: IndexPath
//    ) -> CGFloat {
//        return 240
//    }
//}
//
