import XCTest
import AhoyCore

final class AhoySettingsTests: XCTestCase {
    private var suite: UserDefaults!

    override func setUp() {
        suite = UserDefaults(suiteName: "ahoy-tests-\(UUID().uuidString)")!
    }

    func testDefaults() {
        let s = AhoySettings(defaults: suite)
        XCTAssertEqual(s.showOn, .every)
        XCTAssertFalse(s.quietDots)
        XCTAssertTrue(s.ignoreViewed)
        XCTAssertFalse(s.vsCodeInFrontIsViewed)
    }

    func testViewedSettingsRoundTrip() {
        let s = AhoySettings(defaults: suite)
        s.ignoreViewed = false
        s.vsCodeInFrontIsViewed = true
        XCTAssertFalse(AhoySettings(defaults: suite).ignoreViewed)
        XCTAssertTrue(AhoySettings(defaults: suite).vsCodeInFrontIsViewed)
    }

    func testValuesRoundTrip() {
        var s = AhoySettings(defaults: suite)
        s.showOn = .notchOnly
        s.quietDots = true
        XCTAssertEqual(AhoySettings(defaults: suite).showOn, .notchOnly)
        XCTAssertTrue(AhoySettings(defaults: suite).quietDots)
        XCTAssertEqual(suite.string(forKey: "showOn"), "notchOnly")
    }

    func testUnknownShowOnFallsBackToEvery() {
        suite.set("sideways", forKey: "showOn")
        XCTAssertEqual(AhoySettings(defaults: suite).showOn, .every)
    }
}
