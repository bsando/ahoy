import CoreGraphics

public enum PillState: Equatable {
    case quiet
    case done
    case blocked(title: String, detail: String?, others: Int)

    /// Expects both lists oldest first, as `SessionMonitor` keeps them.
    public static func from(blocked: [SessionRecord], done: [SessionRecord],
                            title: (SessionRecord) -> String = { $0.project }) -> PillState {
        if let first = blocked.first {
            return .blocked(title: title(first), detail: first.detail, others: blocked.count - 1)
        }
        return done.isEmpty ? .quiet : .done
    }
}

/// Where the notch is and how big the pill gets. Screen coordinates, origin bottom-left.
public struct NotchGeometry: Equatable {
    public static let doneWing: CGFloat = 30
    public static let blockedWing: CGFloat = 120
    public static let expandedMinWidth: CGFloat = 420

    public let notch: CGRect
    private let screenTop: CGFloat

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
    }

    public func collapsedSize(for state: PillState) -> CGSize {
        let wing: CGFloat
        switch state {
        case .quiet: wing = 0
        case .done: wing = Self.doneWing
        case .blocked: wing = Self.blockedWing
        }
        return CGSize(width: notch.width + wing * 2, height: notch.height)
    }

    public func expandedWidth(for state: PillState) -> CGFloat {
        max(collapsedSize(for: state).width, Self.expandedMinWidth)
    }

    public func frame(size: CGSize) -> CGRect {
        CGRect(x: notch.midX - size.width / 2, y: screenTop - size.height, width: size.width, height: size.height)
    }
}
