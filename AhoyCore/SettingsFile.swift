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

    /// The file to read and write. A symlink whose target is missing (an evicted iCloud file, say)
    /// is refused rather than replaced, which would silently break the user's sync setup.
    private func target() throws -> URL {
        if let destination = try? FileManager.default.destinationOfSymbolicLink(atPath: url.path) {
            let resolved = URL(fileURLWithPath: destination, relativeTo: url.deletingLastPathComponent()).standardizedFileURL
            guard FileManager.default.fileExists(atPath: resolved.resolvingSymlinksInPath().path) else {
                throw CocoaError(.fileNoSuchFile, userInfo: [NSFilePathErrorKey: resolved.path])
            }
        }
        return url.resolvingSymlinksInPath()
    }

    public func read() throws -> [String: Any] {
        let target = try target()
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
        // The short suffix keeps two backups in the same second from colliding.
        let suffix = UUID().uuidString.prefix(4)
        let destination = folder.appendingPathComponent("settings.backup-\(formatter.string(from: now))-\(suffix).json")
        try FileManager.default.copyItem(at: try target(), to: destination)
        return destination
    }

    /// Reads, transforms and writes, starting over if another writer (Claude Code, say) changed the
    /// file in between, so its edit isn't lost.
    public func update(_ transform: ([String: Any]) throws -> [String: Any]) throws {
        for _ in 0..<3 {
            let before = try snapshot()
            let updated = try transform(try read())
            guard try snapshot() == before else { continue }
            try write(updated)
            return
        }
        throw CocoaError(.fileWriteUnknown)
    }

    private func snapshot() throws -> Data? {
        let target = try target()
        return FileManager.default.fileExists(atPath: target.path) ? try Data(contentsOf: target) : nil
    }

    public func write(_ settings: [String: Any]) throws {
        let data = try JSONSerialization.data(withJSONObject: settings,
                                              options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        let destination = try target()
        // The file can hold tokens; keep its permissions (0600 for a new file) instead of the umask default.
        let mode = (try? FileManager.default.attributesOfItem(atPath: destination.path))?[.posixPermissions] as? NSNumber ?? 0o600
        // Someone who has never run Claude Code has no ~/.claude yet.
        try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
        let temp = destination.deletingLastPathComponent().appendingPathComponent(".settings.\(UUID().uuidString).tmp")
        try data.write(to: temp)
        try FileManager.default.setAttributes([.posixPermissions: mode], ofItemAtPath: temp.path)
        guard rename(temp.path, destination.path) == 0 else {
            try? FileManager.default.removeItem(at: temp)
            throw CocoaError(.fileWriteUnknown)
        }
    }
}
