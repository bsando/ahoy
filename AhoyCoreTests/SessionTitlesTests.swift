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

    private func desktopFile(_ id: String, _ json: String) throws -> URL {
        let nested = dir.appendingPathComponent("account/org")
        try FileManager.default.createDirectory(at: nested, withIntermediateDirectories: true)
        let url = nested.appendingPathComponent("\(id).json")
        try Data(json.utf8).write(to: url)
        return url
    }

    func testFindsTheAppsSessionFile() throws {
        let url = try desktopFile("local_abc", #"{"title":"x"}"#)
        XCTAssertEqual(SessionTitles.desktopSessionFile(sessionId: "local_abc", under: dir)?.standardizedFileURL,
                       url.standardizedFileURL)
        XCTAssertNil(SessionTitles.desktopSessionFile(sessionId: "local_missing", under: dir))
    }

    func testDesktopSessionFileRejectsPathLikeIds() {
        XCTAssertNil(SessionTitles.desktopSessionFile(sessionId: "../../etc/passwd", under: dir))
    }

    func testDesktopSessionReadsTitleAndArchived() throws {
        let url = try desktopFile("local_abc", #"{"title":"Build out the Lampkeep app","isArchived":true}"#)
        XCTAssertEqual(DesktopSession.read(from: url), DesktopSession(title: "Build out the Lampkeep app", isArchived: true))
    }

    func testDesktopSessionEmptyTitleIsNilAndArchivedDefaultsFalse() throws {
        let url = try desktopFile("local_empty", #"{"title":"  "}"#)
        XCTAssertEqual(DesktopSession.read(from: url), DesktopSession(title: nil, isArchived: false))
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
