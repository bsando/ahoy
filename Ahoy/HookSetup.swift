import AppKit
import AhoyCore

enum HookSetup {
    static var hookPath: String {
        HookInstaller.hookPath(bundlePath: Bundle.main.bundlePath,
                               home: FileManager.default.homeDirectoryForCurrentUser.path)
    }

    /// A downloaded app can run from a temporary location, which would leave hooks pointing nowhere.
    static var isInApplications: Bool {
        let path = Bundle.main.bundlePath
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return path.hasPrefix("/Applications/") || path.hasPrefix(home + "/Applications/")
    }

    static func status() -> HookInstaller.Status {
        guard let settings = try? SettingsFile().read() else { return .notInstalled }
        return HookInstaller.status(of: settings, hookPath: hookPath)
    }

    static func install() {
        NSApp.activate(ignoringOtherApps: true)
        guard isInApplications else {
            alert("Move Ahoy to Applications first",
                  "Ahoy installs hooks that point at its own location, so it needs to live in /Applications or ~/Applications.")
            return
        }
        let confirm = NSAlert()
        confirm.messageText = "Add Ahoy's hooks to Claude Code?"
        confirm.informativeText = """
        Ahoy will add one entry to each of these events in ~/.claude/settings.json:
        \(HookInstaller.events.joined(separator: ", ")), and PreToolUse (AskUserQuestion only).

        Each runs:
        \(HookInstaller.command(hookPath: hookPath))

        Your other settings and hooks are left as they are, and the file is backed up first.
        """
        confirm.addButton(withTitle: "Install")
        confirm.addButton(withTitle: "Cancel")
        guard confirm.runModal() == .alertFirstButtonReturn else { return }

        do {
            let file = SettingsFile()
            let settings = try file.read()
            let updated = try HookInstaller.install(into: settings, hookPath: hookPath)
            if !settings.isEmpty {
                _ = try file.backup(to: StateStore.defaultDirectory.deletingLastPathComponent(), now: Date())
            }
            try file.write(updated)
            alert("Hooks installed", "New Claude Code sessions will start reporting to Ahoy.")
        } catch {
            alert("Couldn't install hooks", error.localizedDescription)
        }
    }

    static func uninstall() {
        do {
            let file = SettingsFile()
            try file.write(HookInstaller.uninstall(from: try file.read()))
        } catch {
            NSApp.activate(ignoringOtherApps: true)
            alert("Couldn't remove hooks", error.localizedDescription)
        }
    }

    private static func alert(_ title: String, _ text: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        alert.runModal()
    }
}
