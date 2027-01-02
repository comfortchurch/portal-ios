import Foundation

enum AppUpdateAction: Equatable {
    case none
    case optional(storeURL: URL?)
    case forced(storeURL: URL?)
}

enum AppUpdateDecision {
    static let optionalCheckInterval: TimeInterval = 24 * 60 * 60

    /// Forced updates ignore the 24-hour throttle. Optional App Store prompts
    /// run at most once per `optionalCheckInterval` unless `forceOptionalCheck`
    /// is true (used by tests).
    static func decide(
        currentVersion: String,
        storeListing: AppStoreListing?,
        config: AppUpdateConfig?,
        lastOptionalCheck: Date?,
        now: Date,
        optionalCheckInterval: TimeInterval = optionalCheckInterval
    ) -> AppUpdateAction {
        if isForced(currentVersion: currentVersion, config: config) {
            return .forced(storeURL: forcedStoreURL(config: config, listing: storeListing))
        }

        guard shouldPerformOptionalCheck(
            lastCheck: lastOptionalCheck,
            now: now,
            interval: optionalCheckInterval
        ) else {
            return .none
        }

        guard
            let listing = storeListing,
            AppVersion.isNewer(listing.version, than: currentVersion)
        else {
            return .none
        }

        return .optional(storeURL: listing.storeURL)
    }

    static func isForced(currentVersion: String, config: AppUpdateConfig?) -> Bool {
        guard let minimum = config?.minIOSVersion, !minimum.isEmpty else {
            return false
        }
        return AppVersion.isOlder(currentVersion, than: minimum)
    }

    static func shouldPerformOptionalCheck(
        lastCheck: Date?,
        now: Date,
        interval: TimeInterval = optionalCheckInterval
    ) -> Bool {
        guard let lastCheck else { return true }
        return now.timeIntervalSince(lastCheck) >= interval
    }

    static func forcedStoreURL(config: AppUpdateConfig?, listing: AppStoreListing?) -> URL? {
        config?.iosStoreURL ?? listing?.storeURL
    }
}
