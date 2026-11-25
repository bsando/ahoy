import XCTest
import AhoyCore

final class ScreenSelectionTests: XCTestCase {
    private let laptop = ScreenInfo(id: 1, hasNotch: true)
    private let external = ScreenInfo(id: 2, hasNotch: false)

    func testEveryScreen() {
        XCTAssertEqual(ScreenChoice.every.screens(from: [external, laptop]), [external, laptop])
    }

    func testMainIsTheFirstScreen() {
        XCTAssertEqual(ScreenChoice.main.screens(from: [external, laptop]), [external])
    }

    func testNotchOnly() {
        XCTAssertEqual(ScreenChoice.notchOnly.screens(from: [external, laptop]), [laptop])
    }

    func testNotchOnlyWithoutANotchIsEmpty() {
        XCTAssertEqual(ScreenChoice.notchOnly.screens(from: [external]), [])
    }

    func testNoScreens() {
        XCTAssertEqual(ScreenChoice.main.screens(from: []), [])
    }

    func testNowhereIsNoScreens() {
        XCTAssertEqual(ScreenChoice.nowhere.screens(from: [laptop, external]), [])
    }
}
