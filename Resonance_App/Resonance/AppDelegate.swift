//
//  AppDelegate.swift
//  Resonance
//
//  Created by srishti  on 18/11/25.
//

import UIKit

@main
class AppDelegate: UIResponder, UIApplicationDelegate {



    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        // Override point for customization after application launch.
        configureURLCache()

        // Clean up stale guest sessions (30+ days old)
        cleanupStaleGuestSessions()
        
        // Resume any in-flight audiobook generations
        GenerationStatusTracker.shared.bootstrapPendingJobs()
        
        return true
    }

    private func configureURLCache() {
        // Keep a shared HTTP cache so images/JSON fetched across tabs can be reused instantly.
        let cache = URLCache(
            memoryCapacity: 64 * 1024 * 1024,
            diskCapacity: 512 * 1024 * 1024,
            diskPath: "resonance-url-cache"
        )
        URLCache.shared = cache
    }
    
    private func cleanupStaleGuestSessions() {
        if UserDataModelSupabase.shared.isCurrentUserGuest() {
            if UserDataModelSupabase.shared.isGuestSessionStale() {
                // Guest session is stale (30+ days old) - clear it
                UserDataModelSupabase.shared.clearGuestSession()
                GuestAccessManager.shared.clearGuestAccess()
            }
        }
    }
    
    private func clearAllSampleData() {
        let fileManager = FileManager.default
        let documentsDirectory = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        
        // Delete authorsData.json (contains Sarah Johnson + sample books)
        let authorsFile = documentsDirectory.appendingPathComponent("authorsData").appendingPathExtension("json")
        try? fileManager.removeItem(at: authorsFile)
        
        // Delete users.json (local user cache)
        let usersFile = documentsDirectory.appendingPathComponent("users").appendingPathExtension("json")
        try? fileManager.removeItem(at: usersFile)

        // Delete legacy locally saved credentials if present
        let credentialsFile = documentsDirectory.appendingPathComponent("UserCredentials").appendingPathExtension("json")
        try? fileManager.removeItem(at: credentialsFile)

        UserDefaults.standard.removeObject(forKey: "currentUserEmail")
        
    }
    
    // MARK: UISceneSession Lifecycle

    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        // Called when a new scene session is being created.
        // Use this method to select a configuration to create the new scene with.
        return UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
    }

    func application(_ application: UIApplication, didDiscardSceneSessions sceneSessions: Set<UISceneSession>) {
        // Called when the user discards a scene session.
        // If any sessions were discarded while the application was not running, this will be called shortly after application:didFinishLaunchingWithOptions.
        // Use this method to release any resources that were specific to the discarded scenes, as they will not return.
    }


}
