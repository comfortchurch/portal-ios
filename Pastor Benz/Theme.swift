import UIKit
import WebKit

/// Portal colours from `website/static/website/css/input.css`.
/// Dark mode uses the same values because the web app has no dark theme.
enum Theme {
    /// `bg-secondary-container`: rgb(249 228 201) / `#F9E4C9`
    static let background = UIColor(red: 249 / 255, green: 228 / 255, blue: 201 / 255, alpha: 1)

    /// `primary`: rgb(61 22 11) / `#3D160B`
    static let primary = UIColor(red: 61 / 255, green: 22 / 255, blue: 11 / 255, alpha: 1)

    /// `primary-container`: rgb(88 43 30) / `#582B1E`
    static let primaryContainer = UIColor(red: 88 / 255, green: 43 / 255, blue: 30 / 255, alpha: 1)

    /// Selected tab, back chevron, and bar-button icons.
    static let tint = primaryContainer

    /// Unselected tabs: brand brown at about 60% alpha.
    static let unselected = primaryContainer.withAlphaComponent(0.6)

    static func apply() {
        let navigationAppearance = makeNavigationAppearance()
        let navigationBar = UINavigationBar.appearance()
        navigationBar.standardAppearance = navigationAppearance
        navigationBar.scrollEdgeAppearance = navigationAppearance
        navigationBar.compactAppearance = navigationAppearance
        navigationBar.compactScrollEdgeAppearance = navigationAppearance
        navigationBar.tintColor = tint
        navigationBar.isTranslucent = true

        let tabAppearance = makeTabBarAppearance()
        let tabBar = UITabBar.appearance()
        tabBar.standardAppearance = tabAppearance
        tabBar.scrollEdgeAppearance = tabAppearance
        tabBar.tintColor = tint
        tabBar.unselectedItemTintColor = unselected
        tabBar.isTranslucent = true
    }

    static func apply(to viewController: UIViewController) {
        viewController.view.backgroundColor = background
        viewController.view.tintColor = tint
        if let navigationController = viewController.navigationController {
            navigationController.view.backgroundColor = background
            apply(to: navigationController.navigationBar)
        }
    }

    static func apply(to navigationBar: UINavigationBar) {
        let appearance = makeNavigationAppearance()
        navigationBar.standardAppearance = appearance
        navigationBar.scrollEdgeAppearance = appearance
        navigationBar.compactAppearance = appearance
        navigationBar.compactScrollEdgeAppearance = appearance
        navigationBar.tintColor = tint
        navigationBar.isTranslucent = true
    }

    static func apply(to tabBar: UITabBar) {
        let appearance = makeTabBarAppearance()
        tabBar.standardAppearance = appearance
        tabBar.scrollEdgeAppearance = appearance
        tabBar.tintColor = tint
        tabBar.unselectedItemTintColor = unselected
        tabBar.isTranslucent = true
        tabBar.barTintColor = background
    }

    static func apply(to webView: WKWebView) {
        webView.isOpaque = false
        webView.backgroundColor = background
        webView.scrollView.backgroundColor = background
        webView.underPageBackgroundColor = background
    }

    private static func makeNavigationAppearance() -> UINavigationBarAppearance {
        let appearance = UINavigationBarAppearance()
        appearance.configureWithDefaultBackground()
        // iOS 26 glass samples whatever sits behind the bar. A custom fill
        // would replace that material, so only iOS 18 gets a beige background.
        if #unavailable(iOS 26.0) {
            appearance.backgroundColor = background
        }
        appearance.titleTextAttributes = [.foregroundColor: primary]
        appearance.largeTitleTextAttributes = [.foregroundColor: primary]

        let buttonAppearance = UIBarButtonItemAppearance(style: .plain)
        buttonAppearance.normal.titleTextAttributes = [.foregroundColor: tint]
        buttonAppearance.highlighted.titleTextAttributes = [.foregroundColor: primary]
        appearance.buttonAppearance = buttonAppearance
        appearance.backButtonAppearance = buttonAppearance
        appearance.doneButtonAppearance = buttonAppearance
        return appearance
    }

    private static func makeTabBarAppearance() -> UITabBarAppearance {
        let appearance = UITabBarAppearance()
        appearance.configureWithDefaultBackground()
        if #unavailable(iOS 26.0) {
            appearance.backgroundColor = background
        }

        applyTabItemColors(to: appearance.stackedLayoutAppearance)
        applyTabItemColors(to: appearance.inlineLayoutAppearance)
        applyTabItemColors(to: appearance.compactInlineLayoutAppearance)
        return appearance
    }

    private static func applyTabItemColors(to itemAppearance: UITabBarItemAppearance) {
        itemAppearance.normal.iconColor = unselected
        itemAppearance.normal.titleTextAttributes = [.foregroundColor: unselected]
        itemAppearance.selected.iconColor = tint
        itemAppearance.selected.titleTextAttributes = [.foregroundColor: primary]
    }
}
