//
//  TabBarSwitcher.swift
//  Resonance
//
//  Created by Ramanjot Singh on 18/12/25.
//

import UIKit

enum AppLaunchPreferences {
    private static let preferredRoleKeyPrefix = "preferred_startup_role"
    private static let preferredTabIndexKeyPrefix = "preferred_startup_tab"

    private static func key(for userId: UUID) -> String {
        return "\(preferredRoleKeyPrefix)_\(userId.uuidString)"
    }

    private static func tabKey(for userId: UUID, role: UserRole) -> String {
        return "\(preferredTabIndexKeyPrefix)_\(role.rawValue)_\(userId.uuidString)"
    }

    private static func resolvedUserId(_ explicitUserId: UUID?) -> UUID? {
        if let explicitUserId { return explicitUserId }
        if let cachedSupabaseUserId = UserDataModelSupabase.shared.cachedCurrentUser?.id {
            return cachedSupabaseUserId
        }
        return UserDataModel.shared.getCurrentUser()?.id
    }

    static func savePreferredRole(_ role: UserRole, for userId: UUID? = nil) {
        guard role != .admin else { return }
        guard let userId = resolvedUserId(userId) else { return }
        UserDefaults.standard.set(role.rawValue, forKey: key(for: userId))
    }

    static func preferredRole(for userId: UUID? = nil, fallback role: UserRole) -> UserRole {
        guard role != .admin else {
            return role
        }

        guard let userId = resolvedUserId(userId) else { return role }
        let rawValue = UserDefaults.standard.string(forKey: key(for: userId))

        guard let rawValue,
              let savedRole = UserRole(rawValue: rawValue),
              savedRole != .admin else { return role }
        return savedRole
    }

    static func savePreferredTabIndex(_ index: Int, for role: UserRole, userId: UUID? = nil) {
        guard role != .admin else { return }
        guard let userId = resolvedUserId(userId) else { return }
        UserDefaults.standard.set(max(index, 0), forKey: tabKey(for: userId, role: role))
    }

    static func preferredTabIndex(for role: UserRole, userId: UUID? = nil, fallback: Int = 0) -> Int {
        guard role != .admin else { return fallback }
        guard let userId = resolvedUserId(userId) else { return fallback }
        let saved = UserDefaults.standard.object(forKey: tabKey(for: userId, role: role)) as? Int
        return saved ?? fallback
    }
}

class TabBarSwitcher {

    static func switchToTabBar(for role: UserRole, from currentViewController: UIViewController, profileTabIndex: Int = 3) {
        // Role switches should always start with a clean playback surface.
        AudioPlayerManager.shared.clearPlayback()
        AppLaunchPreferences.savePreferredRole(role)
        
        // Get the main storyboard explicitly
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        
        // Determine which tab bar controller to instantiate
        let tabBarIdentifier: String
        switch role {
        case .author:
            tabBarIdentifier = "AuthorTabBarController"
        case .listener:
            tabBarIdentifier = "ListenerTabBarController"
        case .admin:
            // Admin has its own flow (Admin.storyboard), so no tab bar switch here.
            return
        }
        
        // Instantiate the new tab bar controller
        guard let newTabBarController = storyboard.instantiateViewController(withIdentifier: tabBarIdentifier) as? UITabBarController else {
            return
        }
        
        // Select the profile tab
        newTabBarController.selectedIndex = profileTabIndex
        AppLaunchPreferences.savePreferredTabIndex(profileTabIndex, for: role)
        
        // Get the window and set the new root view controller
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = windowScene.windows.first {
            if #available(iOS 13.0, *) {
                window.overrideUserInterfaceStyle = .dark
                newTabBarController.overrideUserInterfaceStyle = .dark
                newTabBarController.tabBar.overrideUserInterfaceStyle = .dark
            }
            
            window.rootViewController = newTabBarController
            
            // Add a smooth transition animation
            UIView.transition(with: window, duration: 0.3, options: .transitionCrossDissolve, animations: nil) { _ in
            }
        } else {
        }
    }
}
