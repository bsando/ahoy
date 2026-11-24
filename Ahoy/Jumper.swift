import AppKit
import AhoyCore

/// Runs the steps `JumpPlanner` picks. Every failure is silent: a jump that can't happen does nothing.
enum Jumper {
    static func open(_ record: SessionRecord, monitor: SessionMonitor) {
        monitor.markSeen(record.sessionId)
        let steps = JumpPlanner.steps(for: record.host)
        // AppleScript and tmux can be slow or wait on a permission prompt; keep them off the main thread.
        DispatchQueue.global(qos: .userInitiated).async {
            for step in steps { run(step) }
        }
    }

    private static func run(_ step: JumpStep) {
        switch step {
        case .openURL(let string):
            if let url = URL(string: string) { NSWorkspace.shared.open(url) }
        case .appleScript(let source):
            NSAppleScript(source: source)?.executeAndReturnError(nil)
        case .run(let tool, let arguments):
            guard let path = ["/opt/homebrew/bin", "/usr/local/bin", "/usr/bin"]
                .map({ "\($0)/\(tool)" })
                .first(where: FileManager.default.isExecutableFile(atPath:)) else { return }
            let process = Process()
            process.executableURL = URL(fileURLWithPath: path)
            process.arguments = arguments
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            guard (try? process.run()) != nil else { return }
            process.waitUntilExit()
        case .activate(let bundleId):
            DispatchQueue.main.async {
                NSRunningApplication.runningApplications(withBundleIdentifier: bundleId).first?.activate()
            }
        }
    }
}
