import SwiftUI
import AhoyCore

/// The welcome window's looping tour, drawn with Ahoy's real notch view on a make-believe screen:
/// empty, a question, a finished session, hovering open the list, and clicking through to the session.
struct WelcomeAnimation: View {
    private static let screen = CGSize(width: 700, height: 270)
    /// The window's width over the make-believe screen's; the README render uses 1.
    var scale: CGFloat = 534.0 / 700
    var cornerRadius: CGFloat = 10
    private static let notchSize = CGSize(width: 185, height: 32)
    private static let cursorStart = CGPoint(x: 640, y: 250)
    private static let cursorOnNotch = CGPoint(x: 362, y: 22)
    private static let cursorOnRow = CGPoint(x: 215, y: 56)

    @State private var monitor = SessionMonitor(demo: true, playsTimeline: false)
    @State private var model: NotchModel = {
        let model = NotchModel()
        let side = (screen.width - notchSize.width) / 2
        model.geometry = NotchGeometry(screenFrame: CGRect(origin: .zero, size: screen), safeAreaTop: notchSize.height,
                                       auxiliaryLeft: CGRect(x: 0, y: 0, width: side, height: notchSize.height),
                                       auxiliaryRight: CGRect(x: 0, y: 0, width: side, height: notchSize.height))
        return model
    }()
    @State private var cursor = cursorStart
    @State private var cursorShown = false
    @State private var pressed = false
    @State private var rowLit = false
    @State private var terminalUp = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [Color(red: 0.24, green: 0.35, blue: 0.5), Color(red: 0.16, green: 0.2, blue: 0.25)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Color.black.opacity(0.22).frame(height: Self.notchSize.height)
            terminal
                .offset(x: 150, y: terminalUp ? 120 : Self.screen.height + 10)
            PillView(monitor: monitor, model: model, onTap: {})
                .overlay(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 8).fill(.white.opacity(rowLit ? 0.12 : 0))
                        .frame(width: 400, height: 28).offset(x: 150, y: 50)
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
        .scaleEffect(scale)
        .frame(width: Self.screen.width * scale, height: Self.screen.height * scale)
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: cornerRadius, topTrailingRadius: cornerRadius))
        .allowsHitTesting(false)
        .task { await loop() }
    }

    private var terminal: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 7) {
                ForEach([Color.red, .yellow, .green], id: \.self) { Circle().fill($0.opacity(0.85)).frame(width: 11, height: 11) }
                Text("api-server — claude").font(.system(size: 13)).foregroundStyle(.white.opacity(0.55))
                    .frame(maxWidth: .infinity).padding(.trailing, 50)
            }
            .padding(.horizontal, 10).frame(height: 28).background(Color(white: 0.17))
            VStack(alignment: .leading, spacing: 4) {
                Text(DemoSessions.apiServer(now: Date()).detail ?? "")
                Text("❯ ").foregroundStyle(Color(nsColor: MenuBarIcon.orange)) + Text("█")
            }
            .font(.system(size: 15, design: .monospaced))
            .foregroundStyle(.white)
            .padding(12)
            Spacer(minLength: 0)
        }
        .frame(width: 400, height: 170)
        .background(Color(white: 0.11))
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 10, topTrailingRadius: 10))
        .shadow(color: .black.opacity(0.5), radius: 14, y: -4)
    }

    private func loop() async {
        while !Task.isCancelled {
            let now = Date()
            set(stage: [])
            await pause(2.5)
            set(stage: [DemoSessions.apiServer(now: now)])
            await pause(2.6)
            set(stage: [DemoSessions.website(now: now)])
            await pause(1.0)
            withAnimation(.easeOut(duration: 0.25)) { cursorShown = true }
            withAnimation(.easeInOut(duration: 1.1)) { cursor = Self.cursorOnNotch }
            await pause(1.2)
            monitor.showDemo([DemoSessions.apiServer(now: now), DemoSessions.website(now: now)])
            model.expanded = true
            await pause(0.9)
            withAnimation(.easeInOut(duration: 0.8)) { cursor = Self.cursorOnRow }
            await pause(0.8)
            withAnimation(.easeOut(duration: 0.15)) { rowLit = true }
            await pause(0.6)
            withAnimation(.easeOut(duration: 0.1)) { pressed = true }
            await pause(0.15)
            withAnimation(.easeOut(duration: 0.1)) { pressed = false }
            model.expanded = false
            monitor.showDemo([])
            rowLit = false
            withAnimation(.spring(duration: 0.5, bounce: 0.1)) { terminalUp = true }
            await pause(2.6)
            withAnimation(.easeIn(duration: 0.35)) { terminalUp = false; cursorShown = false }
            await pause(0.5)
            cursor = Self.cursorStart
        }
    }

    private func set(stage records: [SessionRecord]) {
        model.expanded = false
        monitor.showDemo(records)
    }

    private func pause(_ seconds: Double) async {
        try? await Task.sleep(for: .seconds(seconds))
    }
}
