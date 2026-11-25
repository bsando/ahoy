import Foundation

/// The session a click on the notch or bubble opens. Both lists are oldest first.
public enum ClickTarget {
    public static func pick(blocked: [SessionRecord], done: [SessionRecord], opens: ClickOpens) -> SessionRecord? {
        if !blocked.isEmpty {
            return opens == .longestWaiting ? blocked.first : blocked.last
        }
        return done.last
    }
}
