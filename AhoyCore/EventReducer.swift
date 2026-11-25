import Foundation

public enum ReducerAction: Equatable {
    case write(SessionRecord)
    case delete(sessionId: String)
    case ignore

    var record: SessionRecord? {
        if case .write(let record) = self { return record }
        return nil
    }
}

public enum EventReducer {
    private static let question = "question"
    private static let wrapUp = "mcp__ccd_turn__wrap_up"

    public static func reduce(_ event: HookEvent, existing: SessionRecord?, host: HostInfo, now: Date) -> ReducerAction {
        switch event.hookEventName {
        case "PermissionRequest":
            let detail = event.toolName == "AskUserQuestion" ? question : "\(event.toolName ?? "tool")?"
            return transition(event, existing, to: .blocked, detail: detail, host: host, now: now, blockedTool: event.toolName)

        case "PreToolUse" where event.toolName == "AskUserQuestion":
            return transition(event, existing, to: .blocked, detail: question, host: host, now: now, blockedTool: event.toolName)

        case "Notification":
            switch event.notificationType {
            case "elicitation_dialog":
                return transition(event, existing, to: .blocked, detail: question, host: host, now: now)
            // PermissionRequest always arrives first; the notification ~6s later can be stale
            // (the prompt may already be answered or dismissed), so it only covers unknown sessions.
            case "permission_prompt" where existing == nil:
                return transition(event, existing, to: .blocked, detail: "permission", host: host, now: now)
            case "idle_prompt" where existing?.state != .done && existing?.state != .blocked:
                return transition(event, existing, to: .done, detail: nil, host: host, now: now)
            default:
                return .ignore
            }

        // The desktop app's wrap-up tool can end a turn on a question with answer buttons.
        // The turn is still running here, so the question is held until Stop.
        case "PostToolUse" where event.toolName == wrapUp:
            var record = existing ?? transition(event, nil, to: .working, detail: nil, host: host, now: now).record!
            record.pendingQuestion = event.ask.flatMap { $0.isEmpty ? nil : $0 }
            return .write(record)

        case "Stop":
            if let pending = existing?.pendingQuestion {
                return transition(event, existing, to: .blocked, detail: pending, host: host, now: now, blockedTool: wrapUp)
            }
            return transition(event, existing, to: .done, detail: nil, host: host, now: now)

        case "PostToolUse", "PermissionDenied":
            if existing?.state == .working { return .ignore }
            // Subagents report under the parent session, so a parallel agent's tool finishing
            // must not clear another tool's prompt that is still waiting.
            if existing?.state == .blocked, let blockedTool = existing?.blockedTool,
               let tool = event.toolName, tool != blockedTool {
                return .ignore
            }
            return transition(event, existing, to: .working, detail: nil, host: host, now: now)

        case "UserPromptSubmit":
            if existing?.state == .working { return .ignore }
            return transition(event, existing, to: .working, detail: nil, host: host, now: now)

        case "SessionStart":
            return transition(event, existing, to: .idle, detail: nil, host: host, now: now)

        case "SessionEnd":
            return .delete(sessionId: event.sessionId)

        default:
            return .ignore
        }
    }

    private static func transition(_ event: HookEvent, _ existing: SessionRecord?, to state: SessionPhase,
                                   detail: String?, host: HostInfo, now: Date, blockedTool: String? = nil) -> ReducerAction {
        // Each prompt is a new block: keeping an older `since` would let a block that already
        // "moved on" in the app hide this new one. Only done keeps its original time.
        let since = (existing?.state == state && state != .blocked) ? existing!.since : now
        return .write(SessionRecord(
            sessionId: event.sessionId,
            state: state,
            detail: detail,
            project: URL(fileURLWithPath: event.cwd).lastPathComponent,
            cwd: event.cwd,
            transcriptPath: event.transcriptPath,
            since: since,
            host: host,
            blockedTool: blockedTool))
    }
}
