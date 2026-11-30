//
//  AdminSessionManager.swift
//  Resonance
//
//  Created on 20/02/26.
//

import Foundation

// MARK: - Admin Session Manager

class AdminSessionManager {
    
    static let shared = AdminSessionManager()
    
    private let currentAdminIdKey = "currentAdminId"
    private let lastLoginDateKey = "adminLastLoginDate"
    
    private init() {}
    
    // MARK: - Session Management
    
    func login(admin: Admin) {
        // Store admin ID in UserDefaults
        UserDefaults.standard.set(admin.id.uuidString, forKey: currentAdminIdKey)
        UserDefaults.standard.set(Date(), forKey: lastLoginDateKey)
        
        // Update last login date in admin model
        var updatedAdmin = admin
        updatedAdmin.lastLoginDate = Date()
        AdminDataModel.shared.updateAdmin(updatedAdmin)
        
    }
    
    func logout() {
        UserDefaults.standard.removeObject(forKey: currentAdminIdKey)
        UserDefaults.standard.removeObject(forKey: lastLoginDateKey)
    }
    
    func currentAdmin() -> Admin? {
        guard let adminIdString = UserDefaults.standard.string(forKey: currentAdminIdKey),
              let adminId = UUID(uuidString: adminIdString) else {
            return nil
        }
        
        return AdminDataModel.shared.getAdmin(by: adminId)
    }
    
    func isAdminLoggedIn() -> Bool {
        return currentAdmin() != nil
    }
    
    func lastLoginDate() -> Date? {
        return UserDefaults.standard.object(forKey: lastLoginDateKey) as? Date
    }
    
    // MARK: - Session Validation
    
    func validateSession() -> Bool {
        guard let admin = currentAdmin() else {
            return false
        }
        
        // Check if admin account is still active
        if admin.role != .admin {
            logout()
            return false
        }
        
        return true
    }
}
