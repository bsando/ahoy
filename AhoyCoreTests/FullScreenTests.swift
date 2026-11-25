import XCTest
import AhoyCore

final class FullScreenTests: XCTestCase {
    private let screen = CGRect(x: 0, y: 0, width: 2560, height: 1440)

    func testWindowFillingTheScreenIsFullScreen() {
        XCTAssertTrue(FullScreen.covers(screen, windows: [CGRect(x: 0, y: 0, width: 2560, height: 1440)]))
    }

    func testMaximisedWindowUnderTheMenuBarIsNot() {
        XCTAssertFalse(FullScreen.covers(screen, windows: [CGRect(x: 0, y: 0, width: 2560, height: 1415)]))
    }

    func testNoWindows() {
        XCTAssertFalse(FullScreen.covers(screen, windows: []))
    }
}
