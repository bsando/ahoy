import Foundation

public enum ScreenChoice: String, CaseIterable {
    case every, main, notchOnly, nowhere
}

public enum NameBy: String, CaseIterable {
    case title, folder, both
}

public enum ClickOpens: String, CaseIterable {
    case longestWaiting, mostRecent
}

/// Ahoy's preferences. Each choice here is one someone else might reasonably make differently.
public struct AhoySettings {
    public static let showOnKey = "showOn"
    public static let quietDotsKey = "quietDots"
    public static let ignoreViewedKey = "ignoreViewed"
    public static let vsCodeInFrontIsViewedKey = "vsCodeInFrontIsViewed"
    public static let nameByKey = "nameBy"
    public static let clickOpensKey = "clickOpens"
    public static let doneMinutesKey = "doneMinutes"
    public static let sweepHoursKey = "sweepHours"
    public static let hoverMarksSeenKey = "hoverMarksSeen"
    public static let showWorkingKey = "showWorking"
    public static let showIdleKey = "showIdle"
    public static let showElapsedKey = "showElapsed"

    public static let doneMinuteChoices = [10, 30, 60]
    public static let sweepHourChoices = [1, 4, 24, 72]

    /// Keys whose change must re-render the notch, bubble or lists straight away.
    public static let liveKeys = [showOnKey, quietDotsKey, ignoreViewedKey, vsCodeInFrontIsViewedKey, nameByKey,
                                  showWorkingKey, showIdleKey, showElapsedKey, doneMinutesKey, sweepHoursKey,
                                  hoverMarksSeenKey, clickOpensKey]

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
        get { flag(Self.ignoreViewedKey) }
        nonmutating set { defaults.set(newValue, forKey: Self.ignoreViewedKey) }
    }

    public var vsCodeInFrontIsViewed: Bool {
        get { defaults.bool(forKey: Self.vsCodeInFrontIsViewedKey) }
        nonmutating set { defaults.set(newValue, forKey: Self.vsCodeInFrontIsViewedKey) }
    }

    public var nameBy: NameBy {
        get { defaults.string(forKey: Self.nameByKey).flatMap(NameBy.init(rawValue:)) ?? .title }
        nonmutating set { defaults.set(newValue.rawValue, forKey: Self.nameByKey) }
    }

    public var clickOpens: ClickOpens {
        get { defaults.string(forKey: Self.clickOpensKey).flatMap(ClickOpens.init(rawValue:)) ?? .longestWaiting }
        nonmutating set { defaults.set(newValue.rawValue, forKey: Self.clickOpensKey) }
    }

    public var doneMinutes: Int {
        get { choice(Self.doneMinutesKey, in: Self.doneMinuteChoices, default: 30) }
        nonmutating set { defaults.set(newValue, forKey: Self.doneMinutesKey) }
    }

    public var sweepHours: Int {
        get { choice(Self.sweepHoursKey, in: Self.sweepHourChoices, default: 24) }
        nonmutating set { defaults.set(newValue, forKey: Self.sweepHoursKey) }
    }

    public var hoverMarksSeen: Bool {
        get { flag(Self.hoverMarksSeenKey) }
        nonmutating set { defaults.set(newValue, forKey: Self.hoverMarksSeenKey) }
    }

    public var showWorking: Bool {
        get { flag(Self.showWorkingKey) }
        nonmutating set { defaults.set(newValue, forKey: Self.showWorkingKey) }
    }

    public var showIdle: Bool {
        get { flag(Self.showIdleKey) }
        nonmutating set { defaults.set(newValue, forKey: Self.showIdleKey) }
    }

    public var showElapsed: Bool {
        get { flag(Self.showElapsedKey) }
        nonmutating set { defaults.set(newValue, forKey: Self.showElapsedKey) }
    }

    /// A Bool that's on until someone turns it off.
    private func flag(_ key: String) -> Bool {
        defaults.object(forKey: key) as? Bool ?? true
    }

    private func choice(_ key: String, in choices: [Int], default fallback: Int) -> Int {
        let value = defaults.integer(forKey: key)
        return choices.contains(value) ? value : fallback
    }
}
