import XCTest
import AhoyCore

final class SessionTitlesTests: XCTestCase {
    private var dir: URL!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("ahoy-titles-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: dir)
    }

    private func write(_ text: String, to name: String) throws -> String {
        let url = dir.appendingPathComponent(name)
        try Data(text.utf8).write(to: url)
        return url.path
    }

    func testDesktopTitleFromTheAppsSessionFile() throws {
        let nested = dir.appendingPathComponent("account/org")
        try FileManager.default.createDirectory(at: nested, withIntermediateDirectories: true)
        try Data(#"{"sessionId":"local_abc","title":"Build out the Lampkeep app","titleSource":"auto"}"#.utf8)
            .write(to: nested.appendingPathComponent("local_abc.json"))
        XCTAssertEqual(SessionTitles.desktopTitle(sessionId: "local_abc", under: dir), "Build out the Lampkeep app")
    }

    func testDesktopTitleMissingOrEmptyIsNil() throws {
        let nested = dir.appendingPathComponent("account/org")
        try FileManager.default.createDirectory(at: nested, withIntermediateDirectories: true)
        try Data(#"{"sessionId":"local_empty","title":"  "}"#.utf8).write(to: nested.appendingPathComponent("local_empty.json"))
        XCTAssertNil(SessionTitles.desktopTitle(sessionId: "local_empty", under: dir))
        XCTAssertNil(SessionTitles.desktopTitle(sessionId: "local_missing", under: dir))
    }

    func testDesktopTitleRejectsPathLikeIds() {
        XCTAssertNil(SessionTitles.desktopTitle(sessionId: "../../etc/passwd", under: dir))
    }

    func testCustomTitleBeatsAITitleAndLatestWins() throws {
        let path = try write("""
        {"type":"ai-title","aiTitle":"HTTP headers"}
        {"type":"user","message":"hi"}
        {"type":"custom-title","customTitle":"first name"}
        {"type":"custom-title","customTitle":"renamed"}
        {"type":"ai-title","aiTitle":"later ai"}

        """, to: "t.jsonl")
        let result = SessionTitles.scanTranscript(path, from: 0, into: TranscriptTitles())
        XCTAssertEqual(result.titles, TranscriptTitles(custom: "renamed", ai: "later ai"))
        XCTAssertEqual(result.titles.best, "renamed")
    }

    func testScanIsIncrementalAndSkipsAPartialLine() throws {
        let path = try write(#"{"type":"ai-title","aiTitle":"one"}"# + "\n" + #"{"type":"custom-title","custom"#, to: "t.jsonl")
        let first = SessionTitles.scanTranscript(path, from: 0, into: TranscriptTitles())
        XCTAssertEqual(first.titles, TranscriptTitles(custom: nil, ai: "one"))

        let handle = try XCTUnwrap(FileHandle(forWritingAtPath: path))
        handle.seekToEndOfFile()
        handle.write(Data((#"Title":"two"}"# + "\n").utf8))
        try handle.close()

        let second = SessionTitles.scanTranscript(path, from: first.endOffset, into: first.titles)
        XCTAssertEqual(second.titles.best, "two")
    }

    func testMissingTranscriptKeepsWhatItHad() {
        let result = SessionTitles.scanTranscript("/nope/x.jsonl", from: 7, into: TranscriptTitles(custom: nil, ai: "kept"))
        XCTAssertEqual(result.titles.best, "kept")
        XCTAssertEqual(result.endOffset, 7)
    }
}
