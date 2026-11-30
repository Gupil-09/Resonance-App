
import UIKit

enum AppTheme {
    private static func color(dark: UIColor, light: UIColor) -> UIColor {
        UIColor { trait in
            trait.userInterfaceStyle == .dark ? dark : light
        }
    }

    static let accent = UIColor(red: 64 / 255, green: 224 / 255, blue: 208 / 255, alpha: 1.0)
    static let selectedTab = UIColor(red: 9 / 255, green: 169 / 255, blue: 162 / 255, alpha: 1.0)
    static let destructive = UIColor.systemRed

    static var primaryBackground: UIColor {
        color(
            dark: UIColor(red: 18 / 255, green: 28 / 255, blue: 42 / 255, alpha: 1),
            light: UIColor(red: 245 / 255, green: 248 / 255, blue: 252 / 255, alpha: 1)
        )
    }

    static var secondaryBackground: UIColor {
        color(
            dark: UIColor(red: 24 / 255, green: 37 / 255, blue: 55 / 255, alpha: 1),
            light: UIColor.white
        )
    }

    static var subtleCardBackground: UIColor {
        color(
            dark: UIColor(white: 1.0, alpha: 0.06),
            light: UIColor(red: 233 / 255, green: 239 / 255, blue: 247 / 255, alpha: 1.0)
        )
    }

    static var statCardBackground: UIColor {
        color(
            dark: UIColor(red: 28 / 255, green: 39 / 255, blue: 55 / 255, alpha: 1),
            light: UIColor(red: 230 / 255, green: 238 / 255, blue: 248 / 255, alpha: 1)
        )
    }

    static var separator: UIColor {
        color(
            dark: UIColor(white: 1.0, alpha: 0.12),
            light: UIColor(white: 0.0, alpha: 0.09)
        )
    }

    static var primaryText: UIColor { .label }
    static var secondaryText: UIColor { .secondaryLabel }
    static var tertiaryText: UIColor { .tertiaryLabel }

    static var tabUnselected: UIColor {
        color(
            dark: UIColor(white: 1.0, alpha: 0.72),
            light: UIColor(red: 93 / 255, green: 109 / 255, blue: 128 / 255, alpha: 1.0)
        )
    }

    static var activityIndicator: UIColor {
        color(dark: .white, light: .gray)
    }

    static func navigationAppearance() -> UINavigationBarAppearance {
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        appearance.titleTextAttributes = [
            .foregroundColor: primaryText,
            .font: UIFont.systemFont(ofSize: 18, weight: .bold)
        ]
        appearance.largeTitleTextAttributes = [
            .foregroundColor: primaryText,
            .font: UIFont.systemFont(ofSize: 18, weight: .bold)
        ]
        return appearance
    }
}

extension UIViewController {
    func setupCustomNavigationTitle(_ titleText: String) {
        self.title = titleText
        
        // Use the system-provided back button for consistent native behavior.
        self.navigationItem.leftBarButtonItem = nil
        self.navigationItem.hidesBackButton = false
        
        // Ensure the title is permanently small and centered
        navigationItem.largeTitleDisplayMode = .never
        
        let appearance = AppTheme.navigationAppearance()
        
        navigationItem.standardAppearance = appearance
        navigationItem.scrollEdgeAppearance = appearance
        navigationItem.compactAppearance = appearance
    }
}
