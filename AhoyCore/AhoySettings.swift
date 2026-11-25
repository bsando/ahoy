import Foundation

public enum ScreenChoice: String, CaseIterable {
    case every, main, notchOnly
}

/// Ahoy's preferences. Each choice here is one someone else might reasonably make differently.
public struct AhoySettings {
    public static let showOnKey = "showOn"
    public static let quietDotsKey = "quietDots"
    public static let ignoreViewedKey = "ignoreViewed"
    public static let vsCodeInFrontIsViewedKey = "vsCodeInFrontIsViewed"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public var showOn: ScreenChoice {
        get { defaults.string(forKey: Self.showOnKey).flatMap(ScreenChoice.init(rawValue:)) ?? .every }
        nonmutating set { defaults.set(newValue.rawValue, forKey: Self.showOnKey) }
    }

    public var quietDots: Bool {
        get { defaults.bool(forKey: Self.quietDotsKey) }
        nonmutating set { defaults.set(newValue, forKey: Self.quietDotsKey) }
    }

    public var ignoreViewed: Bool {
        get { defaults.object(forKey: Self.ignoreViewedKey) as? Bool ?? true }
        nonmutating set { defaults.set(newValue, forKey: Self.ignoreViewedKey) }
    }

    public var vsCodeInFrontIsViewed: Bool {
        get { defaults.bool(forKey: Self.vsCodeInFrontIsViewedKey) }
        nonmutating set { defaults.set(newValue, forKey: Self.vsCodeInFrontIsViewedKey) }
    }
}
