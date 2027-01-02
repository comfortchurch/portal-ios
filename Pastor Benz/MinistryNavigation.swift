import Foundation
import HotwireNative
import UIKit
import WebKit

/// Routes Sunday School and other Comfort Church ministry hosts into a plain
/// WKWebView. Hotwire's cross-origin redirect recovery uses URLSession, which
/// would consume a single-use SSO token before the WebView can store the cookie.
enum MinistryNavigation {
    static let portalHosts: Set<String> = [
        "portal-v2.comfortchurch.in",
        "portal.comfortchurch.in",
        "admin.comfortchurch.in"
    ]

    /// Process pool and data store copied from the Hotwire session WebView.
    static var processPool: WKProcessPool?
    static var websiteDataStore: WKWebsiteDataStore?

    static func captureSessionConfiguration(_ configuration: WKWebViewConfiguration) {
        processPool = configuration.processPool
        websiteDataStore = configuration.websiteDataStore
    }

    static func shouldOpenInMinistryBrowser(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https", let host = url.host?.lowercased() else {
            return false
        }

        if isPortalHost(host) {
            return isPortalHandoff(url)
        }

        return host == "comfortchurch.in" || host.hasSuffix(".comfortchurch.in")
    }

    static func isPortalHost(_ host: String) -> Bool {
        let lowered = host.lowercased()
        return portalHosts.contains(lowered) || lowered == baseURL.host?.lowercased()
    }

    /// `/go/<anything>/` hand-offs, including `/go/sundayschool/`.
    static func isPortalHandoff(_ url: URL) -> Bool {
        let path = url.path
        guard path.hasPrefix("/go/") else { return false }
        let rest = path.dropFirst(4)
        return !rest.isEmpty && rest != "/"
    }

    static func makeWebViewConfiguration() -> WKWebViewConfiguration {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = websiteDataStore ?? .default()
        if let processPool {
            configuration.processPool = processPool
        }
        configuration.defaultWebpagePreferences.preferredContentMode = .mobile
        configuration.applicationNameForUserAgent = Hotwire.config.userAgent
        return configuration
    }

    static func open(_ url: URL, from navigator: Navigating) {
        let navigationController = navigator.activeNavigationController
        if let current = navigationController.topViewController as? MinistryWebViewController {
            current.load(url)
            return
        }

        let controller = MinistryWebViewController(url: url)
        navigationController.pushViewController(controller, animated: true)
    }
}

/// Must run before Safari and system handlers so ministry hosts stay in the app
/// and `/go/` never becomes a Hotwire visit.
struct MinistryRouteDecisionHandler: RouteDecisionHandler {
    let name = "ministry-browser"

    func matches(proposal: VisitProposal, configuration: Navigator.Configuration) -> Bool {
        MinistryNavigation.shouldOpenInMinistryBrowser(proposal.url)
    }

    func handle(
        proposal: VisitProposal,
        configuration: Navigator.Configuration,
        navigator: Navigating
    ) -> Router.Decision {
        MinistryNavigation.open(proposal.url, from: navigator)
        return .cancel
    }
}
