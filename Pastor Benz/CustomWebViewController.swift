import HotwireNative
import UIKit
import WebKit

class CustomWebViewController: HotwireWebViewController {
    private var didPinVisitableViewToSafeArea = false
    private lazy var tabRootLogoItem = makeTabRootLogoItem()

    override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.largeTitleDisplayMode = .never
        extendedLayoutIncludesOpaqueBars = false
        applyThemeBackground()
        pinVisitableViewToSafeArea()
        applyPageTitle()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        applyThemeBackground()
        refreshNavigationChrome()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        refreshNavigationChrome()
    }

    override func visitableDidActivateWebView(_ webView: WKWebView) {
        super.visitableDidActivateWebView(webView)
        Theme.apply(to: webView)
        configureWebViewInsets(webView)
        LoginLinkPromotion.install(on: webView)
        observeWebViewURL(webView)
    }

    override func visitableDidRender() {
        super.visitableDidRender()
        if let webView = visitableView.webView {
            LoginLinkPromotion.install(on: webView)
        }
        refreshNavigationChrome()
        detectLanguage()
        recoverReplacedLoginIfNeeded()
    }

    /// The portal uses `viewport-fit=cover` and, with `NativeChrome/1`, drops
    /// the web safe-area padding. Hotwire also pins the web view to the full
    /// visitable view, which extends under the glass bars. Keep the web
    /// content inside the safe area so the first paint is not hidden.
    private func pinVisitableViewToSafeArea() {
        guard !didPinVisitableViewToSafeArea else { return }
        didPinVisitableViewToSafeArea = true

        let pinned = view.constraints.filter { constraint in
            (constraint.firstItem as? UIView) == visitableView
                || (constraint.secondItem as? UIView) == visitableView
        }
        NSLayoutConstraint.deactivate(pinned)

        NSLayoutConstraint.activate([
            visitableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            visitableView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            visitableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            visitableView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
    }

    private func applyThemeBackground() {
        Theme.apply(to: self)
        visitableView.backgroundColor = Theme.background
        if let webView = visitableView.webView {
            Theme.apply(to: webView)
        }
    }

    private func configureWebViewInsets(_ webView: WKWebView) {
        // The web view is already laid out inside the safe area, so WebKit
        // should not add a second automatic inset.
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.contentInset = .zero
        webView.scrollView.verticalScrollIndicatorInsets = .zero
    }

    private func refreshNavigationChrome() {
        applyPageTitle()
        navButtonComponent?.reapplyButtons()
        navButtonComponent?.restoreButtonsFromPageIfNeeded()
    }

    private func applyPageTitle() {
        if showsTabRootLogo {
            showTabRootLogo()
            return
        }

        hideTabRootLogo()

        if let title = visitableView.webView?.title, !title.isEmpty {
            navigationItem.title = title
            return
        }

        visitableView.webView?.evaluateJavaScript("document.title") { [weak self] result, _ in
            guard let self, !self.showsTabRootLogo else { return }
            guard let title = result as? String, !title.isEmpty else { return }
            self.navigationItem.title = title
        }
    }

    /// Every bottom-tab root replaces the leading title with the church mark.
    /// Pushed pages and modal screens keep their text titles.
    private var showsTabRootLogo: Bool {
        guard let navigationController else {
            return tabBarController != nil
        }
        guard navigationController.viewControllers.first === self else { return false }
        guard navigationController.presentingViewController == nil else { return false }
        guard tabBarController != nil || navigationController.tabBarController != nil else { return false }
        // A frame navigation can replace the root page in place. Only the tab's
        // own URL keeps the logo; Login and other replaced pages use a text title.
        return normalizedPath(visibleURL) == normalizedPath(initialVisitableURL)
    }

    private var visibleURL: URL {
        visitableView.webView?.url ?? currentVisitableURL
    }

    private var urlObservation: NSKeyValueObservation?
    private var isRecoveringLoginVisit = false

    private func observeWebViewURL(_ webView: WKWebView) {
        urlObservation = webView.observe(\.url, options: [.new]) { [weak self] _, _ in
            DispatchQueue.main.async {
                self?.refreshNavigationChrome()
                self?.recoverReplacedLoginIfNeeded()
            }
        }
    }

    /// If a login tap still replaced this tab root, put the tab page back and
    /// push Login so it has a text title and a back button.
    private func recoverReplacedLoginIfNeeded() {
        guard !isRecoveringLoginVisit else { return }
        guard isTabRootController else { return }
        guard normalizedPath(visibleURL) == "/accounts/login" else { return }
        guard let tabs = tabBarController as? HotwireTabBarController else { return }

        isRecoveringLoginVisit = true
        let loginURL = visibleURL
        let rootURL = initialVisitableURL
        tabs.route(rootURL, options: VisitOptions(action: .replace), parameters: nil)
        DispatchQueue.main.async { [weak self] in
            tabs.route(loginURL)
            self?.isRecoveringLoginVisit = false
        }
    }

    private var isTabRootController: Bool {
        guard let navigationController else { return false }
        guard navigationController.viewControllers.first === self else { return false }
        guard navigationController.presentingViewController == nil else { return false }
        return tabBarController != nil || navigationController.tabBarController != nil
    }

    private func normalizedPath(_ url: URL) -> String {
        let path = url.path
        if path.isEmpty || path == "/" { return "/" }
        return path.hasSuffix("/") ? String(path.dropLast()) : path
    }

    private func showTabRootLogo() {
        navigationItem.title = nil
        navigationItem.titleView = nil
        navigationItem.backButtonTitle = "Comfort Church"
        navigationItem.leftBarButtonItem = tabRootLogoItem
        navigationItem.leftItemsSupplementBackButton = false
    }

    private func hideTabRootLogo() {
        if navigationItem.leftBarButtonItem === tabRootLogoItem {
            navigationItem.leftBarButtonItem = nil
        }
    }

    private func makeTabRootLogoItem() -> UIBarButtonItem {
        let imageView = UIImageView(image: UIImage(named: "HomeLogo"))
        imageView.contentMode = .scaleAspectFit
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.isAccessibilityElement = true
        imageView.accessibilityLabel = "Comfort Church"
        imageView.accessibilityTraits = .image
        NSLayoutConstraint.activate([
            imageView.widthAnchor.constraint(equalToConstant: 30),
            imageView.heightAnchor.constraint(equalToConstant: 30)
        ])

        let item = UIBarButtonItem(customView: imageView)
        item.accessibilityLabel = "Comfort Church"
        if #available(iOS 26.0, *) {
            item.hidesSharedBackground = true
        }
        return item
    }

    private var navButtonComponent: NavButtonBridgeComponent? {
        bridgeDelegate.component()
    }

    private func detectLanguage() {
        visitableView.webView?.evaluateJavaScript(
            """
            (function() {
              var tamil = document.querySelector('#language-ta');
              if (tamil && tamil.checked) { return 'ta'; }
              var english = document.querySelector('#language-en');
              if (english && english.checked) { return 'en'; }
              return '';
            })();
            """
        ) { result, _ in
            guard let raw = result as? String, let language = AppLanguage(rawValue: raw) else {
                return
            }
            AppLanguage.update(language)
        }
    }
}
