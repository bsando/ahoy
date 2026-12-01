/// Hooks point at the app's own path, so it has to live somewhere that lasts. A copy run from the
/// DMG, Downloads, or macOS's App Translocation folder doesn't.
public enum InstallLocation {
    public static func isApplications(bundlePath: String, home: String) -> Bool {
        bundlePath.hasPrefix("/Applications/") || bundlePath.hasPrefix(home + "/Applications/")
    }
}
