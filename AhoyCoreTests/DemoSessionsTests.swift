import XCTest
@testable import AhoyCore

final class DemoSessionsTests: XCTestCase {
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    func testTimelineStartsEmpty() {
        XCTAssertTrue(DemoSessions.timeline(elapsed: 0, now: now).isEmpty)
    }

    func testTimelineShowsDoneThenEverything() {
        XCTAssertEqual(DemoSessions.timeline(elapsed: 4, now: now).map(\.project), ["website"])
        XCTAssertEqual(DemoSessions.timeline(elapsed: 7, now: now).map(\.project),
                       ["website", "api-server", "docs-site", "ios-app"])
    }

    func testApiServerAsksTheQuestion() {
        let record = DemoSessions.apiServer(now: now)
        XCTAssertEqual(record.state, .blocked)
        XCTAssertEqual(record.detail, "Should I run the migration on staging?")
    }

    func testDemoRecordsCantJump() {
        for record in DemoSessions.timeline(elapsed: 7, now: now) {
            XCTAssertTrue(JumpPlanner.steps(for: record.host).isEmpty, record.project)
        }
    }
}
