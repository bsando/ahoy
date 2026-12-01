import Foundation

/// Made-up sessions for demo mode (`-AhoyDemo YES`) and the welcome window, so nothing real is shown.
public enum DemoSessions {
    public static func apiServer(now: Date) -> SessionRecord {
        record("api-server", .blocked, since: now.addingTimeInterval(-40), detail: "Should I run the migration on staging?")
    }

    public static func website(now: Date) -> SessionRecord {
        record("website", .done, since: now.addingTimeInterval(-120))
    }

    public static func docsSite(now: Date) -> SessionRecord {
        record("docs-site", .working, since: now.addingTimeInterval(-300))
    }

    public static func iosApp(now: Date) -> SessionRecord {
        record("ios-app", .working, since: now.addingTimeInterval(-600))
    }

    /// Done comes before the question because the pill shows a blocked session over a done one,
    /// and the blocked one has to stay for the hover and click that end a recording.
    public static func timeline(elapsed: TimeInterval, now: Date) -> [SessionRecord] {
        if elapsed < 3 { return [] }
        if elapsed < 6 { return [website(now: now)] }
        return [website(now: now), apiServer(now: now), docsSite(now: now), iosApp(now: now)]
    }

    private static func record(_ project: String, _ state: SessionPhase, since: Date, detail: String? = nil) -> SessionRecord {
        SessionRecord(sessionId: "demo-\(project)", state: state, detail: detail, project: project,
                      cwd: "/demo/\(project)", transcriptPath: "/demo/\(project).jsonl", since: since, host: HostInfo())
    }
}
