import HotwireNative
import UIKit
import WebKit

let baseURL = URL(string: "https://portal-v2.comfortchurch.in")!
// For local dev: URL(string: "http://localhost:8000")!

class SceneDelegate: UIResponder, UIWindowSceneDelegate, PathConfigurationDelegate {
    var window: UIWindow?

    private let tabBarController = HotwireTabBarController()
    private let appUpdateCoordinator = AppUpdateCoordinator()
    private var tabSpecs: [NativeTabSpec] = NativeTabs.bundledSpecs()
    private var tabsAreLoaded = false
    private var handledNotificationKeys = Set<String>()

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else { return }

        configureHotwire()
        Theme.apply()

        window = UIWindow(windowScene: windowScene)
        window?.backgroundColor = Theme.background
        window?.tintColor = Theme.tint
        window?.overrideUserInterfaceStyle = .light
        window?.rootViewController = tabBarController
        window?.makeKeyAndVisible()

        tabBarController.view.backgroundColor = Theme.background
        Theme.apply(to: tabBarController.tabBar)

        loadTabs()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleNotificationTap(_:)),
            name: Notification.Name("NotificationTapped"),
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleLanguageChange),
            name: AppLanguage.didChangeNotification,
            object: nil
        )

        if NotificationLink.pending != nil || NotificationLink.pendingDeliveryID != nil {
            consumePendingNotification(fallback: nil)
        } else {
            consumePendingNotification(
                fallback: connectionOptions.notificationResponse?.notification.request.content.userInfo
            )
        }

        refreshTabsFromServer()
        appUpdateCoordinator.start(from: window)
    }

    func sceneWillEnterForeground(_ scene: UIScene) {
        appUpdateCoordinator.checkIfNeeded()
    }

    private func configureHotwire() {
        Hotwire.config.debugLoggingEnabled = true
        Hotwire.config.applicationUserAgentPrefix =
            "ComfortChurchApp-iOS; App Version \(appVersion); NativeChrome/1"
        Hotwire.config.showDoneButtonOnModals = true
        Hotwire.config.defaultViewController = { url in
            CustomWebViewController(url: url)
        }
        Hotwire.registerRouteDecisionHandlers([
            MinistryRouteDecisionHandler(),
            AppNavigationRouteDecisionHandler(),
            SafariViewControllerRouteDecisionHandler(),
            SystemNavigationRouteDecisionHandler()
        ])
        Hotwire.config.makeCustomWebView = { configuration in
            MinistryNavigation.captureSessionConfiguration(configuration)
            configuration.userContentController.addUserScript(LoginLinkPromotion.script)
            let webView = WKWebView(frame: .zero, configuration: configuration)
            #if DEBUG
            if #available(iOS 16.4, *) {
                webView.isInspectable = true
            }
            #endif
            Theme.apply(to: webView)
            return webView
        }

        Hotwire.registerBridgeComponents([
            ShareBridgeComponent.self,
            NotificationBridgeComponent.self,
            NavButtonBridgeComponent.self
        ])

        var sources: [PathConfiguration.Source] = []
        if let localURL = Bundle.main.url(forResource: "path-configuration", withExtension: "json") {
            sources.append(.file(localURL))
        }
        sources.append(.server(baseURL.appendingPathComponent("hotwire/path-configuration/ios-v1.json")))
        Hotwire.config.pathConfiguration.delegate = self
        Hotwire.loadPathConfiguration(from: sources)
    }

    private func loadTabs() {
        let language = AppLanguage.current
        let tabs = tabSpecs.map { $0.hotwireTab(baseURL: baseURL, language: language) }
        tabBarController.load(tabs)
        applySelectedTabImages()
        applyThemeChrome()
        tabsAreLoaded = true
    }

    /// Updates titles and selected symbols without recreating navigators.
    private func refreshTabChrome() {
        guard tabsAreLoaded else { return }
        let language = AppLanguage.current

        if #available(iOS 18.0, *) {
            for (index, tab) in tabBarController.tabs.enumerated() where tabSpecs.indices.contains(index) {
                tab.title = tabSpecs[index].title(for: language)
                tab.image = UIImage(systemName: tabSpecs[index].symbol)
            }
        }

        tabBarController.viewControllers?.enumerated().forEach { index, controller in
            guard tabSpecs.indices.contains(index) else { return }
            let spec = tabSpecs[index]
            controller.tabBarItem.title = spec.title(for: language)
            controller.tabBarItem.image = UIImage(systemName: spec.symbol)
            controller.tabBarItem.selectedImage = UIImage(systemName: spec.selectedSymbol)
        }
        applySelectedTabImages()
        applyThemeChrome()
    }

    private func applySelectedTabImages() {
        tabBarController.viewControllers?.enumerated().forEach { index, controller in
            guard tabSpecs.indices.contains(index) else { return }
            controller.tabBarItem.selectedImage = UIImage(systemName: tabSpecs[index].selectedSymbol)
        }
    }

    private func applyThemeChrome() {
        tabBarController.view.backgroundColor = Theme.background
        Theme.apply(to: tabBarController.tabBar)
        tabBarController.viewControllers?.forEach { controller in
            controller.view.backgroundColor = Theme.background
            if let navigationController = controller as? UINavigationController {
                navigationController.view.backgroundColor = Theme.background
                Theme.apply(to: navigationController.navigationBar)
            }
        }
    }

    func pathConfigurationDidUpdate() {
        DispatchQueue.main.async { [weak self] in
            self?.refreshTabsFromServer()
        }
    }

    private func refreshTabsFromServer() {
        let url = baseURL.appendingPathComponent("hotwire/path-configuration/ios-v1.json")
        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let data else { return }
            let specs = NativeTabs.specs(from: data)
            DispatchQueue.main.async {
                self?.replaceTabSpecsIfNeeded(specs)
            }
        }.resume()
    }

    private func replaceTabSpecsIfNeeded(_ specs: [NativeTabSpec]) {
        guard specs != tabSpecs else {
            refreshTabChrome()
            return
        }
        tabSpecs = specs
        // Reloading tabs rebuilds navigators. Only do this before the first
        // successful load; later updates just refresh labels and icons.
        if tabsAreLoaded {
            refreshTabChrome()
        } else {
            loadTabs()
        }
    }

    @objc private func handleLanguageChange() {
        refreshTabChrome()
    }

    @objc private func handleNotificationTap(_ notification: Notification) {
        consumePendingNotification(fallback: notification.userInfo)
    }

    private func consumePendingNotification(fallback userInfo: [AnyHashable: Any]?) {
        let deliveryID = NotificationLink.takePendingDeliveryID()
            ?? userInfo.flatMap { NotificationLink.deliveryID(from: $0) }
        let url = NotificationLink.takePending()
            ?? userInfo.flatMap { info in
                (info["url"] as? URL) ?? NotificationLink.url(from: info, base: baseURL)
            }

        let key = deliveryID ?? url?.absoluteString
        if let key {
            guard handledNotificationKeys.insert(key).inserted else { return }
        } else {
            return
        }

        if let deliveryID {
            postOpenReceipt(deliveryID: deliveryID)
        }
        if let url {
            route(url)
        }
    }

    /// Session cookies may not be copied out of WKWebView yet on a cold start,
    /// so retry the receipt a few times before giving up.
    private func postOpenReceipt(deliveryID: String) {
        Task {
            for attempt in 0..<3 {
                let succeeded = await SessionCookieClient.postJSON(
                    path: "/notifications/open/",
                    body: ["delivery_id": deliveryID],
                    baseURL: baseURL
                )
                if succeeded { return }
                if attempt < 2 {
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                }
            }
        }
    }

    private func route(_ url: URL) {
        if let index = tabSpecs.firstIndex(where: { $0.matches(url) }) {
            selectTab(at: index)
        }
        tabBarController.route(url)
    }

    private func selectTab(at index: Int) {
        if #available(iOS 18.0, *), tabBarController.tabs.indices.contains(index) {
            tabBarController.selectedTab = tabBarController.tabs[index]
        } else {
            tabBarController.selectedIndex = index
        }
    }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "unknown"
    }
}
