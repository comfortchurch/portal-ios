import HotwireNative
import UIKit
import WebKit

class CustomWebViewController: HotwireWebViewController {
    private var didPinVisitableViewToSafeArea = false

    override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.largeTitleDisplayMode = .never
        extendedLayoutIncludesOpaqueBars = false
        applyThemeBackground()
        pinVisitableViewToSafeArea()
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
    }

    override func visitableDidRender() {
        super.visitableDidRender()
        refreshNavigationChrome()
        detectLanguage()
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
        if let title = visitableView.webView?.title, !title.isEmpty {
            navigationItem.title = title
            return
        }

        visitableView.webView?.evaluateJavaScript("document.title") { [weak self] result, _ in
            guard let title = result as? String, !title.isEmpty else { return }
            self?.navigationItem.title = title
        }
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
