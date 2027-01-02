import UIKit

/// Checks for App Store and forced updates on launch and when returning to
/// the foreground. Optional prompts are throttled to once per 24 hours.
@MainActor
final class AppUpdateCoordinator {
    static let lastOptionalCheckKey = "comfortchurch.appUpdate.lastOptionalCheckAt"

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
        let config = await fetcher.fetchConfig()
        let forced = AppUpdateDecision.isForced(currentVersion: currentVersion, config: config)

        let lastCheck = defaults.object(forKey: Self.lastOptionalCheckKey) as? Date
        let optionalDue = AppUpdateDecision.shouldPerformOptionalCheck(
            lastCheck: lastCheck,
            now: now()
        )

        var listing: AppStoreListing?
        if forced || optionalDue {
            listing = await fetcher.fetchStoreListing()
        }

        if !forced && optionalDue {
            defaults.set(now(), forKey: Self.lastOptionalCheckKey)
        }

        let action = AppUpdateDecision.decide(
            currentVersion: currentVersion,
            storeListing: listing,
            config: config,
            lastOptionalCheck: lastCheck,
            now: now()
        )

        present(action)
    }

    private func present(_ action: AppUpdateAction) {
        switch action {
        case .none:
            dismissForcedIfNeeded()
        case .optional(let storeURL):
            dismissForcedIfNeeded()
            presentOptionalAlert(storeURL: storeURL)
        case .forced(let storeURL):
            dismissOptionalAlertIfNeeded()
            presentForced(storeURL: storeURL)
        }
    }

    private func presentOptionalAlert(storeURL: URL?) {
        guard optionalAlert == nil, forcedController == nil else { return }
        guard let presenter = topViewController() else { return }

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
    }

    private func presentForced(storeURL: URL?) {
        if let forcedController {
            forcedController.storeURL = storeURL
            forcedController.applyCopy()
            return
        }

        let controller = ForcedUpdateViewController()
        controller.storeURL = storeURL
        controller.modalPresentationStyle = .fullScreen
        controller.onUpdate = { [weak self] url in
            self?.openStore(url)
        }
        forcedController = controller

        guard let presenter = topViewController() else { return }
        presenter.present(controller, animated: true)
    }

    private func dismissForcedIfNeeded() {
        guard let forcedController else { return }
        forcedController.dismiss(animated: true)
        self.forcedController = nil
    }

    private func dismissOptionalAlertIfNeeded() {
        guard let optionalAlert else { return }
        optionalAlert.dismiss(animated: true)
        self.optionalAlert = nil
    }

    private func openStore(_ url: URL?) {
        guard let url else { return }
        UIApplication.shared.open(url)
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
