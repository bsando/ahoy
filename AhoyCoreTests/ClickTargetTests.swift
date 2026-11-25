import XCTest
import AhoyCore

final class ClickTargetTests: XCTestCase {
    private func record(_ id: String) -> SessionRecord {
        SessionRecord(sessionId: id, state: .blocked, detail: nil, project: "p", cwd: "/p",
                      transcriptPath: "/t", since: Date(timeIntervalSince1970: 0), host: HostInfo())
    }

    func testLongestWaiting() {
        XCTAssertEqual(ClickTarget.pick(blocked: [record("old"), record("new")], done: [], opens: .longestWaiting)?.sessionId, "old")
    }

    func testMostRecent() {
        XCTAssertEqual(ClickTarget.pick(blocked: [record("old"), record("new")], done: [], opens: .mostRecent)?.sessionId, "new")
    }

    func testDoneFallsBackToTheNewest() {
        for opens in ClickOpens.allCases {
            XCTAssertEqual(ClickTarget.pick(blocked: [], done: [record("d1"), record("d2")], opens: opens)?.sessionId, "d2")
        }
    }

    func testNothing() {
        XCTAssertNil(ClickTarget.pick(blocked: [], done: [], opens: .longestWaiting))
    }
}
