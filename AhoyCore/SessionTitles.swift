import Foundation

/// What Ahoy reads from the desktop app's own session file.
public struct DesktopSession: Equatable {
    public var title: String?
    public var isArchived: Bool
    public var lastFocusedAt: Date?

    public init(title: String?, isArchived: Bool, lastFocusedAt: Date? = nil) {
        self.title = title
        self.isArchived = isArchived
        self.lastFocusedAt = lastFocusedAt
    }

    public static func read(from url: URL) -> DesktopSession? {
        guard let data = try? Data(contentsOf: url),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return DesktopSession(title: SessionTitles.nonEmpty(object["title"] as? String),
                              isArchived: object["isArchived"] as? Bool ?? false,
                              lastFocusedAt: (object["lastFocusedAt"] as? Double).map { Date(timeIntervalSince1970: $0 / 1000) })
    }
}

public struct TranscriptTitles: Equatable {
    public var custom: String?
    public var ai: String?
    public var best: String? { custom ?? ai }

    public init(custom: String? = nil, ai: String? = nil) {
        self.custom = custom
        self.ai = ai
    }
}

/// Names a session the way Claude shows it: the desktop app's sidebar title, or the
/// transcript's `custom-title` (a rename) or `ai-title`.
public enum SessionTitles {
    /// The desktop app keeps one file per session at `<root>/<account>/<org>/<local id>.json`.
    public static func desktopSessionFile(sessionId: String, under root: URL) -> URL? {
        guard sessionId.range(of: #"^local_[A-Za-z0-9-]{1,64}$"#, options: .regularExpression) != nil else { return nil }
        let fm = FileManager.default
        for account in (try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? [] {
            for org in (try? fm.contentsOfDirectory(at: account, includingPropertiesForKeys: nil)) ?? [] {
                let file = org.appendingPathComponent("\(sessionId).json")
                if fm.fileExists(atPath: file.path) { return file }
            }
        }
        return nil
    }

    /// Reads complete lines from `offset` on. Only lines mentioning a title are parsed, so the
    /// first scan of a long transcript stays cheap.
    public static func scanTranscript(_ path: String, from offset: UInt64,
                                      into titles: TranscriptTitles) -> (titles: TranscriptTitles, endOffset: UInt64) {
        guard let handle = FileHandle(forReadingAtPath: path) else { return (titles, offset) }
        defer { try? handle.close() }
        guard (try? handle.seek(toOffset: offset)) != nil,
              let data = try? handle.readToEnd(), !data.isEmpty,
              let lastNewline = data.lastIndex(of: UInt8(ascii: "\n")) else {
            return (titles, offset)
        }

        let complete = data[data.startIndex...lastNewline]
        var result = titles
        let marker = Data("Title\"".utf8)
        for line in complete.split(separator: UInt8(ascii: "\n")) where line.range(of: marker) != nil {
            guard let object = try? JSONSerialization.jsonObject(with: Data(line)) as? [String: Any] else { continue }
            switch object["type"] as? String {
            case "custom-title": result.custom = nonEmpty(object["customTitle"] as? String) ?? result.custom
            case "ai-title": result.ai = nonEmpty(object["aiTitle"] as? String) ?? result.ai
            default: break
            }
        }
        return (result, offset + UInt64(complete.count))
    }

    static func nonEmpty(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return trimmed
    }
}
