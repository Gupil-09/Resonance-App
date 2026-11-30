//
//  ViewController.swift
//  Resonance
//
//  Created by srishti  on 18/11/25.
//

import UIKit

class ViewController: UIViewController {

    override func viewDidLoad() {
        super.viewDidLoad()
        // Do any additional setup after loading the view.
    }

    // MARK: - Push two view controllers (UINavigationController)
    // Set these to match your storyboard View Controller Storyboard IDs
    private let firstViewControllerID = "FirstVC"
    private let secondViewControllerID = "SecondVC"

    // Connect a UIButton to this action in Interface Builder to trigger navigation
    @IBAction func pushTwoViewControllers(_ sender: Any) {
        guard let nav = navigationController else {
            assertionFailure("ViewController is not embedded in a UINavigationController")
            return
        }
        guard let storyboard = storyboard else {
            assertionFailure("Storyboard not available")
            return
        }
        // Instantiate both view controllers by storyboard ID
        let first = storyboard.instantiateViewController(withIdentifier: firstViewControllerID)
        let second = storyboard.instantiateViewController(withIdentifier: secondViewControllerID)

        // Push both at once with a single animation by setting the stack
        let currentStack = nav.viewControllers
        nav.setViewControllers(currentStack + [first, second], animated: true)
    }
}
