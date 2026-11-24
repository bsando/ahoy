import XCTest
import AhoyCore

final class EventReducerTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1000)
    private let earlier = Date(timeIntervalSince1970: 900)
    private let host = HostInfo(entrypoint: "claude-desktop")

    private func ev(_ name: String, tool: String? = nil, note: String? = nil) -> HookEvent {
        HookEvent(sessionId: "s1", transcriptPath: "/t/s1.jsonl", cwd: "/Users/x/dev/botcrew",
                  hookEventName: name, toolName: tool, notificationType: note, message: nil)
    }

    private func record(_ state: SessionPhase, detail: String? = nil) -> SessionRecord {
        SessionRecord(sessionId: "s1", state: state, detail: detail, project: "botcrew",
                      cwd: "/Users/x/dev/botcrew", transcriptPath: "/t/s1.jsonl", since: earlier, host: host)
    }

    private func reduce(_ event: HookEvent, _ existing: SessionRecord? = nil) -> ReducerAction {
        EventReducer.reduce(event, existing: existing, host: host, now: t0)
    }

    private func written(_ action: ReducerAction, file: StaticString = #filePath, line: UInt = #line) -> SessionRecord? {
        guard case .write(let r) = action else { XCTFail("expected write, got \(action)", file: file, line: line); return nil }
        return r
    }

    func testPermissionRequestBlocksWithToolName() {
        let r = written(reduce(ev("PermissionRequest", tool: "Bash")))
        XCTAssertEqual(r?.state, .blocked)
        XCTAssertEqual(r?.detail, "Bash?")
        XCTAssertEqual(r?.project, "botcrew")
        XCTAssertEqual(r?.since, t0)
    }

    func testAskUserQuestionPermissionIsQuestion() {
        XCTAssertEqual(written(reduce(ev("PermissionRequest", tool: "AskUserQuestion")))?.detail, "question")
    }

    func testPreToolUseAskUserQuestionBlocks() {
        let r = written(reduce(ev("PreToolUse", tool: "AskUserQuestion")))
        XCTAssertEqual(r?.state, .blocked)
        XCTAssertEqual(r?.detail, "question")
    }

    func testNewPromptResetsSince() {
        XCTAssertEqual(written(reduce(ev("PermissionRequest", tool: "Bash"), record(.blocked, detail: "Bash?")))?.since, t0)
    }

    func testRepeatDoneKeepsOriginalSince() {
        XCTAssertEqual(written(reduce(ev("Stop"), record(.done)))?.since, earlier)
    }

    func testLateNotificationIgnoredWhenRecordExists() {
        XCTAssertEqual(reduce(ev("Notification", note: "permission_prompt"), record(.working)), .ignore)
    }

    func testNotificationBlocksUnknownSession() {
        let r = written(reduce(ev("Notification", note: "permission_prompt")))
        XCTAssertEqual(r?.state, .blocked)
        XCTAssertEqual(r?.detail, "permission")
    }

    func testStopIsDone() {
        let r = written(reduce(ev("Stop"), record(.working)))
        XCTAssertEqual(r?.state, .done)
        XCTAssertNil(r?.detail)
        XCTAssertEqual(r?.since, t0)
    }

    func testIdlePromptDoesNotResetDone() {
        XCTAssertEqual(reduce(ev("Notification", note: "idle_prompt"), record(.done)), .ignore)
    }

    func testPostToolUseClearsBlocked() {
        let r = written(reduce(ev("PostToolUse", tool: "Bash"), record(.blocked, detail: "Bash?")))
        XCTAssertEqual(r?.state, .working)
        XCTAssertNil(r?.detail)
        XCTAssertEqual(r?.since, t0)
    }

    func testPostToolUseWhileWorkingIsIgnored() {
        XCTAssertEqual(reduce(ev("PostToolUse", tool: "Read"), record(.working)), .ignore)
    }

    func testSessionEndDeletes() {
        XCTAssertEqual(reduce(ev("SessionEnd"), record(.working)), .delete(sessionId: "s1"))
    }

    func testUnknownEventIsIgnored() {
        XCTAssertEqual(reduce(ev("PreCompact")), .ignore)
    }

    func testDecodeGarbageReturnsNil() {
        XCTAssertNil(HookEvent.decode(Data("nope".utf8)))
        XCTAssertNil(HookEvent.decode(Data()))
    }

    func testDecodeRealPermissionRequest() {
        let json = #"{"session_id":"s1","transcript_path":"/t/s1.jsonl","cwd":"/x","hook_event_name":"PermissionRequest","tool_name":"Bash","tool_input":{"command":"curl -sI https://example.com"},"permission_mode":"default","prompt_id":"p1"}"#
        let event = HookEvent.decode(Data(json.utf8))
        XCTAssertEqual(event?.toolName, "Bash")
        XCTAssertEqual(event?.hookEventName, "PermissionRequest")
        XCTAssertEqual(event?.sessionId, "s1")
    }

    func testSessionStartIsIdle() {
        let r = written(reduce(ev("SessionStart")))
        XCTAssertEqual(r?.state, .idle)
    }

    func testPermissionRequestRecordsTheBlockedTool() {
        XCTAssertEqual(written(reduce(ev("PermissionRequest", tool: "Bash")))?.blockedTool, "Bash")
    }

    func testAnotherToolFinishingKeepsTheBlock() {
        var blocked = record(.blocked, detail: "Bash?")
        blocked.blockedTool = "Bash"
        XCTAssertEqual(reduce(ev("PostToolUse", tool: "Read"), blocked), .ignore)
        XCTAssertEqual(reduce(ev("PermissionDenied", tool: "Read"), blocked), .ignore)
    }

    func testTheBlockedToolFinishingClearsTheBlock() {
        var blocked = record(.blocked, detail: "Bash?")
        blocked.blockedTool = "Bash"
        XCTAssertEqual(written(reduce(ev("PostToolUse", tool: "Bash"), blocked))?.state, .working)
    }

    func testNewPromptClearsTheBlockWhateverTheTool() {
        var blocked = record(.blocked, detail: "Bash?")
        blocked.blockedTool = "Bash"
        XCTAssertEqual(written(reduce(ev("UserPromptSubmit"), blocked))?.state, .working)
    }

    func testIdlePromptDoesNotOverwriteBlocked() {
        XCTAssertEqual(reduce(ev("Notification", note: "idle_prompt"), record(.blocked, detail: "Bash?")), .ignore)
    }

    func testIdleSessionStartsWorkingOnAnyActivity() {
        XCTAssertEqual(written(reduce(ev("PostToolUse", tool: "Read"), record(.idle)))?.state, .working)
    }
}
