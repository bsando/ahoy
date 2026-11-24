import XCTest
import AhoyCore

final class StateStoreTests: XCTestCase {
    private var dir: URL!
    private var store: StateStore!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("ahoy-tests-\(UUID().uuidString)")
        store = StateStore(directory: dir)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: dir)
    }

    private func record(_ id: String = "s1") -> SessionRecord {
        SessionRecord(sessionId: id, state: .blocked, detail: "Bash?", project: "demo", cwd: "/tmp/demo",
                      transcriptPath: "/tmp/x.jsonl", since: Date(timeIntervalSince1970: 1_700_000_000.123),
                      host: HostInfo(entrypoint: "claude-desktop"))
    }

    private func files() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: dir.path).sorted()
    }

    func testWriteThenLoadRoundTrips() throws {
        try store.write(record())
        let loaded = try XCTUnwrap(store.load("s1"))
        XCTAssertEqual(loaded.since.timeIntervalSince1970, record().since.timeIntervalSince1970, accuracy: 0.001)
        var normalized = loaded
        normalized.since = record().since
        XCTAssertEqual(normalized, record())
    }

    func testWriteLeavesNoTempFiles() throws {
        try store.write(record())
        XCTAssertEqual(try files(), ["s1.json"])
    }

    func testDeleteRemovesFile() throws {
        try store.write(record())
        store.delete("s1")
        XCTAssertNil(store.load("s1"))
    }

    func testApplyIgnoreWritesNothing() throws {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try store.apply(.ignore)
        XCTAssertEqual(try files(), [])
    }

    func testLoadAllSkipsTempAndCorruptFiles() throws {
        try store.write(record("s1"))
        try Data("{}".utf8).write(to: dir.appendingPathComponent(".s2.X.tmp"))
        try Data("{not json".utf8).write(to: dir.appendingPathComponent("s3.json"))
        XCTAssertEqual(store.loadAll().map(\.sessionId), ["s1"])
    }

    func testHostFromEnvironment() {
        let host = HostInfo.from(environment: ["CLAUDE_CODE_ENTRYPOINT": "claude-desktop", "TERM_PROGRAM": ""], tty: nil)
        XCTAssertEqual(host.entrypoint, "claude-desktop")
        XCTAssertNil(host.termProgram)
    }

    func testHostReadsDesktopIdBundleAndTmuxSocket() {
        let host = HostInfo.from(environment: [
            "CLAUDE_CODE_HOST_SESSION_ID": "local_1e99f77d-0220-40e5-96e9-da97e86c1ec0",
            "__CFBundleIdentifier": "com.googlecode.iterm2",
            "TMUX": "/private/tmp/tmux-501/default,1234,0",
        ], tty: nil)
        XCTAssertEqual(host.hostSessionId, "local_1e99f77d-0220-40e5-96e9-da97e86c1ec0")
        XCTAssertEqual(host.bundleId, "com.googlecode.iterm2")
        XCTAssertEqual(host.tmuxSocket, "/private/tmp/tmux-501/default")
    }

    func testOldRecordWithoutNewFieldsDecodes() throws {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let old = #"{"cwd":"/x","host":{"entrypoint":"claude-desktop"},"project":"x","sessionId":"old","since":"2026-11-23T10:00:00.000Z","state":"blocked","transcriptPath":"/x.jsonl"}"#
        try Data(old.utf8).write(to: dir.appendingPathComponent("old.json"))
        let loaded = try XCTUnwrap(store.load("old"))
        XCTAssertEqual(loaded.host.entrypoint, "claude-desktop")
        XCTAssertNil(loaded.host.hostSessionId)
    }

    func testTTYComesFromTheFirstAncestorThatHasOne() {
        // ahoy-hook (100) → detached sh (90, no tty) → claude (80, ttys006) → login shell (70)
        let table: [pid_t: (parent: pid_t, tty: String?)] = [
            90: (parent: 80, tty: nil), 80: (parent: 70, tty: "/dev/ttys006"), 70: (parent: 1, tty: "/dev/ttys006"),
        ]
        XCTAssertEqual(ancestorTTY(from: 90) { table[$0] }, "/dev/ttys006")
    }

    func testNoTTYAnywhereIsNil() {
        let table: [pid_t: (parent: pid_t, tty: String?)] = [90: (parent: 80, tty: nil), 80: (parent: 1, tty: nil), 1: (parent: 0, tty: nil)]
        XCTAssertNil(ancestorTTY(from: 90) { table[$0] })
    }

    func testAncestorWalkStopsOnALoop() {
        let table: [pid_t: (parent: pid_t, tty: String?)] = [90: (parent: 80, tty: nil), 80: (parent: 90, tty: nil)]
        XCTAssertNil(ancestorTTY(from: 90) { table[$0] })
    }
}
