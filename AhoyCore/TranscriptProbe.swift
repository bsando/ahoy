import Foundation

/// Detects that a blocked session has moved on. Every way out of a prompt (approve, deny,
/// Esc, an answered question) appends a `user` line, and Esc fires no hook at all.
/// Only `type` and `timestamp` are read; this never decides that a session is blocked.
public struct TranscriptProbe {
    public static func userLine(after since: Date, in path: String, fromOffset offset: UInt64) -> (found: Bool, endOffset: UInt64) {
        guard let handle = FileHandle(forReadingAtPath: path) else { return (false, offset) }
        defer { try? handle.close() }
        guard (try? handle.seek(toOffset: offset)) != nil,
              let data = try? handle.readToEnd(), !data.isEmpty,
              let lastNewline = data.lastIndex(of: UInt8(ascii: "\n")) else {
            return (false, offset)
        }

        let complete = data[data.startIndex...lastNewline]
        let endOffset = offset + UInt64(complete.count)
        for line in complete.split(separator: UInt8(ascii: "\n")) {
            guard let object = try? JSONSerialization.jsonObject(with: Data(line)) as? [String: Any],
                  object["type"] as? String == "user",
                  let stamp = object["timestamp"] as? String,
                  let date = ISO8601.parse(stamp), date > since else { continue }
            return (true, endOffset)
        }
        return (false, endOffset)
    }
}
