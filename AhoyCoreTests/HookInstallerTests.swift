import XCTest
import AhoyCore

final class HookInstallerTests: XCTestCase {
    private let hookPath = "/Applications/Ahoy.app/Contents/MacOS/ahoy-hook"

    private func json(_ object: [String: Any]) -> Data {
        try! JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
    }

    private let foreign: [String: Any] = [
        "theme": "light",
        "hooks": ["PostToolUse": [["hooks": [["type": "command", "command": "echo mine"]]]]],
    ]

    private func commands(_ settings: [String: Any], _ event: String) -> [String] {
        let groups = (settings["hooks"] as? [String: Any])?[event] as? [[String: Any]] ?? []
        return groups.flatMap { ($0["hooks"] as? [[String: Any]] ?? []).compactMap { $0["command"] as? String } }
    }

    func testInstallAddsAllEvents() {
        let installed = try! HookInstaller.install(into: [:], hookPath: hookPath)
        let hooks = installed["hooks"] as? [String: Any]
        XCTAssertEqual(hooks?.count, 9)
        let preToolUse = hooks?["PreToolUse"] as? [[String: Any]]
        XCTAssertEqual(preToolUse?.first?["matcher"] as? String, "AskUserQuestion")
    }

    func testCommandIsGuarded() {
        XCTAssertEqual(HookInstaller.command(hookPath: hookPath),
                       "f=\"/Applications/Ahoy.app/Contents/MacOS/ahoy-hook\"; [ -x \"$f\" ] && \"$f\" || true")
    }

    func testInstallPreservesForeignHooks() {
        let installed = try! HookInstaller.install(into: foreign, hookPath: hookPath)
        XCTAssertEqual(commands(installed, "PostToolUse"), ["echo mine", HookInstaller.command(hookPath: hookPath)])
        XCTAssertEqual(installed["theme"] as? String, "light")
    }

    func testInstallIsIdempotent() {
        let once = try! HookInstaller.install(into: foreign, hookPath: hookPath)
        XCTAssertEqual(json(try! HookInstaller.install(into: once, hookPath: hookPath)), json(once))
    }

    func testUninstallRemovesOnlyAhoy() {
        let installed = try! HookInstaller.install(into: foreign, hookPath: hookPath)
        XCTAssertEqual(json(HookInstaller.uninstall(from: installed)), json(foreign))
    }

    func testUninstallDropsEmptyHooksKey() {
        let installed = try! HookInstaller.install(into: [:], hookPath: hookPath)
        XCTAssertNil(HookInstaller.uninstall(from: installed)["hooks"])
    }

    func testStatusDetectsStalePath() {
        let installed = try! HookInstaller.install(into: [:], hookPath: "/old/ahoy-hook")
        XCTAssertEqual(HookInstaller.status(of: installed, hookPath: "/new/ahoy-hook"), .stale(path: "/old/ahoy-hook"))
        XCTAssertEqual(HookInstaller.status(of: installed, hookPath: "/old/ahoy-hook"), .installed)
        XCTAssertEqual(HookInstaller.status(of: foreign, hookPath: "/old/ahoy-hook"), .notInstalled)
    }

    func testWriteThroughSymlinkKeepsLink() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ahoy-settings-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let target = dir.appendingPathComponent("target.json")
        let link = dir.appendingPathComponent("link.json")
        try Data("{\"theme\":\"light\"}".utf8).write(to: target)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)

        try SettingsFile(url: link).write(["theme": "dark"])

        let attributes = try FileManager.default.attributesOfItem(atPath: link.path)
        XCTAssertEqual(attributes[.type] as? FileAttributeType, .typeSymbolicLink)
        let written = try JSONSerialization.jsonObject(with: Data(contentsOf: target)) as? [String: Any]
        XCTAssertEqual(written?["theme"] as? String, "dark")
    }

    func testReadMissingFileIsEmpty() throws {
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent("nope-\(UUID().uuidString).json")
        XCTAssertTrue(try SettingsFile(url: missing).read().isEmpty)
    }

    func testInstallRefusesMalformedHooks() {
        XCTAssertThrowsError(try HookInstaller.install(into: ["hooks": "nope"], hookPath: hookPath))
    }

    func testInstallRefusesMalformedEventValue() {
        let odd: [String: Any] = ["hooks": ["PostToolUse": ["just a string", ["hooks": []]]]]
        XCTAssertThrowsError(try HookInstaller.install(into: odd, hookPath: hookPath))
    }

    func testPortableHookPathUnderHome() {
        XCTAssertEqual(HookInstaller.hookPath(bundlePath: "/Users/me/Applications/Ahoy.app", home: "/Users/me"),
                       "$HOME/Applications/Ahoy.app/Contents/MacOS/ahoy-hook")
        XCTAssertEqual(HookInstaller.hookPath(bundlePath: "/Applications/Ahoy.app", home: "/Users/me"),
                       "/Applications/Ahoy.app/Contents/MacOS/ahoy-hook")
    }

    func testWritePreservesPermissions() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("ahoy-perm-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: file) }
        try Data("{}".utf8).write(to: file)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
        try SettingsFile(url: file).write(["theme": "dark"])
        let mode = try FileManager.default.attributesOfItem(atPath: file.path)[.posixPermissions] as? NSNumber
        XCTAssertEqual(mode?.intValue, 0o600)
    }

    func testDanglingSymlinkIsRefused() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ahoy-dangle-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let link = dir.appendingPathComponent("link.json")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: dir.appendingPathComponent("missing.json"))
        XCTAssertThrowsError(try SettingsFile(url: link).read())
        XCTAssertThrowsError(try SettingsFile(url: link).write(["theme": "dark"]))
        let attributes = try FileManager.default.attributesOfItem(atPath: link.path)
        XCTAssertEqual(attributes[.type] as? FileAttributeType, .typeSymbolicLink)
    }

    func testBackupTwiceInOneSecondKeepsBoth() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ahoy-backup-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let settings = dir.appendingPathComponent("settings.json")
        try Data("{}".utf8).write(to: settings)
        let now = Date()
        let first = try SettingsFile(url: settings).backup(to: dir, now: now)
        let second = try SettingsFile(url: settings).backup(to: dir, now: now)
        XCTAssertNotEqual(first, second)
    }

    func testUpdateKeepsAConcurrentEdit() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("ahoy-race-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: file) }
        try Data(#"{"theme":"light"}"#.utf8).write(to: file)
        var calls = 0
        try SettingsFile(url: file).update { settings in
            calls += 1
            if calls == 1 {
                // Another writer lands between Ahoy's read and its write.
                try Data(#"{"theme":"light","model":"opus"}"#.utf8).write(to: file)
            }
            var updated = settings
            updated["ahoy"] = true
            return updated
        }
        let written = try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any]
        XCTAssertEqual(written?["model"] as? String, "opus")
        XCTAssertEqual(written?["ahoy"] as? Bool, true)
        XCTAssertEqual(calls, 2)
    }
}
