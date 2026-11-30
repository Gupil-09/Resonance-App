import UIKit

enum OnboardingChoice {
    case none
    case author
    case listener
}

class OnboardingViewController: UIViewController {
    
    // MARK: - IBOutlets
    @IBOutlet weak var titleLabel: UILabel!
    @IBOutlet weak var subtitleLabel: UILabel!
    @IBOutlet weak var cardView: UIView!
    @IBOutlet weak var mainStackView: UIStackView!
    @IBOutlet weak var firstOptionStack: UIStackView!
    @IBOutlet weak var secondOptionStack: UIStackView!
    @IBOutlet weak var firstIconContainer: UIView!
    @IBOutlet weak var secondIconContainer: UIView!
    @IBOutlet weak var firstLabel: UILabel!
    @IBOutlet weak var secondLabel: UILabel!
    @IBOutlet weak var continueButton: UIButton!
    
    private var selectedChoice: OnboardingChoice = .none {
        didSet { updateUIForChoice() }
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        addTapGestures()
        updateUIForChoice()
    }
    
    private func setupUI() {
        // Runtime attributes
        cardView.layer.cornerRadius = 16
        cardView.layer.shadowColor = UIColor.black.cgColor
        cardView.layer.shadowOpacity = 0.2
        cardView.layer.shadowOffset = CGSize(width: 0, height: 4)
        cardView.layer.shadowRadius = 8
        
        [firstOptionStack, secondOptionStack].forEach { stack in
            stack?.layer.cornerRadius = 16
            stack?.clipsToBounds = true
        }
        
        [firstIconContainer, secondIconContainer].forEach { container in
            container?.layer.cornerRadius = 10
        }
        
        continueButton.layer.cornerRadius = 25
        continueButton.isEnabled = false
        continueButton.alpha = 0.5
        
        // Center the continue button horizontally
        continueButton.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            continueButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            continueButton.heightAnchor.constraint(equalToConstant: 50),
            continueButton.widthAnchor.constraint(equalToConstant: 200)
        ])
    }
    
    private func addTapGestures() {
        let tap1 = UITapGestureRecognizer(target: self, action: #selector(firstOptionTapped))
        firstOptionStack.addGestureRecognizer(tap1)
        firstOptionStack.isUserInteractionEnabled = true
        
        let tap2 = UITapGestureRecognizer(target: self, action: #selector(secondOptionTapped))
        secondOptionStack.addGestureRecognizer(tap2)
        secondOptionStack.isUserInteractionEnabled = true
    }
    
    @objc private func firstOptionTapped() {
        selectedChoice = (selectedChoice == .author) ? .none : .author
    }
    
    @objc private func secondOptionTapped() {
        selectedChoice = (selectedChoice == .listener) ? .none : .listener
    }
    
    @IBAction func continueTapped(_ sender: UIButton) {
        if let supabaseUser = UserDataModelSupabase.shared.cachedCurrentUser {
            UserDataModel.shared.setCurrentUser(supabaseUser)
        }
        
        switch selectedChoice {
        case .author:
            performSegue(withIdentifier: "ShowAuthorDashboard", sender: self)
        case .listener:
            performSegue(withIdentifier: "ShowListenerDashboard", sender: self)
        case .none:
            break
        }
    }
    
    private func updateUIForChoice() {
        // Selection colors (functional - changes based on user interaction)
        let selectedColor = UIColor(red: 0/255, green: 183/255, blue: 147/255, alpha: 1.0)
        let defaultColor = UIColor(red: 20/255, green: 28/255, blue: 34/255, alpha: 1.0)
        let selectedIconColor = UIColor(red: 5/255, green: 115/255, blue: 96/255, alpha: 1.0)
        let defaultIconColor = UIColor(red: 14/255, green: 22/255, blue: 26/255, alpha: 1.0)
        
        // Update first option (Author)
        let firstSelected = (selectedChoice == .author)
        UIView.animate(withDuration: 0.2) {
            self.firstOptionStack.backgroundColor = firstSelected ? selectedColor : defaultColor
            self.firstIconContainer.backgroundColor = firstSelected ? selectedIconColor : defaultIconColor
        }
        
        // Update second option (Listener)
        let secondSelected = (selectedChoice == .listener)
        UIView.animate(withDuration: 0.2) {
            self.secondOptionStack.backgroundColor = secondSelected ? selectedColor : defaultColor
            self.secondIconContainer.backgroundColor = secondSelected ? selectedIconColor : defaultIconColor
        }
        
        // Update continue button
        let isEnabled = (selectedChoice != .none)
        continueButton.isEnabled = isEnabled
        UIView.animate(withDuration: 0.2) {
            self.continueButton.alpha = isEnabled ? 1.0 : 0.5
        }
    }
}
