import Foundation

/// Claude Code's global settings file. It may be a symlink (into iCloud on some setups),
/// so writes go to the resolved target and the link itself is left in place.
public struct SettingsFile {
    public static let defaultURL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".claude/settings.json")

    public let url: URL

    public init(url: URL = SettingsFile.defaultURL) {
        self.url = url
    }

    private var target: URL { url.resolvingSymlinksInPath() }

    public func read() throws -> [String: Any] {
        guard FileManager.default.fileExists(atPath: target.path) else { return [:] }
        let object = try JSONSerialization.jsonObject(with: Data(contentsOf: target))
        guard let settings = object as? [String: Any] else { throw CocoaError(.fileReadCorruptFile) }
        return settings
    }

    public func backup(to folder: URL, now: Date) throws -> URL {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let destination = folder.appendingPathComponent("settings.backup-\(formatter.string(from: now)).json")
        try FileManager.default.copyItem(at: target, to: destination)
        return destination
    }

    public func write(_ settings: [String: Any]) throws {
        let data = try JSONSerialization.data(withJSONObject: settings,
                                              options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        let destination = target
        let temp = destination.deletingLastPathComponent().appendingPathComponent(".settings.\(UUID().uuidString).tmp")
        try data.write(to: temp)
        guard rename(temp.path, destination.path) == 0 else {
            try? FileManager.default.removeItem(at: temp)
            throw CocoaError(.fileWriteUnknown)
        }
    }
}
