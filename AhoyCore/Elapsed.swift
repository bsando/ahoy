import Foundation

/// Minute-level elapsed time for session rows. Seconds are left out on purpose: a ticking
/// clock makes an idle session look busy.
public enum Elapsed {
    public static func short(from start: Date, to now: Date) -> String {
        let minutes = Int(now.timeIntervalSince(start) / 60)
        if minutes < 1 { return "now" }
        if minutes < 60 { return "\(minutes)m" }
        if minutes < 24 * 60 { return "\(minutes / 60)h" }
        return "\(minutes / (24 * 60))d"
    }
}
