import Foundation

public enum JumpStep: Equatable {
    case openURL(String)
    /// `tool` is a bare name such as "tmux"; the app resolves its path, since GUI apps don't get the shell PATH.
    case run(tool: String, arguments: [String])
    case activate(bundleId: String)
}

/// Turns where a session runs into the steps that bring it forward. Steps run in order, each best effort.
public enum JumpPlanner {
    public static func steps(for host: HostInfo) -> [JumpStep] {
        if host.entrypoint == "claude-desktop" {
            guard let id = host.hostSessionId, isDesktopSessionId(id) else {
                return [.openURL("claude://code/needs-input")]
            }
            // `continue` searches every session; `needs-input` only finds sessions waiting for you
            // and opens a new session for anything else.
            return [.openURL("claude://code/continue?session=\(id)")]
        }
        if let pane = host.tmuxPane {
            let socket = host.tmuxSocket.map { ["-S", $0] } ?? []
            var steps: [JumpStep] = [
                .run(tool: "tmux", arguments: socket + ["select-window", "-t", pane]),
                .run(tool: "tmux", arguments: socket + ["select-pane", "-t", pane]),
            ]
            if let bundleId = host.bundleId { steps.append(.activate(bundleId: bundleId)) }
            return steps
        }
        if let iterm = host.itermSessionId {
            // ITERM_SESSION_ID is "w0t1p0:<UUID>"; AppleScript's `unique id` is the UUID.
            let uuid = iterm.split(separator: ":", maxSplits: 1).last.map(String.init) ?? iterm
            return [osascript(iTermScript(uuid: uuid))]
        }
        if host.termProgram == "Apple_Terminal", let tty = host.tty {
            return [osascript(terminalScript(tty: tty))]
        }
        if let bundleId = host.bundleId {
            return [.activate(bundleId: bundleId)]
        }
        return []
    }

    public static func appleScriptLiteral(_ value: String) -> String {
        let escaped = value.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        return "\"\(escaped)\""
    }

    // The desktop app accepts only this shape, and checking it here means the URL needs no escaping.
    private static func isDesktopSessionId(_ id: String) -> Bool {
        id.range(of: #"^local_[A-Za-z0-9-]{1,64}$"#, options: .regularExpression) != nil
    }

    // Out of process, because NSAppleScript must run on the main thread and a script can wait on a
    // permission prompt. The script activates the app itself: on macOS 14 a background app's
    // NSRunningApplication.activate() request can be ignored, an Apple Event's can't.
    private static func osascript(_ source: String) -> JumpStep {
        .run(tool: "osascript", arguments: ["-e", source])
    }

    private static func iTermScript(uuid: String) -> String {
        """
        tell application id "com.googlecode.iterm2"
        	activate
        	repeat with w in windows
        		repeat with t in tabs of w
        			repeat with s in sessions of t
        				if unique id of s is \(appleScriptLiteral(uuid)) then
        					select w
        					tell t to select
        					tell s to select
        					return
        				end if
        			end repeat
        		end repeat
        	end repeat
        end tell
        """
    }

    private static func terminalScript(tty: String) -> String {
        """
        tell application id "com.apple.Terminal"
        	activate
        	repeat with w in windows
        		repeat with t in tabs of w
        			if tty of t is \(appleScriptLiteral(tty)) then
        				set selected of t to true
        				set index of w to 1
        				return
        			end if
        		end repeat
        	end repeat
        end tell
        """
    }
}
