import XCTest
@testable import Pastor_Benz

final class AppUpdateJSONTests: XCTestCase {
    func testParsesLookupPayload() {
        let json = """
        {
          "resultCount": 1,
          "results": [
            {
              "version": "1.6",
              "trackViewUrl": "https://apps.apple.com/in/app/pastor-benz/id123",
              "trackId": 123
            }
          ]
        }
        """.data(using: .utf8)!

        let listing = AppUpdateJSON.storeListing(from: json)
        XCTAssertEqual(listing?.version, "1.6")
        XCTAssertEqual(listing?.trackId, 123)
        XCTAssertEqual(
            listing?.storeURL?.absoluteString,
            "https://apps.apple.com/in/app/pastor-benz/id123"
        )
    }

    func testLookupFallsBackToTrackId() {
        let listing = AppStoreListing(version: "1.6", trackViewURL: nil, trackId: 555)
        XCTAssertEqual(listing.storeURL?.absoluteString, "https://apps.apple.com/app/id555")
    }

    func testEmptyLookupResultsAreIgnored() {
        let json = #"{"resultCount":0,"results":[]}"#.data(using: .utf8)!
        XCTAssertNil(AppUpdateJSON.storeListing(from: json))
    }

    func testParsesAppConfig() {
        let json = """
        {
          "update_mode": "force",
          "min_android_version_code": 12,
          "min_ios_version": "1.6",
          "android_store_url": "https://play.google.com/store/apps/details?id=in.comfortchurch.portal",
          "ios_store_url": "https://apps.apple.com/app/id123"
        }
        """.data(using: .utf8)!

        let config = AppUpdateJSON.config(from: json)
        XCTAssertEqual(config?.updateMode, "force")
        XCTAssertEqual(config?.minIOSVersion, "1.6")
        XCTAssertEqual(config?.iosStoreURL?.absoluteString, "https://apps.apple.com/app/id123")
    }

    func testMissingOrInvalidConfigMeansNoForce() {
        XCTAssertNil(AppUpdateJSON.config(from: nil))
        XCTAssertNil(AppUpdateJSON.config(from: Data("not-json".utf8)))

        let missingMin = #"{"update_mode":"force"}"#.data(using: .utf8)!
        let config = AppUpdateJSON.config(from: missingMin)
        XCTAssertNil(config?.minIOSVersion)
        XCTAssertFalse(AppUpdateDecision.isForced(currentVersion: "1.0", config: config))
    }
}
