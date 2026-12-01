import SwiftUI
import AhoyCore

/// The README's GIF: made-up sessions in four apps, drawn with Ahoy's real notch and list on a
/// make-believe screen, so no real screen or session is ever recorded. Shown by `-AhoyTour YES`.
struct ReadmeTour: View {
    static let screen = CGSize(width: 760, height: 380)
    private static let notchSize = CGSize(width: 185, height: 32)
    private static let offscreen = CGPoint(x: 720, y: 360)
    private static let onNotch = CGPoint(x: 392, y: 20)
    /// The waiting session's name, on the notch's left side.
    private static let onNotchTitle = CGPoint(x: 205, y: 6)

    private enum Shown: Equatable { case none, terminal, iterm, chat }

    @State private var monitor = SessionMonitor(demo: true, playsTimeline: false)
    @State private var model: NotchModel = {
        let model = NotchModel()
        let side = (screen.width - notchSize.width) / 2
        model.geometry = NotchGeometry(screenFrame: CGRect(origin: .zero, size: screen), safeAreaTop: notchSize.height,
                                       auxiliaryLeft: CGRect(x: 0, y: 0, width: side, height: notchSize.height),
                                       auxiliaryRight: CGRect(x: 0, y: 0, width: side, height: notchSize.height))
        return model
    }()
    @State private var cursor = offscreen
    @State private var cursorShown = false
    @State private var pressed = false
    @State private var lit: CGRect?
    @State private var shown = Shown.none
    @State private var answer = ""
    @State private var applied = false

    // Rows of the open list, in screen coordinates, for the highlight and the cursor.
    var apiServerRow = CGRect(x: 176, y: 53, width: 408, height: 24)
    var docsSiteRow = CGRect(x: 176, y: 79, width: 408, height: 24)

    var body: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [Color(red: 0.24, green: 0.35, blue: 0.5), Color(red: 0.15, green: 0.19, blue: 0.25)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Color.black.opacity(0.22).frame(height: Self.notchSize.height)
            window(.terminal) { terminalBody(question: Self.apiServerQuestion, answer: answer, after: applied ? "✓ Migration applied" : nil) }
            window(.iterm) { terminalBody(question: Self.iosAppQuestion, answer: "", after: nil) }
            window(.chat) { chatBody }
            PillView(monitor: monitor, model: model, onTap: {})
                .overlay(alignment: .topLeading) {
                    if let lit {
                        RoundedRectangle(cornerRadius: 7).fill(.white.opacity(0.12))
                            .frame(width: lit.width, height: lit.height).offset(x: lit.minX, y: lit.minY)
                    }
                }
            Image(systemName: "cursorarrow")
                .font(.system(size: 26))
                .foregroundStyle(.black)
                .background(Image(systemName: "cursorarrow").font(.system(size: 30)).foregroundStyle(.white))
                .scaleEffect(pressed ? 0.8 : 1, anchor: .topLeading)
                .offset(x: cursor.x, y: cursor.y)
                .opacity(cursorShown ? 1 : 0)
        }
        .frame(width: Self.screen.width, height: Self.screen.height)
        .clipped()
        .allowsHitTesting(false)
        .task { await loop() }
    }

    // MARK: Sessions

    private static let apiServerQuestion = "Run the migration on staging?"
    private static let iosAppQuestion = "Delete the old build folder?"

    private static func record(_ project: String, _ state: SessionPhase, ago: TimeInterval, detail: String? = nil) -> SessionRecord {
        SessionRecord(sessionId: "tour-\(project)", state: state, detail: detail, project: project,
                      cwd: "/demo/\(project)", transcriptPath: "/demo/\(project).jsonl",
                      since: Date().addingTimeInterval(-ago), host: HostInfo())
    }

    private var apiServer: SessionRecord { Self.record("api-server", .blocked, ago: 90, detail: Self.apiServerQuestion) }
    private var iosApp: SessionRecord { Self.record("ios-app", .blocked, ago: 30, detail: Self.iosAppQuestion) }
    private var website: SessionRecord { Self.record("website", .done, ago: 120) }
    private var docsWorking: SessionRecord { Self.record("docs-site", .working, ago: 400) }
    private var docsDone: SessionRecord { Self.record("docs-site", .done, ago: 5) }

    // MARK: Windows

    private func window(_ which: Shown, @ViewBuilder content: () -> some View) -> some View {
        let title: String = switch which {
        case .terminal: "api-server — Terminal"
        case .iterm: "ios-app — iTerm"
        case .chat: "docs-site — Claude"
        case .none: ""
        }
        let dark = which != .chat
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 7) {
                ForEach([Color.red, .yellow, .green], id: \.self) { Circle().fill($0.opacity(0.85)).frame(width: 11, height: 11) }
                Text(title).font(.system(size: 13, weight: .medium))
                    .foregroundStyle(dark ? Color.white.opacity(0.55) : Color.black.opacity(0.55))
                    .frame(maxWidth: .infinity).padding(.trailing, 50)
            }
            .padding(.horizontal, 10).frame(height: 28)
            .background(dark ? Color(white: which == .iterm ? 0.2 : 0.17) : Color(white: 0.9))
            content()
            Spacer(minLength: 0)
        }
        .frame(width: 440, height: 190)
        .background(dark ? Color(white: which == .iterm ? 0.06 : 0.11) : Color(white: 0.97))
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 10, topTrailingRadius: 10))
        .shadow(color: .black.opacity(0.5), radius: 14, y: -4)
        .offset(x: 160, y: shown == which ? Self.screen.height - 190 : Self.screen.height + 20)
    }

    private func terminalBody(question: String, answer: String, after: String?) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("● Claude wants to continue").foregroundStyle(Color(nsColor: MenuBarIcon.orange))
            Text(question)
            if let after {
                Text("❯ ").foregroundStyle(Color(nsColor: MenuBarIcon.orange)) + Text(answer)
                Text(after).foregroundStyle(Color(nsColor: MenuBarIcon.green))
            } else {
                Text("❯ ").foregroundStyle(Color(nsColor: MenuBarIcon.orange)) + Text(answer) + Text("█")
            }
        }
        .font(.system(size: 15, design: .monospaced))
        .foregroundStyle(.white)
        .padding(14)
    }

    private var chatBody: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Rebuild the docs and check the links.")
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color(white: 0.88)))
                .frame(maxWidth: .infinity, alignment: .trailing)
            Text("Done. 42 pages rebuilt, no broken links.")
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.system(size: 15))
        .foregroundStyle(.black.opacity(0.85))
        .padding(16)
    }

    // MARK: Script

    private func loop() async {
        while !Task.isCancelled {
            stage([docsWorking])
            await pause(1.5)
            stage([website, docsWorking])
            await pause(2)
            stage([apiServer, website, docsWorking])
            await pause(2.5)
            stage([apiServer, iosApp, website, docsWorking])
            await pause(2)

            await moveCursor(to: Self.onNotch, appearing: true)
            model.expanded = true
            await pause(1)
            await moveCursor(to: CGPoint(x: apiServerRow.minX + 60, y: apiServerRow.midY - 10))
            withAnimation(.easeOut(duration: 0.15)) { lit = apiServerRow }
            await pause(0.5)
            await click()
            lit = nil
            model.expanded = false
            stage([iosApp, website, docsWorking])
            show(.terminal)
            await pause(0.9)
            answer = "y"
            await pause(0.5)
            applied = true
            await pause(1.3)

            show(.none)
            await moveCursor(to: Self.onNotchTitle)
            answer = ""
            applied = false
            await click()
            stage([website, docsWorking])
            show(.iterm)
            await pause(2.4)

            show(.none)
            stage([website, docsDone])
            await pause(1)
            model.expanded = true
            await pause(0.6)
            await moveCursor(to: CGPoint(x: docsSiteRow.minX + 60, y: docsSiteRow.midY - 10))
            withAnimation(.easeOut(duration: 0.15)) { lit = docsSiteRow }
            await pause(0.5)
            await click()
            lit = nil
            model.expanded = false
            stage([])
            show(.chat)
            await pause(2.4)

            show(.none)
            withAnimation(.easeIn(duration: 0.3)) { cursorShown = false }
            await pause(1.2)
            cursor = Self.offscreen
        }
    }

    private func stage(_ records: [SessionRecord]) {
        monitor.showDemo(records)
    }

    private func show(_ which: Shown) {
        withAnimation(.spring(duration: 0.5, bounce: 0.1)) { shown = which }
    }

    private func moveCursor(to point: CGPoint, appearing: Bool = false) async {
        if appearing { withAnimation(.easeOut(duration: 0.25)) { cursorShown = true } }
        withAnimation(.easeInOut(duration: 0.8)) { cursor = point }
        await pause(0.85)
    }

    private func click() async {
        withAnimation(.easeOut(duration: 0.1)) { pressed = true }
        await pause(0.12)
        withAnimation(.easeOut(duration: 0.1)) { pressed = false }
        await pause(0.1)
    }

    private func pause(_ seconds: Double) async {
        try? await Task.sleep(for: .seconds(seconds))
    }
}
