//
//  GuestAccessManager.swift
//  Resonance
//
//  Created on 3/12/26.
//  Manages guest user access to audiobooks with a 6-book limit.
//

import Foundation

final class GuestAccessManager {
    
    static let shared = GuestAccessManager()
    
    private let maxBooksAllowed = 6
    private let userDefaultsKey = "guestAccessedBooks"
    
    private init() {}
    
    // MARK: - Public Methods
    
    /// Returns the list of book IDs the guest has accessed.
    func getAccessedBookIds() -> [UUID] {
        guard let data = UserDefaults.standard.data(forKey: userDefaultsKey),
              let ids = try? JSONDecoder().decode([UUID].self, from: data) else {
            return []
        }
        return ids
    }
    
    /// Records that the guest has accessed a specific book.
    /// Only adds to list if not already present and under the limit.
    func recordBookAccess(bookId: UUID) {
        var accessedBooks = getAccessedBookIds()
        
        // If book already accessed, no need to add again
        guard !accessedBooks.contains(bookId) else {
            return
        }
        
        // Add new book if under limit
        guard accessedBooks.count < maxBooksAllowed else {
            return
        }
        
        accessedBooks.append(bookId)
        saveAccessedBooks(accessedBooks)
    }
    
    /// Checks if the guest can access a new book (under the 6-book limit).
    /// Returns true if the book was already accessed OR if under the limit.
    func canAccessBook(bookId: UUID) -> Bool {
        let accessedBooks = getAccessedBookIds()
        
        // Already accessed this book? Allow
        if accessedBooks.contains(bookId) {
            return true
        }
        
        // Under limit? Allow
        return accessedBooks.count < maxBooksAllowed
    }
    
    /// Returns the number of unique books the guest has accessed.
    func getAccessedBookCount() -> Int {
        return getAccessedBookIds().count
    }
    
    /// Returns the number of remaining books the guest can access.
    func getRemainingBookCount() -> Int {
        return max(0, maxBooksAllowed - getAccessedBookCount())
    }
    
    /// Checks if the guest has reached the maximum book limit.
    func hasReachedLimit() -> Bool {
        return getAccessedBookCount() >= maxBooksAllowed
    }
    
    /// Clears all guest access data (called on sign out or sign up).
    func clearGuestAccess() {
        UserDefaults.standard.removeObject(forKey: userDefaultsKey)
    }
    
    // MARK: - Private Methods
    
    private func saveAccessedBooks(_ bookIds: [UUID]) {
        if let encoded = try? JSONEncoder().encode(bookIds) {
            UserDefaults.standard.set(encoded, forKey: userDefaultsKey)
        }
    }
}
