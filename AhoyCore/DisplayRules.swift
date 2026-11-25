import Foundation

public enum DisplayRules {
    public static let doneLifetime: TimeInterval = 30 * 60
    public static let blockedAbandonedAfter: TimeInterval = 12 * 3600
    public static let sweepAfter: TimeInterval = 24 * 3600
    /// No hook fires when a turn is interrupted or a terminal is closed, so a working session whose
    /// transcript has been silent this long is shown as idle. A long silent command can be mislabelled.
    public static let workingQuietAfter: TimeInterval = 10 * 60

    /// What to show for a session right now, or nil to hide it.
    /// A waiting approval never times out on its own: only a session whose transcript
    /// has been silent for 12 hours (crashed or killed) is treated as abandoned.
    public static func phase(for record: SessionRecord, now: Date, transcriptModified: Date?,
                             movedOn: Bool, interrupted: Bool = false, seen: Bool,
                             doneLifetime: TimeInterval = DisplayRules.doneLifetime) -> SessionPhase? {
        guard let transcriptModified else { return nil }
        if interrupted, record.state == .blocked || record.state == .working { return .idle }
        switch record.state {
        case .blocked:
            if movedOn { return quiet(transcriptModified, now) ? .idle : .working }
            if now.timeIntervalSince(transcriptModified) > blockedAbandonedAfter { return nil }
            return .blocked
        case .done:
            if seen || now.timeIntervalSince(record.since) > doneLifetime { return .idle }
            return .done
        case .working:
            return quiet(transcriptModified, now) ? .idle : .working
        case .idle:
            return .idle
        }
    }

    private static func quiet(_ transcriptModified: Date, _ now: Date) -> Bool {
        now.timeIntervalSince(transcriptModified) > workingQuietAfter
    }

    /// Only idle sessions are removed on the user's schedule. A waiting block is never removed while
    /// it's shown; hidden records (an abandoned block) still go after a day.
    public static func shouldSweep(phase: SessionPhase?, transcriptModified: Date?, now: Date, idleAfter: TimeInterval) -> Bool {
        guard let transcriptModified else { return true }
        let silence = now.timeIntervalSince(transcriptModified)
        switch phase {
        case .idle: return silence > idleAfter
        case nil: return silence > sweepAfter
        default: return false
        }
    }
}
