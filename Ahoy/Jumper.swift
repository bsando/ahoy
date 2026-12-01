import AppKit
import AhoyCore

/// Runs the steps `JumpPlanner` picks. Every failure is silent: a jump that can't happen does nothing.
enum Jumper {
    // Serial, so a double click can't run two jumps' scripts at once. Scripts and tmux can be slow
    // or wait on a permission prompt, so they stay off the main thread.
    private static let queue = DispatchQueue(label: "com.redwoodfog.ahoy.jump", qos: .userInitiated)

    static func open(_ record: SessionRecord, monitor: SessionMonitor) {
        monitor.markSeen(record.sessionId)
        // Demo sessions have nowhere to go; bringing Terminal forward stands in for the jump in recordings.
        let steps = monitor.isDemo ? [JumpStep.activate(bundleId: "com.apple.Terminal")] : JumpPlanner.steps(for: record.host)
        queue.async {
            for step in steps { run(step) }
        }
    }

    private static func run(_ step: JumpStep) {
        switch step {
        case .openURL(let string):
            if let url = URL(string: string) { NSWorkspace.shared.open(url) }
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
            // Opening through LaunchServices brings the app forward even though Ahoy isn't active.
            guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) else { return }
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.activates = true
            NSWorkspace.shared.openApplication(at: url, configuration: configuration)
        }
    }
}
