import Foundation

/// Adds and removes Ahoy's entries in a Claude Code settings dictionary, leaving everything else alone.
public enum HookInstaller {
    public static let events: [String] = [
        "PermissionRequest", "Notification", "PostToolUse", "PermissionDenied", "Stop",
        "UserPromptSubmit", "SessionStart", "SessionEnd",
    ]
    private static let preToolUseMatcher = "AskUserQuestion"
    private static let marker = "ahoy-hook"

    public struct MalformedSettings: Error, LocalizedError {
        public let detail: String
        public var errorDescription: String? { "~/.claude/settings.json has an unexpected shape (\(detail)). Ahoy left it untouched." }
    }

    /// Hook paths under the user's home use `$HOME`, so the same entry works on another Mac
    /// with a different username when the settings file syncs between them.
    public static func hookPath(bundlePath: String, home: String) -> String {
        let suffix = "/Contents/MacOS/ahoy-hook"
        if bundlePath.hasPrefix(home + "/") {
            return "$HOME" + bundlePath.dropFirst(home.count) + suffix
        }
        return bundlePath + suffix
    }

    public enum Status: Equatable {
        case notInstalled, installed, stale(path: String)
    }

    /// Guarded so it's a no-op where Ahoy isn't installed: the global settings file
    /// may sync to another Mac (on some setups it's a symlink into iCloud).
    public static func command(hookPath: String) -> String {
        "f=\"\(hookPath)\"; [ -x \"$f\" ] && \"$f\" || true"
    }

    /// Throws instead of overwriting anything it can't parse, so a user's hooks are never lost.
    public static func install(into settings: [String: Any], hookPath: String) throws -> [String: Any] {
        if let existing = settings["hooks"] {
            guard let hooks = existing as? [String: Any] else { throw MalformedSettings(detail: "\"hooks\" isn't an object") }
            for event in events + ["PreToolUse"] {
                if let value = hooks[event], !(value is [[String: Any]]) {
                    throw MalformedSettings(detail: "\"\(event)\" isn't a list of hook groups")
                }
            }
        }
        var result = uninstall(from: settings)
        var hooks = result["hooks"] as? [String: Any] ?? [:]
        let entry: [String: Any] = ["type": "command", "command": command(hookPath: hookPath)]
        for event in events {
            hooks[event] = groups(hooks[event]) + [["hooks": [entry]]]
        }
        hooks["PreToolUse"] = groups(hooks["PreToolUse"]) + [["matcher": preToolUseMatcher, "hooks": [entry]]]
        result["hooks"] = hooks
        return result
    }

    public static func uninstall(from settings: [String: Any]) -> [String: Any] {
        var result = settings
        guard var hooks = settings["hooks"] as? [String: Any] else { return result }
        for (event, value) in hooks {
            guard let eventGroups = value as? [[String: Any]] else { continue }
            let kept: [[String: Any]] = eventGroups.compactMap { group in
                guard let entries = group["hooks"] as? [[String: Any]] else { return group }
                let remaining = entries.filter { !isAhoy($0) }
                if remaining.count == entries.count { return group }
                if remaining.isEmpty { return nil }
                var trimmed = group
                trimmed["hooks"] = remaining
                return trimmed
            }
            hooks[event] = kept.isEmpty ? nil : kept
        }
        result["hooks"] = hooks.isEmpty ? nil : hooks
        return result
    }

    public static func status(of settings: [String: Any], hookPath: String) -> Status {
        let hooks = settings["hooks"] as? [String: Any] ?? [:]
        let ahoyCommands = hooks.values
            .flatMap { groups($0) }
            .flatMap { $0["hooks"] as? [[String: Any]] ?? [] }
            .filter(isAhoy)
            .compactMap { $0["command"] as? String }
        guard let first = ahoyCommands.first else { return .notInstalled }
        let expected = command(hookPath: hookPath)
        if ahoyCommands.allSatisfy({ $0 == expected }) { return .installed }
        return .stale(path: path(in: ahoyCommands.first { $0 != expected } ?? first))
    }

    private static func groups(_ value: Any?) -> [[String: Any]] {
        value as? [[String: Any]] ?? []
    }

    private static func isAhoy(_ entry: [String: Any]) -> Bool {
        (entry["command"] as? String)?.contains(marker) == true
    }

    private static func path(in command: String) -> String {
        guard let start = command.range(of: "f=\""),
              let end = command.range(of: "\"", range: start.upperBound..<command.endIndex) else { return command }
        return String(command[start.upperBound..<end.lowerBound])
    }
}
