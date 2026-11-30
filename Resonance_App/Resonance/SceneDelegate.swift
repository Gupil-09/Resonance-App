//
//  SceneDelegate.swift
//  Resonance
//
//  Created by srishti  on 18/11/25.
//

import UIKit
import Supabase

class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = (scene as? UIWindowScene) else { return }
        
        // Prefer the scene's currently presented window so root swaps target the
        // visible surface even when iOS restores a prior scene state.
        if let existingWindow = windowScene.windows.first(where: { $0.isKeyWindow }) ?? windowScene.windows.first {
            window = existingWindow
        } else {
            window = window ?? UIWindow(windowScene: windowScene)
        }

        // Handle password-reset / magic-link URLs that cold-launch the app.
        // iOS may deliver the URL via urlContexts (custom scheme) or userActivities (universal link).
        let coldLaunchURL = connectionOptions.urlContexts.first?.url
            ?? connectionOptions.userActivities.compactMap { $0.webpageURL }.first

        if let url = coldLaunchURL, isRecoveryLike(url) {
            showStartupLoadingScreen()
            handleDeepLink(url: url)
            return
        }

        // Never show the login UI during startup auth restoration.
        showStartupLoadingScreen()
        
        Task { [weak self] in
            guard let self else { return }

            if let user = await UserDataModelSupabase.shared.restoreSession() {
                let startupRole = await resolvedStartupRole(for: user)
                await MainActor.run {
                    self.navigateToTabBar(for: startupRole)
                }
            } else if self.restoreGuestSessionIfAvailable() != nil {
                await MainActor.run {
                    self.navigateToTabBar(for: .listener)
                }
            } else {
                await MainActor.run {
                    self.navigateToLoggedOutEntry()
                }
            }
        }
    }

    // MARK: - Navigation Helper
    
    private func navigateToTabBar(for role: UserRole) {
        guard let window = self.window else { return }
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        
        let viewController: UIViewController
        switch role {
        case .author:
            viewController = storyboard.instantiateViewController(withIdentifier: "AuthorTabBarController")
        case .listener:
            let tabBar = storyboard.instantiateViewController(withIdentifier: "ListenerTabBarController") as! ListenerTabBarController
            viewController = tabBar
        case .admin:
            let adminStoryboard = UIStoryboard(name: "admin", bundle: nil)
            viewController = adminStoryboard.instantiateViewController(withIdentifier: "AdminTabBarController")
        }

        if let tabBarController = viewController as? UITabBarController {
            let preferredIndex = AppLaunchPreferences.preferredTabIndex(for: role, fallback: tabBarController.selectedIndex)
            let maxIndex = (tabBarController.viewControllers?.count ?? 1) - 1
            tabBarController.selectedIndex = min(max(preferredIndex, 0), max(maxIndex, 0))
        }
        
        if #available(iOS 13.0, *) {
            switch role {
            case .author, .listener:
                window.overrideUserInterfaceStyle = .dark
                viewController.overrideUserInterfaceStyle = .dark
                if let tabBarController = viewController as? UITabBarController {
                    tabBarController.tabBar.overrideUserInterfaceStyle = .dark
                }
            case .admin:
                window.overrideUserInterfaceStyle = .dark
                viewController.overrideUserInterfaceStyle = .dark
            }
        }
        
        window.rootViewController = viewController
        window.makeKeyAndVisible()
    }

    private func navigateToLoggedOutEntry() {
        guard let window else { return }
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        guard let entryVC = storyboard.instantiateInitialViewController() else { return }

        if #available(iOS 13.0, *) {
            window.overrideUserInterfaceStyle = .unspecified
            entryVC.overrideUserInterfaceStyle = .unspecified
        }

        window.rootViewController = entryVC
        window.makeKeyAndVisible()
    }

    private func showStartupLoadingScreen() {
        guard let window else { return }
        let loadingVC = StartupLoadingViewController()

        if #available(iOS 13.0, *) {
            window.overrideUserInterfaceStyle = .dark
            loadingVC.overrideUserInterfaceStyle = .dark
        }

        window.rootViewController = loadingVC
        window.makeKeyAndVisible()
    }

    /// Restores a persisted guest user when no Supabase auth session exists.
    /// Returns nil when there is no valid guest session to resume.
    private func restoreGuestSessionIfAvailable() -> User? {
        guard UserDataModelSupabase.shared.isCurrentUserGuest() else { return nil }

        if UserDataModelSupabase.shared.isGuestSessionStale() {
            UserDataModelSupabase.shared.clearGuestSession()
            GuestAccessManager.shared.clearGuestAccess()
            UserDataModel.shared.clearCurrentUser()
            return nil
        }

        guard let localUser = UserDataModel.shared.getCurrentUser(), localUser.isGuest else {
            UserDataModelSupabase.shared.clearGuestSession()
            GuestAccessManager.shared.clearGuestAccess()
            return nil
        }

        UserDataModelSupabase.shared.setGuestUser(localUser)
        return localUser
    }
    
    func sceneDidDisconnect(_ scene: UIScene) {
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
    }

    func sceneWillResignActive(_ scene: UIScene) {
    }

    func sceneWillEnterForeground(_ scene: UIScene) {
    }

    func sceneDidEnterBackground(_ scene: UIScene) {
    }

    // MARK: - Deep Link Handling (password reset, email confirm, etc.)

    func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        guard let url = URLContexts.first?.url else { return }
        handleDeepLink(url: url)
    }

    /// Also called when the app is launched from a killed state with a URL.
    func scene(_ scene: UIScene, continue userActivity: NSUserActivity) {
        guard let url = userActivity.webpageURL else { return }
        handleDeepLink(url: url)
    }

    private func handleDeepLink(url: URL) {
        let raw = url.absoluteString.lowercased()
        // Some providers omit type=recovery on custom schemes; fall back to host/scheme and token presence.
        let isRecovery = raw.contains("type=recovery")
            || (url.scheme == "resonance" && url.host == "auth-callback")
            || (raw.contains("access_token=") && raw.contains("refresh_token="))

        Task {
            do {
                try await SupabaseManager.shared.client.auth.session(from: url)
            } catch {
                let restored = await self.tryManualSessionRestore(from: url)
                if !restored {
                    await MainActor.run { self.showDeepLinkError(error, isRecovery: isRecovery) }
                    return
                }
            }

            await MainActor.run {
                if isRecovery {
                    self.presentResetPasswordScreen()
                } else {
                    Task {
                        if let user = await UserDataModelSupabase.shared.restoreSession() {
                            let startupRole = await self.resolvedStartupRole(for: user)
                            await MainActor.run {
                                self.navigateToTabBar(for: startupRole)
                            }
                        }
                    }
                }
            }
        }
    }

    /// Attempt to restore session by parsing the URL fragment tokens directly.
    private func tryManualSessionRestore(from url: URL) async -> Bool {
        // The recovery URL may deliver tokens either in the fragment (#) or the query (?access_token=...).
        let params = authParams(from: url)
        guard let accessToken = params["access_token"],
              let refreshToken = params["refresh_token"] else { return false }
        do {
            try await SupabaseManager.shared.client.auth.setSession(accessToken: accessToken, refreshToken: refreshToken)
            return true
        } catch {
            return false
        }
    }

    /// Extract auth parameters from both fragment (#) and query (?foo=bar) styles.
    private func authParams(from url: URL) -> [String: String] {
        var params: [String: String] = [:]

        if let fragment = url.fragment {
            fragment.split(separator: "&").forEach { pair in
                let parts = pair.split(separator: "=", maxSplits: 1).map(String.init)
                if parts.count == 2 { params[parts[0]] = parts[1] }
            }
        }

        if let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems {
            for item in items {
                if let value = item.value { params[item.name] = value }
            }
        }

        return params
    }

    private func showDeepLinkError(_ error: Error, isRecovery: Bool) {
        guard let window = window, let rootVC = window.rootViewController else { return }
        let alert = UIAlertController(
            title: isRecovery ? "Session Expired" : "Link Invalid",
            message: isRecovery
                ? "The password reset link has expired or is invalid. Please request a new one from the login screen."
                : "This sign-in link is invalid or expired. Please try again.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        rootVC.present(alert, animated: true)
    }

    /// Broad match for password-recovery links only.
    private func isRecoveryLike(_ url: URL) -> Bool {
        let raw = url.absoluteString.lowercased()
        if raw.contains("type=recovery") { return true }
        // Custom scheme redirect target
        if url.scheme == "resonance", url.host == "auth-callback" { return true }
        return false
    }

    private func presentResetPasswordScreen() {
        guard let window = window else { return }

        // Dismiss any presented alert / sheet on the current root first, then
        // swap the root VC to the reset screen. Replacing the root is more
        // reliable than modal presentation and works for both cold and warm launches.
        let showReset = {
            let resetVC: UIViewController

            // Only attempt storyboard load if it is actually bundled; otherwise fall back to code to avoid crashes.
            if Bundle.main.path(forResource: "ResetPassword", ofType: "storyboardc") != nil {
                let storyboard = UIStoryboard(name: "ResetPassword", bundle: nil)
                if let initial = storyboard.instantiateInitialViewController() as? ResetPasswordViewController {
                    resetVC = initial
                } else if let vc = storyboard.instantiateViewController(withIdentifier: "ResetPasswordViewController") as? ResetPasswordViewController {
                    resetVC = vc
                } else {
                    resetVC = ResetPasswordViewController()
                }
            } else {
                resetVC = ResetPasswordViewController()
            }

            UIView.transition(with: window,
                              duration: 0.35,
                              options: .transitionCrossDissolve,
                              animations: {
                                  window.rootViewController = resetVC
                                  window.makeKeyAndVisible()
                              })
        }

        if let presented = window.rootViewController?.presentedViewController {
            presented.dismiss(animated: false, completion: showReset)
        } else {
            showReset()
        }
    }

    private func resolvedStartupRole(for user: User) async -> UserRole {
        if user.email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "iamramanjot444@gmail.com" {
            _ = await AdminDataModel.shared.ensureAdminRecordExists(for: user)
            return .admin
        }
        guard user.role != .admin else {
            _ = await AdminDataModel.shared.ensureAdminRecordExists(for: user)
            return .admin
        }

        let canAccessAuthorUI = await hasAuthorAccess(for: user)
        if user.role == .author, !user.hasCompletedAuthorVerification {
            return .author
        }
        return effectiveStartupRole(for: user, canAccessAuthorUI: canAccessAuthorUI)
    }

    private func hasAuthorAccess(for user: User) async -> Bool {
        if user.role == .author || user.hasCompletedAuthorVerification {
            return true
        }

        if let localAuthor = AuthorDataModel.shared.getAuthor(for: user.id),
           localAuthor.userId == user.id {
            // Offline-safe fallback: preserve author mode if ownership is already
            // established in local cache.
            return true
        }

        if let author = try? await AuthorDataModelSupabase.shared.getAuthor(for: user.id),
           author.userId == user.id {
            return true
        }

        return false
    }

    private func effectiveStartupRole(for user: User, canAccessAuthorUI: Bool) -> UserRole {
        let preferredFallback: UserRole = canAccessAuthorUI ? .author : .listener
        let preferred = AppLaunchPreferences.preferredRole(for: user.id, fallback: preferredFallback)

        switch user.role {
        case .listener:
            guard canAccessAuthorUI else { return .listener }
            return preferred == .listener ? .listener : .author
        case .author:
            // Authors can switch between Author and Listener views.
            return preferred == .listener ? .listener : .author
        case .admin:
            return .admin
        }
    }
}

private final class StartupLoadingViewController: UIViewController {
    private let accentColor = UIColor(red: 64/255, green: 224/255, blue: 208/255, alpha: 1.0)

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = UIColor(red: 18/255, green: 28/255, blue: 42/255, alpha: 1.0)

        let logoView = UIImageView(image: UIImage(systemName: "headphones.circle.fill"))
        logoView.translatesAutoresizingMaskIntoConstraints = false
        logoView.tintColor = accentColor
        logoView.contentMode = .scaleAspectFit
        view.addSubview(logoView)

        let spinner = UIActivityIndicatorView(style: .large)
        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.color = accentColor
        spinner.startAnimating()
        view.addSubview(spinner)

        NSLayoutConstraint.activate([
            logoView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            logoView.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -36),
            logoView.widthAnchor.constraint(equalToConstant: 72),
            logoView.heightAnchor.constraint(equalToConstant: 72),

            spinner.topAnchor.constraint(equalTo: logoView.bottomAnchor, constant: 24),
            spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor)
        ])
    }
}
