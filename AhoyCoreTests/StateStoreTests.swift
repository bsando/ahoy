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
}
