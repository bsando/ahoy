import Foundation
import Observation
import AhoyCore

/// Reads the state folder the hook writes, and applies the "moved on", "seen" and expiry rules in memory.
@Observable
final class SessionMonitor {
    private(set) var blocked: [SessionRecord] = []
    private(set) var done: [SessionRecord] = []
    private(set) var working: [SessionRecord] = []
    private(set) var idle: [SessionRecord] = []

    private let store = StateStore()
    /// sessionId → the `since` of the done state that was seen. A newer `since` is unseen again.
    private var seen: [String: Date] = [:]
    private var probes: [String: Probe] = [:]
    private var titles: [String: Title] = [:]
    private let titleQueue = DispatchQueue(label: "com.redwoodfog.ahoy.titles", qos: .utility)
    private var folderSource: DispatchSourceFileSystemObject?
    private var timer: Timer?
    private var lastSweep = Date.distantPast

    private struct Probe {
        let since: Date
        var offset: UInt64
        var movedOn: Bool
        var interrupted: Bool
    }

    private struct Title {
        var desktopFile: URL?
        var desktopModified: Date?
        var desktop: DesktopSession?
        /// The `since` the transcript was last scanned for; titles only change between turns.
        var scannedSince: Date?
        var scanning = false
        var transcript = TranscriptTitles()
        var transcriptOffset: UInt64 = 0
    }

    private static let desktopSessions = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Claude/claude-code-sessions")

    /// A newly blocked session is only probed from this far back in its transcript;
    /// anything that matters was written after `since`, which is recent.
    private static let probeWindow: UInt64 = 256 * 1024

    /// Demo mode shows `DemoSessions` and never reads, writes or deletes hook records.
    private(set) var isDemo: Bool

    /// `playsTimeline` false leaves a demo monitor still, for a caller that sets each stage itself.
    init(demo: Bool, playsTimeline: Bool = true) {
        isDemo = demo
        if demo {
            guard playsTimeline else { return }
            let started = Date()
            let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
                let now = Date()
                self?.showDemo(DemoSessions.timeline(elapsed: now.timeIntervalSince(started), now: now))
            }
            RunLoop.main.add(timer, forMode: .common)
            self.timer = timer
            return
        }
        try? FileManager.default.createDirectory(at: store.directory, withIntermediateDirectories: true)
        watchFolder()
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in self?.refresh() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        refresh()
    }

    func showDemo(_ records: [SessionRecord]) {
        let sorted = records.sorted { $0.since < $1.since }
        let next = (sorted.filter { $0.state == .blocked }, sorted.filter { $0.state == .done },
                    sorted.filter { $0.state == .working })
        // Assigning equal values still notifies observers, and this runs twice a second.
        if blocked != next.0 { blocked = next.0 }
        if done != next.1 { done = next.1 }
        if working != next.2 { working = next.2 }
    }

    /// Sessions on screen right now, set by `FocusWatcher`.
    private(set) var viewed: Set<String> = []
    /// When the check behind `viewed` started.
    private var viewedCheckedAt = Date.distantPast

    func setViewed(_ ids: Set<String>, checkedAt: Date) {
        viewedCheckedAt = checkedAt
        if ids != viewed {
            viewed = ids
            refresh()
        }
    }

    /// What the notch, bubble and menu bar icon call you to: everything not already on screen.
    var flaggedBlocked: [SessionRecord] {
        settings.ignoreViewed ? ViewedSessions.flagged(blocked, viewed: viewed) : blocked
    }

    var flaggedDone: [SessionRecord] {
        settings.ignoreViewed ? ViewedSessions.flagged(done, viewed: viewed) : done
    }

    /// Bumped when a setting changes, so views that only depend on settings re-render:
    /// setting the session lists to equal values doesn't notify observers.
    private(set) var settingsVersion = 0

    func settingsChanged() {
        settingsVersion += 1
        refresh()
    }

    private var settings: AhoySettings {
        _ = settingsVersion
        return AhoySettings()
    }

    var clickOpens: ClickOpens { settings.clickOpens }
    var visibleWorking: [SessionRecord] { settings.showWorking ? working : [] }
    var visibleIdle: [SessionRecord] { settings.showIdle ? idle : [] }

    /// Nothing in the lists, after the working and idle toggles, so there's nothing to open.
    var isEmpty: Bool { blocked.isEmpty && done.isEmpty && visibleWorking.isEmpty && visibleIdle.isEmpty }

    func title(for record: SessionRecord) -> String {
        let title = titles[record.sessionId].flatMap { $0.desktop?.title ?? $0.transcript.best }
        return SessionNaming.name(title: title, folder: record.project, by: settings.nameBy)
    }

    func markSeen(_ sessionId: String) {
        if let record = done.first(where: { $0.sessionId == sessionId }) {
            seen[sessionId] = record.since
        }
        refresh()
    }

    func markAllDoneSeen() {
        for record in done { seen[record.sessionId] = record.since }
        refresh()
    }

    func refresh() {
        guard !isDemo else { return }
        let now = Date()
        let settings = AhoySettings()
        // Often enough to honour the shortest "remove inactive sessions" choice of an hour.
        let sweep = now.timeIntervalSince(lastSweep) > 300
        if sweep { lastSweep = now }

        var nextBlocked: [SessionRecord] = [], nextDone: [SessionRecord] = [], nextWorking: [SessionRecord] = [], nextIdle: [SessionRecord] = []
        for record in store.loadAll() {
            // A session archived or deleted in the desktop app can't be jumped to; the app would
            // open a new session instead.
            guard !updateTitle(record) else { continue }
            let modified = Self.modificationDate(of: record.transcriptPath)
            if settings.ignoreViewed, ViewedSessions.marksSeen(record, viewed: viewed, checkedAt: viewedCheckedAt) {
                seen[record.sessionId] = record.since
            }
            let probe = probe(record)
            let phase = DisplayRules.phase(for: record, now: now, transcriptModified: modified,
                                           movedOn: probe.movedOn, interrupted: probe.interrupted,
                                           seen: seen[record.sessionId] == record.since,
                                           doneLifetime: Double(settings.doneMinutes) * 60)
            if sweep, DisplayRules.shouldSweep(phase: phase, transcriptModified: modified, now: now,
                                               idleAfter: Double(settings.sweepHours) * 3600) {
                store.delete(record.sessionId)
                continue
            }
            switch phase {
            case .blocked: nextBlocked.append(record)
            case .done: nextDone.append(record)
            case .working: nextWorking.append(record)
            case .idle: nextIdle.append(record)
            case nil: break
            }
        }
        blocked = nextBlocked.sorted { $0.since < $1.since }
        done = nextDone.sorted { $0.since < $1.since }
        working = nextWorking.sorted { $0.since < $1.since }
        // Most recently finished first: the one you're likeliest to want back.
        idle = nextIdle.sorted { $0.since > $1.since }
    }

    /// Refreshes the session's title and returns true when it's a desktop session that's gone
    /// from the app (archived or deleted).
    private func updateTitle(_ record: SessionRecord) -> Bool {
        var title = titles[record.sessionId] ?? Title()
        if let id = record.host.hostSessionId {
            if title.desktopFile == nil {
                title.desktopFile = SessionTitles.desktopSessionFile(sessionId: id, under: Self.desktopSessions)
            }
            guard let file = title.desktopFile, let modified = Self.modificationDate(of: file.path) else {
                title.desktopFile = nil
                titles[record.sessionId] = title
                return true
            }
            if modified != title.desktopModified {
                title.desktopModified = modified
                title.desktop = DesktopSession.read(from: file)
            }
        }
        if title.desktop?.title == nil, !title.scanning, title.scannedSince != record.since {
            scanTranscript(for: record, title: &title)
        }
        titles[record.sessionId] = title
        return title.desktop?.isArchived == true
    }

    /// Transcripts can be many MB, so the scan runs off the main thread.
    private func scanTranscript(for record: SessionRecord, title: inout Title) {
        title.scanning = true
        let (id, since, path, offset, current) = (record.sessionId, record.since, record.transcriptPath,
                                                  title.transcriptOffset, title.transcript)
        titleQueue.async { [weak self] in
            let scan = SessionTitles.scanTranscript(path, from: offset, into: current)
            DispatchQueue.main.async {
                guard let self, var title = self.titles[id] else { return }
                title.transcript = scan.titles
                title.transcriptOffset = scan.endOffset
                title.scannedSince = since
                title.scanning = false
                self.titles[id] = title
            }
        }
    }

    private func probe(_ record: SessionRecord) -> (movedOn: Bool, interrupted: Bool) {
        guard record.state == .blocked || record.state == .working else {
            probes[record.sessionId] = nil
            return (false, false)
        }
        var current: Probe
        if let existing = probes[record.sessionId], existing.since == record.since {
            current = existing
        } else {
            let size = Self.size(of: record.transcriptPath)
            current = Probe(since: record.since, offset: size > Self.probeWindow ? size - Self.probeWindow : 0,
                            movedOn: false, interrupted: false)
        }
        let result = TranscriptProbe.userLine(after: record.since, in: record.transcriptPath, fromOffset: current.offset)
        current.offset = result.endOffset
        if result.found {
            current.movedOn = true
            current.interrupted = result.interrupted
        }
        probes[record.sessionId] = current
        return (current.movedOn, current.interrupted)
    }

    private func watchFolder() {
        let fd = open(store.directory.path, O_EVTONLY)
        guard fd >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: .write, queue: .main)
        source.setEventHandler { [weak self] in self?.refresh() }
        source.setCancelHandler { close(fd) }
        source.resume()
        folderSource = source
    }

    private static func modificationDate(of path: String) -> Date? {
        (try? FileManager.default.attributesOfItem(atPath: path))?[.modificationDate] as? Date
    }

    private static func size(of path: String) -> UInt64 {
        ((try? FileManager.default.attributesOfItem(atPath: path))?[.size] as? NSNumber)?.uint64Value ?? 0
    }
}
