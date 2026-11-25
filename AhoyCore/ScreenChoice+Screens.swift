import Foundation

public struct ScreenInfo: Equatable {
    public let id: Int
    public let hasNotch: Bool

    public init(id: Int, hasNotch: Bool) {
        self.id = id
        self.hasNotch = hasNotch
    }
}

extension ScreenChoice {
    /// `all` is in `NSScreen.screens` order, whose first entry is the primary display (the one with the menu bar).
    public func screens(from all: [ScreenInfo]) -> [ScreenInfo] {
        switch self {
        case .every: all
        case .main: Array(all.prefix(1))
        case .notchOnly: all.filter(\.hasNotch)
        case .nowhere: []
        }
    }
}
