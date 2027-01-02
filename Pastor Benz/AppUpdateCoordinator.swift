import UIKit

/// Checks for App Store and forced updates on launch and when returning to
/// the foreground. Optional prompts are throttled to once per 24 hours.
@MainActor
final class AppUpdateCoordinator {
    static let lastOptionalCheckKey = "comfortchurch.appUpdate.lastOptionalCheckAt"
    static let fallbackStoreURL = URL(string: "https://apps.apple.com/in/search?term=Pastor%20Benz")!

    private let fetcher: AppUpdateFetching
    private let defaults: UserDefaults
    private let now: () -> Date
    private weak var window: UIWindow?
    private var isChecking = false
    private var optionalAlert: UIAlertController?
    private var forcedController: ForcedUpdateViewController?

    init(
        fetcher: AppUpdateFetching = AppUpdateService(),
        defaults: UserDefaults = .standard,
        now: @escaping () -> Date = Date.init
    ) {
        self.fetcher = fetcher
        self.defaults = defaults
        self.now = now
    }

    func start(from window: UIWindow?) {
        self.window = window
        checkIfNeeded()
    }

    func checkIfNeeded() {
        guard !isChecking else { return }
        isChecking = true
        Task { [weak self] in
            await self?.performCheck()
            self?.isChecking = false
        }
    }

    private func performCheck() async {
        let currentVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
        let configFetch = await fetcher.fetchConfig()

        let config: AppUpdateConfig?
        switch configFetch {
        case .failed:
            // Keep an existing force gate if the config endpoint is unreachable.
            if forcedController?.presentingViewController != nil {
                return
            }
            config = nil
        case .completed(let loaded):
            config = loaded
        }

        let forced = AppUpdateDecision.isForced(currentVersion: currentVersion, config: config)
        let lastCheck = defaults.object(forKey: Self.lastOptionalCheckKey) as? Date
        let optionalDue = AppUpdateDecision.shouldPerformOptionalCheck(
            lastCheck: lastCheck,
            now: now()
        )

        var listing: AppStoreListing?
        var listingCompleted = false
        if forced || optionalDue {
            switch await fetcher.fetchStoreListing() {
            case .failed:
                listingCompleted = false
            case .completed(let loaded):
                listing = loaded
                listingCompleted = true
            }
        }

        let action = AppUpdateDecision.decide(
            currentVersion: currentVersion,
            storeListing: listing,
            config: config,
            lastOptionalCheck: lastCheck,
            now: now()
        )

        let presented = present(action)

        if !forced && optionalDue && listingCompleted && presented {
            defaults.set(now(), forKey: Self.lastOptionalCheckKey)
        }
    }

    @discardableResult
    private func present(_ action: AppUpdateAction) -> Bool {
        switch action {
        case .none:
            dismissForcedIfNeeded()
            return true
        case .optional(let storeURL):
            dismissForcedIfNeeded()
            return presentOptionalAlert(storeURL: storeURL)
        case .forced(let storeURL):
            dismissOptionalAlertIfNeeded()
            return presentForced(storeURL: storeURL)
        }
    }

    private func presentOptionalAlert(storeURL: URL?) -> Bool {
        if optionalAlert?.presentingViewController != nil {
            return true
        }
        guard forcedController?.presentingViewController == nil else { return true }
        guard let presenter = topViewController() else { return false }

        let alert = UIAlertController(
            title: AppUpdateCopy.optionalTitle,
            message: nil,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: AppUpdateCopy.update, style: .default) { [weak self] _ in
            self?.optionalAlert = nil
            self?.openStore(storeURL)
        })
        alert.addAction(UIAlertAction(title: AppUpdateCopy.later, style: .cancel) { [weak self] _ in
            self?.optionalAlert = nil
        })
        optionalAlert = alert
        presenter.present(alert, animated: true)
        return true
    }

    private func presentForced(storeURL: URL?) -> Bool {
        if let forcedController, forcedController.presentingViewController != nil {
            forcedController.storeURL = storeURL
            forcedController.applyCopy()
            return true
        }

        let controller = forcedController ?? ForcedUpdateViewController()
        controller.storeURL = storeURL
        controller.modalPresentationStyle = .fullScreen
        controller.onUpdate = { [weak self] url in
            self?.openStore(url)
        }
        forcedController = controller

        guard let presenter = topViewController() else { return false }
        presenter.present(controller, animated: true)
        return true
    }

    private func dismissForcedIfNeeded() {
        guard let forcedController else { return }
        if forcedController.presentingViewController != nil {
            forcedController.dismiss(animated: true)
        }
        self.forcedController = nil
    }

    private func dismissOptionalAlertIfNeeded() {
        guard let optionalAlert else { return }
        if optionalAlert.presentingViewController != nil {
            optionalAlert.dismiss(animated: true)
        }
        self.optionalAlert = nil
    }

    private func openStore(_ url: URL?) {
        if let url {
            UIApplication.shared.open(url)
            return
        }

        Task { [weak self] in
            guard let self else { return }
            if case .completed(let listing) = await self.fetcher.fetchStoreListing(),
               let resolved = listing?.storeURL {
                await UIApplication.shared.open(resolved)
                return
            }
            await UIApplication.shared.open(Self.fallbackStoreURL)
        }
    }

    private func topViewController() -> UIViewController? {
        var controller = window?.rootViewController
        while let presented = controller?.presentedViewController {
            if presented === forcedController || presented === optionalAlert {
                break
            }
            controller = presented
        }
        return controller
    }
}
