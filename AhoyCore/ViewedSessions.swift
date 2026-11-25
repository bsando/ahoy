import Foundation

/// The front app and what it has selected, gathered by the app each check.
public struct FrontSelection: Equatable {
    public var bundleId: String?
    /// The desktop app's `local_…` id with the newest `lastFocusedAt`.
    public var desktopSessionId: String?
    public var terminalTTY: String?
    /// iTerm2's AppleScript `unique id`: the UUID part of `ITERM_SESSION_ID`.
    public var itermSessionId: String?

    public init(bundleId: String?, desktopSessionId: String? = nil, terminalTTY: String? = nil, itermSessionId: String? = nil) {
        self.bundleId = bundleId
        self.desktopSessionId = desktopSessionId
        self.terminalTTY = terminalTTY
        self.itermSessionId = itermSessionId
    }
}

/// Which sessions are on screen. Anything uncertain counts as not viewed, so it's still flagged.
public enum ViewedSessions {
    public static let claude = "com.anthropic.claudefordesktop"
    public static let terminal = "com.apple.Terminal"
    public static let iterm = "com.googlecode.iterm2"
    public static let vsCode = "com.microsoft.VSCode"
    public static let watchedApps: Set<String> = [claude, terminal, iterm, vsCode]

    public static func ids(in records: [SessionRecord], front: FrontSelection, vsCodeCounts: Bool) -> Set<String> {
        Set(records.filter { viewed($0.host, front: front, vsCodeCounts: vsCodeCounts) }.map(\.sessionId))
    }

    private static func viewed(_ host: HostInfo, front: FrontSelection, vsCodeCounts: Bool) -> Bool {
        // Ahoy can't tell which tmux pane is visible.
        guard host.tmuxPane == nil else { return false }
        switch front.bundleId {
        case claude:
            return front.desktopSessionId != nil && host.hostSessionId == front.desktopSessionId
        case terminal:
            return front.terminalTTY != nil && host.tty == front.terminalTTY
        case iterm:
            guard let id = front.itermSessionId, let full = host.itermSessionId else { return false }
            // `unique id` in AppleScript is the part after the colon in `ITERM_SESSION_ID`.
            return full.split(separator: ":").last.map(String.init) == id
        case vsCode:
            return vsCodeCounts && host.bundleId == vsCode
        default:
            return false
        }
    }

    public static func flagged(_ records: [SessionRecord], viewed: Set<String>) -> [SessionRecord] {
        records.filter { !viewed.contains($0.sessionId) }
    }

    /// A done session counts as seen only if a check that started after it finished still found it
    /// on screen; an older result may predate looking away.
    public static func marksSeen(_ record: SessionRecord, viewed: Set<String>, checkedAt: Date) -> Bool {
        record.state == .done && viewed.contains(record.sessionId) && checkedAt > record.since
    }

    public static func newestFocused(_ focus: [String: Date]) -> String? {
        focus.max { $0.value < $1.value }?.key
    }
}
