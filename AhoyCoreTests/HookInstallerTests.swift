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
        let installed = HookInstaller.install(into: [:], hookPath: hookPath)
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
        let installed = HookInstaller.install(into: foreign, hookPath: hookPath)
        XCTAssertEqual(commands(installed, "PostToolUse"), ["echo mine", HookInstaller.command(hookPath: hookPath)])
        XCTAssertEqual(installed["theme"] as? String, "light")
    }

    func testInstallIsIdempotent() {
        let once = HookInstaller.install(into: foreign, hookPath: hookPath)
        XCTAssertEqual(json(HookInstaller.install(into: once, hookPath: hookPath)), json(once))
    }

    func testUninstallRemovesOnlyAhoy() {
        let installed = HookInstaller.install(into: foreign, hookPath: hookPath)
        XCTAssertEqual(json(HookInstaller.uninstall(from: installed)), json(foreign))
    }

    func testUninstallDropsEmptyHooksKey() {
        let installed = HookInstaller.install(into: [:], hookPath: hookPath)
        XCTAssertNil(HookInstaller.uninstall(from: installed)["hooks"])
    }

    func testStatusDetectsStalePath() {
        let installed = HookInstaller.install(into: [:], hookPath: "/old/ahoy-hook")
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
}
