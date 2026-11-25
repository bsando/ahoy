import Foundation

/// Detects that a blocked session has moved on. Every way out of a prompt (approve, deny,
/// Esc, an answered question) appends a `user` line, and Esc fires no hook at all.
/// It also reports whether the latest such line is an interruption (a rejected prompt or Esc),
/// which ends the turn without any hook firing. This never decides that a session is blocked.
public struct TranscriptProbe {
    private static let interruptMarker = "[Request interrupted by user"

    public static func userLine(after since: Date, in path: String, fromOffset offset: UInt64)
        -> (found: Bool, interrupted: Bool, endOffset: UInt64) {
        guard let handle = FileHandle(forReadingAtPath: path) else { return (false, false, offset) }
        defer { try? handle.close() }
        guard (try? handle.seek(toOffset: offset)) != nil,
              let data = try? handle.readToEnd(), !data.isEmpty,
              let lastNewline = data.lastIndex(of: UInt8(ascii: "\n")) else {
            return (false, false, offset)
        }

        let complete = data[data.startIndex...lastNewline]
        let endOffset = offset + UInt64(complete.count)
        var found = false, interrupted = false
        for line in complete.split(separator: UInt8(ascii: "\n")) {
            guard let object = try? JSONSerialization.jsonObject(with: Data(line)) as? [String: Any],
                  object["type"] as? String == "user",
                  let stamp = object["timestamp"] as? String,
                  let date = ISO8601.parse(stamp), date > since else { continue }
            found = true
            interrupted = isInterrupt(object)
        }
        return (found, interrupted, endOffset)
    }

    private static func isInterrupt(_ object: [String: Any]) -> Bool {
        let content = (object["message"] as? [String: Any])?["content"]
        if let text = content as? String { return text.hasPrefix(interruptMarker) }
        let parts = content as? [[String: Any]] ?? []
        return parts.contains { ($0["text"] as? String)?.hasPrefix(interruptMarker) == true }
    }
}
