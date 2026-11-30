//
//  AdminLoginViewController.swift
//  Resonance
//
//  Created on 20/02/26.
//

import UIKit

class AdminLoginViewController: UIViewController {
    
    // MARK: - Outlets
    @IBOutlet private weak var emailTextField: UITextField?
    @IBOutlet private weak var passwordTextField: UITextField?
    @IBOutlet private weak var loginButton: UIButton?
    @IBOutlet private weak var errorLabel: UILabel?
    
    // MARK: - Lifecycle
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        
        // Check if admin is already logged in
        if AdminSessionManager.shared.isAdminLoggedIn() {
            navigateToDashboard()
        }
    }
    
    // MARK: - UI Setup
    
    private func setupUI() {
        errorLabel?.isHidden = true
        errorLabel?.textColor = .systemRed
        
        // Configure text fields
        emailTextField?.keyboardType = .emailAddress
        emailTextField?.autocapitalizationType = .none
        passwordTextField?.isSecureTextEntry = true
    }
    
    // MARK: - Actions
    
    @IBAction func loginButtonTapped(_ sender: UIButton) {
        performLogin()
    }
    
    // MARK: - Login Logic
    
    private func performLogin() {
        guard let email = emailTextField?.text?.trimmingCharacters(in: .whitespacesAndNewlines),
              !email.isEmpty else {
            showError("Please enter your email")
            return
        }
        
        guard let password = passwordTextField?.text,
              !password.isEmpty else {
            showError("Please enter your password")
            return
        }
        
        // Disable button during login
        loginButton?.isEnabled = false
        errorLabel?.isHidden = true
        
        // Try Supabase admin auth first, fall back to local
        Task { @MainActor in
            do {
                let admin = try await AdminDataModel.shared.validateAdminAsync(email: email, password: password)
                if let admin = admin {
                    AdminSessionManager.shared.login(admin: admin)
                    navigateToDashboard()
                } else {
                    showError("Invalid email or password")
                }
            } catch {
                // Fallback to local validation
                if let admin = AdminDataModel.shared.validateAdmin(email: email, password: password) {
                    AdminSessionManager.shared.login(admin: admin)
                    navigateToDashboard()
                } else {
                    showError("Invalid email or password")
                }
            }
            loginButton?.isEnabled = true
        }
    }
    
    // MARK: - Navigation
    
    private func navigateToDashboard() {
        let adminStoryboard = UIStoryboard(name: "admin", bundle: nil)
        guard let adminRoot = adminStoryboard.instantiateInitialViewController() else {
            showError("Unable to open admin dashboard")
            return
        }

        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = windowScene.windows.first {
            window.rootViewController = adminRoot
            UIView.transition(
                with: window,
                duration: 0.25,
                options: .transitionCrossDissolve,
                animations: nil
            )
            return
        }

        adminRoot.modalPresentationStyle = .fullScreen
        present(adminRoot, animated: true)
    }
    
    // MARK: - Error Handling
    
    private func showError(_ message: String) {
        if let errorLabel {
            errorLabel.text = message
            errorLabel.isHidden = false
        } else {
            let alert = UIAlertController(title: "Login Error", message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            present(alert, animated: true)
        }
        
        // Shake animation for feedback
        let animation = CAKeyframeAnimation(keyPath: "transform.translation.x")
        animation.timingFunction = CAMediaTimingFunction(name: .linear)
        animation.duration = 0.6
        animation.values = [-10.0, 10.0, -10.0, 10.0, -5.0, 5.0, -2.5, 2.5, 0.0]
        view.layer.add(animation, forKey: "shake")
    }
}
