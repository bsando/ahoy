import CoreGraphics

public enum PillState: Equatable {
    case quiet
    /// Quiet, with a dot per working or idle session: at most `maxDots`, working first.
    case busy(dots: [SessionPhase])
    case done
    case blocked(title: String, detail: String?, others: Int)

    public static let maxDots = 4

    /// Expects both lists oldest first, as `SessionMonitor` keeps them.
    public static func from(blocked: [SessionRecord], done: [SessionRecord],
                            working: [SessionRecord] = [], idle: [SessionRecord] = [], showDots: Bool = false,
                            opens: ClickOpens = .longestWaiting,
                            title: (SessionRecord) -> String = { $0.project }) -> PillState {
        // Show the session a click would open.
        if let shown = ClickTarget.pick(blocked: blocked, done: [], opens: opens) {
            return .blocked(title: title(shown), detail: shown.detail, others: blocked.count - 1)
        }
        if !done.isEmpty { return .done }
        let dots = (working.map { _ in SessionPhase.working } + idle.map { _ in SessionPhase.idle }).prefix(maxDots)
        return showDots && !dots.isEmpty ? .busy(dots: Array(dots)) : .quiet
    }
}

/// Where the notch is and how big the pill gets. Screen coordinates, origin bottom-left.
/// On a screen without a notch, `notch` is the quiet bubble's capsule instead.
public struct NotchGeometry: Equatable {
    public enum Kind: Equatable { case notch, bubble }

    public static let doneWing: CGFloat = 30
    public static let blockedWing: CGFloat = 120
    public static let dotsWing: CGFloat = 54
    public static let expandedMinWidth: CGFloat = 420
    public static let bubbleQuietSize = CGSize(width: 60, height: 18)
    public static let bubbleTopInset: CGFloat = 3

    public let kind: Kind
    public let notch: CGRect
    public let topInset: CGFloat
    private let screenTop: CGFloat

    public init(bubbleOn screenFrame: CGRect) {
        let size = Self.bubbleQuietSize
        kind = .bubble
        topInset = Self.bubbleTopInset
        screenTop = screenFrame.maxY
        notch = CGRect(x: screenFrame.midX - size.width / 2, y: screenFrame.maxY - topInset - size.height,
                       width: size.width, height: size.height)
    }

    public init?(screenFrame: CGRect, safeAreaTop: CGFloat, auxiliaryLeft: CGRect?, auxiliaryRight: CGRect?) {
        guard safeAreaTop > 0, let left = auxiliaryLeft, let right = auxiliaryRight else {
            return nil
        }
        // From widths only: whether the auxiliary rects are global or screen-local, this stays right
        // on a screen that isn't at the origin.
        let width = screenFrame.width - left.width - right.width
        guard width > 0 else { return nil }
        notch = CGRect(x: screenFrame.minX + left.width, y: screenFrame.maxY - safeAreaTop, width: width, height: safeAreaTop)
        screenTop = screenFrame.maxY
        kind = .notch
        topInset = 0
    }

    /// The space the notch takes in the middle of the pill. A bubble has nothing to leave room for.
    public var centerGap: CGFloat { kind == .notch ? notch.width : 0 }

    public func collapsedSize(for state: PillState) -> CGSize {
        let width: CGFloat
        switch state {
        case .quiet: width = notch.width
        case .busy: width = kind == .notch ? notch.width + 2 * Self.dotsWing : notch.width
        case .done: width = max(notch.width, centerGap + 2 * Self.doneWing)
        case .blocked: width = max(notch.width, centerGap + 2 * Self.blockedWing)
        }
        return CGSize(width: width, height: notch.height)
    }

    public func expandedWidth(for state: PillState) -> CGFloat {
        max(collapsedSize(for: state).width, Self.expandedMinWidth)
    }

    public func frame(size: CGSize) -> CGRect {
        CGRect(x: notch.midX - size.width / 2, y: screenTop - topInset - size.height, width: size.width, height: size.height)
    }
}
