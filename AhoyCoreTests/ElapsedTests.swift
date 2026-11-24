import XCTest
import AhoyCore

final class ElapsedTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 100_000)

    private func short(_ seconds: TimeInterval) -> String {
        Elapsed.short(from: now - seconds, to: now)
    }

    func testUnderAMinuteIsNow() {
        XCTAssertEqual(short(0), "now")
        XCTAssertEqual(short(59), "now")
    }

    func testMinutesHoursAndDays() {
        XCTAssertEqual(short(60), "1m")
        XCTAssertEqual(short(37 * 60 + 27), "37m")
        XCTAssertEqual(short(3600), "1h")
        XCTAssertEqual(short(23 * 3600 + 59 * 60), "23h")
        XCTAssertEqual(short(2 * 86_400), "2d")
    }

    func testFutureDateIsNow() {
        XCTAssertEqual(Elapsed.short(from: now + 30, to: now), "now")
    }
}
