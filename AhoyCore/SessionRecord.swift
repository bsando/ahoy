import Foundation

public enum SessionPhase: String, Codable {
    case blocked, done, working
    /// Waiting for a first prompt, or (display only) a done session that's been seen or expired,
    /// or a working session that has gone quiet.
    case idle
}

public struct HostInfo: Codable, Equatable {
    public var entrypoint: String?
    public var termProgram: String?
    public var itermSessionId: String?
    public var tmuxPane: String?
    public var tty: String?
    /// The desktop app's own id for the session (`local_…`), used to deep-link to it.
    public var hostSessionId: String?
    /// The app Claude Code was started from, as macOS reports it in `__CFBundleIdentifier`.
    public var bundleId: String?
    public var tmuxSocket: String?

    public init(entrypoint: String? = nil, termProgram: String? = nil, itermSessionId: String? = nil,
                tmuxPane: String? = nil, tty: String? = nil, hostSessionId: String? = nil,
                bundleId: String? = nil, tmuxSocket: String? = nil) {
        self.entrypoint = entrypoint
        self.termProgram = termProgram
        self.itermSessionId = itermSessionId
        self.tmuxPane = tmuxPane
        self.tty = tty
        self.hostSessionId = hostSessionId
        self.bundleId = bundleId
        self.tmuxSocket = tmuxSocket
    }
}

/// One session's state, as written to `<sessionId>.json` by the hook.
public struct SessionRecord: Codable, Equatable {
    public var sessionId: String
    public var state: SessionPhase
    public var detail: String?
    public var project: String
    public var cwd: String
    public var transcriptPath: String
    public var since: Date
    public var host: HostInfo
    /// The tool whose prompt blocked the session, so another tool finishing doesn't clear it.
    public var blockedTool: String?
    /// A question the current turn will end on; the session is blocked on it once the turn stops.
    public var pendingQuestion: String?

    public init(sessionId: String, state: SessionPhase, detail: String?, project: String, cwd: String,
                transcriptPath: String, since: Date, host: HostInfo, blockedTool: String? = nil) {
        self.sessionId = sessionId
        self.state = state
        self.detail = detail
        self.project = project
        self.cwd = cwd
        self.transcriptPath = transcriptPath
        self.since = since
        self.host = host
        self.blockedTool = blockedTool
    }
}
