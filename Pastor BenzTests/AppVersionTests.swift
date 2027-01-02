import XCTest
@testable import Pastor_Benz

final class AppVersionTests: XCTestCase {
    func testEqualVersionsWithDifferentPadding() {
        XCTAssertEqual(AppVersion.compare("1.5", "1.5.0"), .orderedSame)
        XCTAssertEqual(AppVersion.compare("1.5.0", "1.5"), .orderedSame)
        XCTAssertFalse(AppVersion.isOlder("1.5", than: "1.5.0"))
        XCTAssertFalse(AppVersion.isNewer("1.5.0", than: "1.5"))
    }

    func testNumericOrderingBeatsLexicographicOrdering() {
        XCTAssertTrue(AppVersion.isOlder("1.9", than: "1.10"))
        XCTAssertTrue(AppVersion.isNewer("1.10", than: "1.9"))
        XCTAssertEqual(AppVersion.compare("1.10", "1.9"), .orderedDescending)
    }

    func testPatchAndMinorBumps() {
        XCTAssertTrue(AppVersion.isOlder("1.5", than: "1.5.1"))
        XCTAssertTrue(AppVersion.isOlder("1.5.1", than: "1.6"))
        XCTAssertTrue(AppVersion.isNewer("2.0", than: "1.9.9"))
        XCTAssertFalse(AppVersion.isOlder("1.6", than: "1.5.9"))
    }

    func testWhitespaceAndSuffixes() {
        XCTAssertEqual(AppVersion.compare(" 1.5 ", "1.5"), .orderedSame)
        XCTAssertTrue(AppVersion.isOlder("1.5-beta", than: "1.6"))
        XCTAssertEqual(AppVersion.components(of: ""), [0])
    }
}
