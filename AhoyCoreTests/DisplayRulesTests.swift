import XCTest
import AhoyCore

final class DisplayRulesTests: XCTestCase {
    private var file: URL!

    override func setUpWithError() throws {
        file = FileManager.default.temporaryDirectory.appendingPathComponent("ahoy-transcript-\(UUID().uuidString).jsonl")
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: file)
    }

    private func date(_ hms: String) -> Date {
        ISO8601DateFormatter().date(from: "2026-11-24T\(hms)Z")!
    }

    private func line(_ type: String, _ hms: String, content: String = "") -> String {
        #"{"type":"\#(type)","timestamp":"2026-11-24T\#(hms).123Z","message":{"content":"\#(content)"}}"#
    }

    private func writeTranscript(_ lines: [String], trailingNewline: Bool = true) throws {
        try (lines.joined(separator: "\n") + (trailingNewline ? "\n" : "")).write(to: file, atomically: true, encoding: .utf8)
    }

    // MARK: TranscriptProbe

    func testUserLineAfterSinceIsFound() throws {
        try writeTranscript([line("assistant", "10:00:01"), line("user", "10:00:05", content: "tool_result")])
        XCTAssertTrue(TranscriptProbe.userLine(after: date("10:00:02"), in: file.path, fromOffset: 0).found)
    }

    func testAssistantLineDoesNotCountAsMovedOn() throws {
        try writeTranscript([line("assistant", "10:00:05")])
        XCTAssertFalse(TranscriptProbe.userLine(after: date("10:00:02"), in: file.path, fromOffset: 0).found)
    }

    func testMetadataLinesIgnored() throws {
        try writeTranscript([#"{"type":"custom-title","title":"x"}"#, #"{"type":"atis-latch"}"#])
        XCTAssertFalse(TranscriptProbe.userLine(after: date("10:00:02"), in: file.path, fromOffset: 0).found)
    }

    func testPartialLastLineNotConsumed() throws {
        let complete = line("assistant", "10:00:01")
        try writeTranscript([complete, #"{"type":"user","timest"#], trailingNewline: false)
        let result = TranscriptProbe.userLine(after: date("10:00:00"), in: file.path, fromOffset: 0)
        XCTAssertFalse(result.found)
        XCTAssertEqual(result.endOffset, UInt64(complete.utf8.count + 1))
    }

    func testResumeFromOffsetSkipsOldLines() throws {
        let old = line("user", "10:00:05")
        try writeTranscript([old, line("assistant", "10:00:06")])
        let result = TranscriptProbe.userLine(after: date("10:00:02"), in: file.path, fromOffset: UInt64(old.utf8.count + 1))
        XCTAssertFalse(result.found)
    }

    func testInterruptLineIsReported() throws {
        let interrupt = #"{"type":"user","timestamp":"2026-11-24T10:00:06.000Z","message":{"content":[{"type":"text","text":"[Request interrupted by user for tool use]"}]}}"#
        try writeTranscript([line("user", "10:00:05", content: "rejected"), interrupt])
        let result = TranscriptProbe.userLine(after: date("10:00:02"), in: file.path, fromOffset: 0)
        XCTAssertTrue(result.found)
        XCTAssertTrue(result.interrupted)
    }

    func testUserLineAfterAnInterruptIsNotInterrupted() throws {
        try writeTranscript([line("user", "10:00:05", content: "[Request interrupted by user]"),
                             line("user", "10:00:07", content: "carry on")])
        XCTAssertFalse(TranscriptProbe.userLine(after: date("10:00:02"), in: file.path, fromOffset: 0).interrupted)
    }

    // MARK: DisplayRules

    private let now = Date(timeIntervalSince1970: 100_000)

    private func record(_ state: SessionPhase, since: Date) -> SessionRecord {
        SessionRecord(sessionId: "s1", state: state, detail: nil, project: "p", cwd: "/p",
                      transcriptPath: "/t", since: since, host: HostInfo())
    }

    func testBlockedMovedOnShowsWorking() {
        XCTAssertEqual(DisplayRules.phase(for: record(.blocked, since: now - 10), now: now,
                                          transcriptModified: now, movedOn: true, seen: false), .working)
    }

    func testBlockedWaitsIndefinitelyWithinTwelveHours() {
        XCTAssertEqual(DisplayRules.phase(for: record(.blocked, since: now - 11 * 3600), now: now,
                                          transcriptModified: now - 11 * 3600, movedOn: false, seen: false), .blocked)
    }

    func testBlockedAbandonedAfterTwelveHours() {
        XCTAssertNil(DisplayRules.phase(for: record(.blocked, since: now - 13 * 3600), now: now,
                                        transcriptModified: now - 13 * 3600, movedOn: false, seen: false))
    }

    func testDoneExpiresAfterThirtyMinutes() {
        XCTAssertEqual(DisplayRules.phase(for: record(.done, since: now - 31 * 60), now: now,
                                          transcriptModified: now - 31 * 60, movedOn: false, seen: false), .idle)
    }

    func testSeenDoneIsIdle() {
        XCTAssertEqual(DisplayRules.phase(for: record(.done, since: now - 60), now: now,
                                          transcriptModified: now - 60, movedOn: false, seen: true), .idle)
    }

    func testMissingTranscriptIsSwept() {
        XCTAssertTrue(DisplayRules.shouldSweep(transcriptModified: nil, now: now))
        XCTAssertNil(DisplayRules.phase(for: record(.done, since: now - 60), now: now,
                                        transcriptModified: nil, movedOn: false, seen: false))
    }

    func testQuietWorkingSessionIsIdle() {
        XCTAssertEqual(DisplayRules.phase(for: record(.working, since: now - 3600), now: now,
                                          transcriptModified: now - 11 * 60, movedOn: false, seen: false), .idle)
    }

    func testActiveWorkingSessionStaysWorking() {
        XCTAssertEqual(DisplayRules.phase(for: record(.working, since: now - 3600), now: now,
                                          transcriptModified: now - 60, movedOn: false, seen: false), .working)
    }

    func testBlockedThatMovedOnAndWentQuietIsIdle() {
        XCTAssertEqual(DisplayRules.phase(for: record(.blocked, since: now - 3600), now: now,
                                          transcriptModified: now - 11 * 60, movedOn: true, seen: false), .idle)
    }

    func testIdleRecordIsIdle() {
        XCTAssertEqual(DisplayRules.phase(for: record(.idle, since: now - 10), now: now,
                                          transcriptModified: now, movedOn: false, seen: false), .idle)
    }

    func testInterruptedBlockedSessionIsIdle() {
        XCTAssertEqual(DisplayRules.phase(for: record(.blocked, since: now - 10), now: now,
                                          transcriptModified: now, movedOn: true, interrupted: true, seen: false), .idle)
    }

    func testInterruptedWorkingSessionIsIdle() {
        XCTAssertEqual(DisplayRules.phase(for: record(.working, since: now - 10), now: now,
                                          transcriptModified: now, movedOn: true, interrupted: true, seen: false), .idle)
    }
}
