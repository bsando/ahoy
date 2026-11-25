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

    func testNewDefaults() {
        let s = AhoySettings(defaults: suite)
        XCTAssertEqual(s.nameBy, .title)
        XCTAssertEqual(s.clickOpens, .longestWaiting)
        XCTAssertEqual(s.doneMinutes, 30)
        XCTAssertEqual(s.sweepHours, 24)
        XCTAssertTrue(s.hoverMarksSeen)
        XCTAssertTrue(s.showWorking)
        XCTAssertTrue(s.showIdle)
        XCTAssertTrue(s.showElapsed)
    }

    func testNewValuesRoundTrip() {
        let s = AhoySettings(defaults: suite)
        s.nameBy = .both
        s.clickOpens = .mostRecent
        s.doneMinutes = 10
        s.sweepHours = 72
        s.hoverMarksSeen = false
        s.showWorking = false
        s.showIdle = false
        s.showElapsed = false
        let t = AhoySettings(defaults: suite)
        XCTAssertEqual(t.nameBy, .both)
        XCTAssertEqual(t.clickOpens, .mostRecent)
        XCTAssertEqual(t.doneMinutes, 10)
        XCTAssertEqual(t.sweepHours, 72)
        XCTAssertFalse(t.hoverMarksSeen)
        XCTAssertFalse(t.showWorking)
        XCTAssertFalse(t.showIdle)
        XCTAssertFalse(t.showElapsed)
    }

    func testOffListMinutesFallBack() {
        suite.set(45, forKey: "doneMinutes")
        suite.set(7, forKey: "sweepHours")
        XCTAssertEqual(AhoySettings(defaults: suite).doneMinutes, 30)
        XCTAssertEqual(AhoySettings(defaults: suite).sweepHours, 24)
    }
}
