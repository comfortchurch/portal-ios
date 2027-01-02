import XCTest
@testable import Pastor_Benz

final class AppUpdateDecisionTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let storeURL = URL(string: "https://apps.apple.com/in/app/id123")!
    private let configStoreURL = URL(string: "https://apps.apple.com/app/id999")!

    func testNoUpdateWhenStoreMatchesCurrent() {
        let action = AppUpdateDecision.decide(
            currentVersion: "1.5",
            storeListing: listing(version: "1.5.0"),
            config: nil,
            lastOptionalCheck: nil,
            now: now
        )
        XCTAssertEqual(action, .none)
    }

    func testOptionalUpdateWhenStoreIsNewer() {
        let action = AppUpdateDecision.decide(
            currentVersion: "1.5",
            storeListing: listing(version: "1.6"),
            config: nil,
            lastOptionalCheck: nil,
            now: now
        )
        XCTAssertEqual(action, .optional(storeURL: storeURL))
    }

    func testOptionalUpdateIsThrottledFor24Hours() {
        let recent = now.addingTimeInterval(-60 * 60)
        let action = AppUpdateDecision.decide(
            currentVersion: "1.5",
            storeListing: listing(version: "1.6"),
            config: nil,
            lastOptionalCheck: recent,
            now: now
        )
        XCTAssertEqual(action, .none)
    }

    func testOptionalUpdateAfter24Hours() {
        let stale = now.addingTimeInterval(-(24 * 60 * 60))
        let action = AppUpdateDecision.decide(
            currentVersion: "1.5",
            storeListing: listing(version: "1.6"),
            config: nil,
            lastOptionalCheck: stale,
            now: now
        )
        XCTAssertEqual(action, .optional(storeURL: storeURL))
    }

    func testForcedUpdateWhenBelowMinimum() {
        let action = AppUpdateDecision.decide(
            currentVersion: "1.5",
            storeListing: listing(version: "1.6"),
            config: AppUpdateConfig(
                updateMode: "force",
                minIOSVersion: "1.6",
                iosStoreURL: configStoreURL
            ),
            lastOptionalCheck: now,
            now: now
        )
        XCTAssertEqual(action, .forced(storeURL: configStoreURL))
    }

    func testForcedUpdateIgnores24HourThrottle() {
        XCTAssertTrue(
            AppUpdateDecision.isForced(
                currentVersion: "1.4.9",
                config: AppUpdateConfig(updateMode: nil, minIOSVersion: "1.5", iosStoreURL: nil)
            )
        )

        let action = AppUpdateDecision.decide(
            currentVersion: "1.4.9",
            storeListing: listing(version: "1.5"),
            config: AppUpdateConfig(updateMode: nil, minIOSVersion: "1.5", iosStoreURL: nil),
            lastOptionalCheck: now.addingTimeInterval(-30),
            now: now
        )
        XCTAssertEqual(action, .forced(storeURL: storeURL))
    }

    func testForcedUpdateFallsBackToLookupURL() {
        let url = AppUpdateDecision.forcedStoreURL(
            config: AppUpdateConfig(updateMode: nil, minIOSVersion: "2.0", iosStoreURL: nil),
            listing: listing(version: "2.0")
        )
        XCTAssertEqual(url, storeURL)
    }

    func testMissingMinimumDoesNotForce() {
        XCTAssertFalse(
            AppUpdateDecision.isForced(
                currentVersion: "1.0",
                config: AppUpdateConfig(updateMode: "force", minIOSVersion: nil, iosStoreURL: nil)
            )
        )
        XCTAssertFalse(AppUpdateDecision.isForced(currentVersion: "1.0", config: nil))
    }

    func testCurrentAtOrAboveMinimumIsNotForced() {
        XCTAssertFalse(
            AppUpdateDecision.isForced(
                currentVersion: "1.5",
                config: AppUpdateConfig(updateMode: nil, minIOSVersion: "1.5.0", iosStoreURL: nil)
            )
        )
        XCTAssertFalse(
            AppUpdateDecision.isForced(
                currentVersion: "1.6",
                config: AppUpdateConfig(updateMode: nil, minIOSVersion: "1.5", iosStoreURL: nil)
            )
        )
    }

    func testMissingStoreListingDoesNotPromptOptionalUpdate() {
        let action = AppUpdateDecision.decide(
            currentVersion: "1.5",
            storeListing: nil,
            config: nil,
            lastOptionalCheck: nil,
            now: now
        )
        XCTAssertEqual(action, .none)
    }

    private func listing(version: String) -> AppStoreListing {
        AppStoreListing(version: version, trackViewURL: storeURL, trackId: 123)
    }
}
