public enum WelcomeRules {
    /// A stale hook is left to the menu's warning and Settings' Repair, which say what happened.
    public static func shouldShow(status: HookInstaller.Status) -> Bool {
        status == .notInstalled
    }
}
