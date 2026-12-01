import XCTest
@testable import AhoyCore

final class WelcomeRulesTests: XCTestCase {
    func testShowsOnlyWhenNotInstalled() {
        XCTAssertTrue(WelcomeRules.shouldShow(status: .notInstalled))
        XCTAssertFalse(WelcomeRules.shouldShow(status: .installed))
        XCTAssertFalse(WelcomeRules.shouldShow(status: .stale(path: "/old/ahoy-hook")))
    }
}
