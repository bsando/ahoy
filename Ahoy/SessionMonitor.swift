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
    /// sessionId → title, looked up again whenever the session's `since` changes.
    private var titles: [String: Title] = [:]
    private var folderSource: DispatchSourceFileSystemObject?
    private var timer: Timer?
    private var lastSweep = Date.distantPast

    private struct Probe {
        let since: Date
        var offset: UInt64
        var movedOn: Bool
    }

    private struct Title {
        var since: Date
        var desktop: String?
        var transcript: TranscriptTitles
        var transcriptOffset: UInt64
    }

    private static let desktopSessions = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Claude/claude-code-sessions")

    /// A newly blocked session is only probed from this far back in its transcript;
    /// anything that matters was written after `since`, which is recent.
    private static let probeWindow: UInt64 = 256 * 1024

    init() {
        try? FileManager.default.createDirectory(at: store.directory, withIntermediateDirectories: true)
        watchFolder()
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in self?.refresh() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        refresh()
    }

    func title(for record: SessionRecord) -> String {
        titles[record.sessionId].flatMap { $0.desktop ?? $0.transcript.best } ?? record.project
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
        let now = Date()
        let sweep = now.timeIntervalSince(lastSweep) > 3600
        if sweep { lastSweep = now }

        var nextBlocked: [SessionRecord] = [], nextDone: [SessionRecord] = [], nextWorking: [SessionRecord] = [], nextIdle: [SessionRecord] = []
        for record in store.loadAll() {
            updateTitle(record)
            let modified = Self.modificationDate(of: record.transcriptPath)
            if sweep, DisplayRules.shouldSweep(transcriptModified: modified, now: now) {
                store.delete(record.sessionId)
                continue
            }
            let phase = DisplayRules.phase(for: record, now: now, transcriptModified: modified,
                                           movedOn: movedOn(record), seen: seen[record.sessionId] == record.since)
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

    private func updateTitle(_ record: SessionRecord) {
        var title = titles[record.sessionId] ?? Title(since: .distantPast, transcript: TranscriptTitles(), transcriptOffset: 0)
        guard title.since != record.since else { return }
        title.since = record.since
        if let id = record.host.hostSessionId {
            title.desktop = SessionTitles.desktopTitle(sessionId: id, under: Self.desktopSessions)
        }
        let scan = SessionTitles.scanTranscript(record.transcriptPath, from: title.transcriptOffset, into: title.transcript)
        title.transcript = scan.titles
        title.transcriptOffset = scan.endOffset
        titles[record.sessionId] = title
    }

    private func movedOn(_ record: SessionRecord) -> Bool {
        guard record.state == .blocked else {
            probes[record.sessionId] = nil
            return false
        }
        var probe = probes[record.sessionId]
        if probe?.since != record.since {
            let size = Self.size(of: record.transcriptPath)
            probe = Probe(since: record.since, offset: size > Self.probeWindow ? size - Self.probeWindow : 0, movedOn: false)
        }
        guard var current = probe else { return false }
        if !current.movedOn {
            let result = TranscriptProbe.userLine(after: record.since, in: record.transcriptPath, fromOffset: current.offset)
            current.offset = result.endOffset
            current.movedOn = result.found
        }
        probes[record.sessionId] = current
        return current.movedOn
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
