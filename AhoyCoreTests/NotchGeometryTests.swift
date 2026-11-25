import XCTest
import AhoyCore

final class NotchGeometryTests: XCTestCase {
    private let screen = CGRect(x: 0, y: 0, width: 1710, height: 1112)
    private let left = CGRect(x: 0, y: 1074, width: 751, height: 38)
    private let right = CGRect(x: 960, y: 1074, width: 750, height: 38)
    private var geometry: NotchGeometry {
        NotchGeometry(screenFrame: screen, safeAreaTop: 38, auxiliaryLeft: left, auxiliaryRight: right)!
    }
    private let blocked = PillState.blocked(title: "x", detail: nil, others: 0)

    private func record(_ id: String, detail: String? = nil, since: TimeInterval) -> SessionRecord {
        SessionRecord(sessionId: id, state: .blocked, detail: detail, project: "p-\(id)", cwd: "/x",
                      transcriptPath: "/x.jsonl", since: Date(timeIntervalSince1970: since), host: HostInfo())
    }

    func testNotchFromAuxiliaryAreas() {
        XCTAssertEqual(geometry.notch, CGRect(x: 751, y: 1074, width: 209, height: 38))
    }

    func testNoAuxiliaryAreasMeansNoNotch() {
        XCTAssertNil(NotchGeometry(screenFrame: screen, safeAreaTop: 38, auxiliaryLeft: nil, auxiliaryRight: right))
        XCTAssertNil(NotchGeometry(screenFrame: screen, safeAreaTop: 0, auxiliaryLeft: left, auxiliaryRight: right))
    }

    func testQuietIsExactlyTheNotch() {
        XCTAssertEqual(geometry.collapsedSize(for: .quiet), CGSize(width: 209, height: 38))
    }

    func testDoneAndBlockedWings() {
        XCTAssertEqual(geometry.collapsedSize(for: .done), CGSize(width: 269, height: 38))
        XCTAssertEqual(geometry.collapsedSize(for: blocked), CGSize(width: 449, height: 38))
    }

    func testExpandedWidthHasAFloor() {
        XCTAssertEqual(geometry.expandedWidth(for: .done), 420)
        XCTAssertEqual(geometry.expandedWidth(for: blocked), 449)
    }

    func testFrameIsTopCentered() {
        XCTAssertEqual(geometry.frame(size: CGSize(width: 449, height: 38)),
                       CGRect(x: 631, y: 1074, width: 449, height: 38))
    }

    func testBlockedWinsAndCountsOthers() {
        let a = record("a", detail: "Bash?", since: 1), b = record("b", since: 2), c = record("c", since: 3)
        XCTAssertEqual(PillState.from(blocked: [a, b], done: [c]),
                       .blocked(title: "p-a", detail: "Bash?", others: 1))
    }

    func testDoneWhenNothingBlocked() {
        XCTAssertEqual(PillState.from(blocked: [], done: [record("c", since: 3)]), .done)
    }

    func testQuietWhenNothing() {
        XCTAssertEqual(PillState.from(blocked: [], done: []), .quiet)
    }

    func testNotchOnAScreenLeftOfTheMainDisplay() {
        let offset = CGRect(x: -1710, y: 0, width: 1710, height: 1112)
        let geometry = NotchGeometry(screenFrame: offset, safeAreaTop: 38,
                                     auxiliaryLeft: CGRect(x: -1710, y: 1074, width: 751, height: 38),
                                     auxiliaryRight: CGRect(x: -750, y: 1074, width: 750, height: 38))
        XCTAssertEqual(geometry?.notch, CGRect(x: -959, y: 1074, width: 209, height: 38))
        let screenLocal = NotchGeometry(screenFrame: offset, safeAreaTop: 38, auxiliaryLeft: left, auxiliaryRight: right)
        XCTAssertEqual(screenLocal?.notch, CGRect(x: -959, y: 1074, width: 209, height: 38))
    }

    func testBlockedPillUsesTheSessionTitle() {
        let a = record("a", detail: "Bash?", since: 1)
        XCTAssertEqual(PillState.from(blocked: [a], done: [], title: { "Title of \($0.sessionId)" }),
                       .blocked(title: "Title of a", detail: "Bash?", others: 0))
    }

    private let external = CGRect(x: 1710, y: 0, width: 2560, height: 1440)

    func testBubbleQuietCapsule() {
        let g = NotchGeometry(bubbleOn: external)
        XCTAssertEqual(g.kind, .bubble)
        XCTAssertEqual(g.notch, CGRect(x: 1710 + 1250, y: 1440 - 3 - 18, width: 60, height: 18))
    }

    func testBubbleWidths() {
        let g = NotchGeometry(bubbleOn: external)
        XCTAssertEqual(g.collapsedSize(for: .done), CGSize(width: 60, height: 18))
        XCTAssertEqual(g.collapsedSize(for: blocked), CGSize(width: 240, height: 18))
        XCTAssertEqual(g.collapsedSize(for: .busy(dots: [.working])), CGSize(width: 60, height: 18))
        XCTAssertEqual(g.expandedWidth(for: blocked), 420)
    }

    func testBubbleFrameSitsBelowTheTop() {
        let g = NotchGeometry(bubbleOn: external)
        XCTAssertEqual(g.frame(size: CGSize(width: 240, height: 18)),
                       CGRect(x: 1710 + 1160, y: 1440 - 3 - 18, width: 240, height: 18))
    }

    func testNotchBusyWing() {
        XCTAssertEqual(geometry.kind, .notch)
        XCTAssertEqual(geometry.collapsedSize(for: .busy(dots: [.working])), CGSize(width: 209 + 108, height: 38))
    }

    func testBusyDotsCapAtFourWorkingFirst() {
        let w = (1...3).map { record("w\($0)", since: Double($0)) }
        let i = (1...3).map { record("i\($0)", since: Double($0)) }
        XCTAssertEqual(PillState.from(blocked: [], done: [], working: w, idle: i, showDots: true),
                       .busy(dots: [.working, .working, .working, .idle]))
    }

    func testDotsOffStaysQuiet() {
        XCTAssertEqual(PillState.from(blocked: [], done: [], working: [record("w", since: 1)], idle: [], showDots: false), .quiet)
    }

    func testDoneBeatsDots() {
        XCTAssertEqual(PillState.from(blocked: [], done: [record("d", since: 1)], working: [record("w", since: 1)],
                                      idle: [], showDots: true), .done)
    }

    func testPillNamesTheSessionAClickOpens() {
        let old = record("old", since: 1), new = record("new", since: 2)
        XCTAssertEqual(PillState.from(blocked: [old, new], done: [], opens: .mostRecent),
                       .blocked(title: "p-new", detail: nil, others: 1))
        XCTAssertEqual(PillState.from(blocked: [old, new], done: []),
                       .blocked(title: "p-old", detail: nil, others: 1))
    }
}
