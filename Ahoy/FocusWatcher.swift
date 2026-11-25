import AppKit
import AhoyCore

/// Tells `SessionMonitor` which sessions are on screen, so they aren't flagged.
/// Only runs while an app that hosts sessions is in front.
final class FocusWatcher {
    private let monitor: SessionMonitor
    private let queue = DispatchQueue(label: "com.redwoodfog.ahoy.focus", qos: .utility)
    private var timer: Timer?
    private var checking = false
    /// Desktop session file → (modification date, lastFocusedAt), so only changed files are re-read.
    private var focusCache: [URL: (modified: Date, focused: Date?)] = [:]

    private static let desktopSessions = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Claude/claude-code-sessions")

    init(monitor: SessionMonitor) {
        self.monitor = monitor
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification,
                                                          object: nil, queue: .main) { [weak self] _ in self?.frontChanged() }
        frontChanged()
    }

    private func frontChanged() {
        // The last app's answer no longer holds; flag everything until the new app has been asked.
        monitor.setViewed([], checkedAt: Date())
        let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        guard let front, ViewedSessions.watchedApps.contains(front), AhoySettings().ignoreViewed else {
            timer?.invalidate()
            timer = nil
            return
        }
        if timer == nil {
            timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in self?.check() }
        }
        check()
    }

    private func check() {
        guard AhoySettings().ignoreViewed else {
            monitor.setViewed([], checkedAt: Date())
            return
        }
        guard !checking, let bundleId = NSWorkspace.shared.frontmostApplication?.bundleIdentifier else { return }
        checking = true
        let started = Date()
        let desktopFiles = bundleId == ViewedSessions.claude ? desktopFocus() : [:]
        queue.async { [weak self] in
            var front = FrontSelection(bundleId: bundleId, desktopSessionId: ViewedSessions.newestFocused(desktopFiles))
            switch bundleId {
            case ViewedSessions.terminal:
                front.terminalTTY = Self.osascript(#"tell application "Terminal" to tty of selected tab of front window"#)
            case ViewedSessions.iterm:
                front.itermSessionId = Self.osascript(#"tell application "iTerm2" to unique id of current session of current window"#)
            default:
                break
            }
            DispatchQueue.main.async {
                guard let self else { return }
                self.checking = false
                // The front app may have changed while the script ran; that change runs its own check.
                guard NSWorkspace.shared.frontmostApplication?.bundleIdentifier == bundleId else { return }
                let records = self.monitor.blocked + self.monitor.done + self.monitor.working + self.monitor.idle
                self.monitor.setViewed(ViewedSessions.ids(in: records, front: front,
                                                          vsCodeCounts: AhoySettings().vsCodeInFrontIsViewed),
                                       checkedAt: started)
            }
        }
    }

    /// `local id → lastFocusedAt` for every desktop session file.
    private func desktopFocus() -> [String: Date] {
        let fm = FileManager.default
        var result: [String: Date] = [:]
        var present: Set<URL> = []
        for account in (try? fm.contentsOfDirectory(at: Self.desktopSessions, includingPropertiesForKeys: nil)) ?? [] {
            for org in (try? fm.contentsOfDirectory(at: account, includingPropertiesForKeys: nil)) ?? [] {
                let files = (try? fm.contentsOfDirectory(at: org, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
                for file in files where file.lastPathComponent.hasPrefix("local_") && file.pathExtension == "json" {
                    present.insert(file)
                    guard let modified = try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
                    else { continue }
                    if focusCache[file]?.modified != modified {
                        focusCache[file] = (modified, DesktopSession.read(from: file)?.lastFocusedAt)
                    }
                    if let focused = focusCache[file]?.focused {
                        result[file.deletingPathExtension().lastPathComponent] = focused
                    }
                }
            }
        }
        focusCache = focusCache.filter { present.contains($0.key) }
        return result
    }

    private static func osascript(_ script: String) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", script]
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return nil }
        // A permission prompt or a busy app can hold an Apple event for minutes; give up and flag instead.
        let deadline = DispatchWorkItem { if process.isRunning { process.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + 2, execute: deadline)
        process.waitUntilExit()
        deadline.cancel()
        guard process.terminationStatus == 0 else { return nil }
        let text = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }
}
