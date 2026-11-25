import XCTest
import AhoyCore

final class ViewedSessionsTests: XCTestCase {
    private func record(_ id: String, _ host: HostInfo) -> SessionRecord {
        SessionRecord(sessionId: id, state: .blocked, detail: nil, project: "p", cwd: "/p",
                      transcriptPath: "/t", since: Date(timeIntervalSince1970: 0), host: host)
    }

    private func ids(_ records: [SessionRecord], _ front: FrontSelection, vsCode: Bool = false) -> Set<String> {
        ViewedSessions.ids(in: records, front: front, vsCodeCounts: vsCode)
    }

    func testDesktopFocusedSessionIsViewed() {
        let records = [record("a", HostInfo(hostSessionId: "local_a")), record("b", HostInfo(hostSessionId: "local_b"))]
        XCTAssertEqual(ids(records, FrontSelection(bundleId: ViewedSessions.claude, desktopSessionId: "local_a")), ["a"])
    }

    func testDesktopSessionNotViewedWhenClaudeIsBehind() {
        let records = [record("a", HostInfo(hostSessionId: "local_a"))]
        XCTAssertEqual(ids(records, FrontSelection(bundleId: ViewedSessions.terminal, desktopSessionId: "local_a")), [])
    }

    func testTerminalSelectedTabIsViewed() {
        let records = [record("a", HostInfo(tty: "/dev/ttys005")), record("b", HostInfo(tty: "/dev/ttys006"))]
        XCTAssertEqual(ids(records, FrontSelection(bundleId: ViewedSessions.terminal, terminalTTY: "/dev/ttys005")), ["a"])
    }

    func testTmuxIsNeverViewed() {
        let records = [record("a", HostInfo(tmuxPane: "%1", tty: "/dev/ttys005"))]
        XCTAssertEqual(ids(records, FrontSelection(bundleId: ViewedSessions.terminal, terminalTTY: "/dev/ttys005")), [])
    }

    func testITermMatchesTheUUIDPart() {
        let records = [record("a", HostInfo(itermSessionId: "w0t1p0:ABC-1")), record("b", HostInfo(itermSessionId: "w0t1p0:XYZ"))]
        XCTAssertEqual(ids(records, FrontSelection(bundleId: ViewedSessions.iterm, itermSessionId: "ABC-1")), ["a"])
    }

    func testVSCodeOnlyWhenTheSettingIsOn() {
        let records = [record("a", HostInfo(bundleId: ViewedSessions.vsCode))]
        let front = FrontSelection(bundleId: ViewedSessions.vsCode)
        XCTAssertEqual(ids(records, front, vsCode: false), [])
        XCTAssertEqual(ids(records, front, vsCode: true), ["a"])
    }

    func testNoSelectionMeansNothingViewed() {
        let records = [record("a", HostInfo(tty: "/dev/ttys005"))]
        XCTAssertEqual(ids(records, FrontSelection(bundleId: ViewedSessions.terminal, terminalTTY: nil)), [])
    }

    func testNewestFocused() {
        let t0 = Date(timeIntervalSince1970: 100)
        XCTAssertEqual(ViewedSessions.newestFocused(["local_a": t0, "local_b": t0 + 5]), "local_b")
        XCTAssertNil(ViewedSessions.newestFocused([:]))
    }

    func testDesktopSessionReadsLastFocusedAt() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("ahoy-desktop-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try #"{"title":"x","isArchived":false,"lastFocusedAt":1795636820225}"#.write(to: url, atomically: true, encoding: .utf8)
        XCTAssertEqual(DesktopSession.read(from: url)?.lastFocusedAt, Date(timeIntervalSince1970: 1795636820.225))
    }

    func testFlaggedListsDropOnlyViewed() {
        let a = record("a", HostInfo()), b = record("b", HostInfo()), c = record("c", HostInfo())
        XCTAssertEqual(ViewedSessions.flagged([a, b, c], viewed: ["b"]), [a, c])
        XCTAssertEqual(ViewedSessions.flagged([a], viewed: []), [a])
    }

    func testDoneIsSeenOnlyByACheckThatStartedAfterItFinished() {
        var done = record("a", HostInfo())
        done.state = .done
        done.since = Date(timeIntervalSince1970: 100)
        XCTAssertTrue(ViewedSessions.marksSeen(done, viewed: ["a"], checkedAt: Date(timeIntervalSince1970: 101)))
        XCTAssertFalse(ViewedSessions.marksSeen(done, viewed: ["a"], checkedAt: Date(timeIntervalSince1970: 99)))
        XCTAssertFalse(ViewedSessions.marksSeen(done, viewed: ["b"], checkedAt: Date(timeIntervalSince1970: 101)))
        var blocked = done
        blocked.state = .blocked
        XCTAssertFalse(ViewedSessions.marksSeen(blocked, viewed: ["a"], checkedAt: Date(timeIntervalSince1970: 101)))
    }
}
