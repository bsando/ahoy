import SwiftUI
import AhoyCore

@Observable
final class NotchModel {
    var geometry: NotchGeometry?
    var expanded = false
    var showDots = false
    /// The bubble's screen has a full-screen app, so the bubble hides unless something needs you.
    var fullScreen = false
    /// The pill's drawn size, measured by SwiftUI, so the controller can hit-test exactly what's visible.
    var drawnSize: CGSize = .zero {
        didSet { if drawnSize != oldValue { onResize?() } }
    }
    @ObservationIgnored var onResize: (() -> Void)?
}

struct PillView: View {
    let monitor: SessionMonitor
    let model: NotchModel
    let onTap: () -> Void

    static let maxHeight: CGFloat = 400

    private var state: PillState {
        PillState.from(blocked: monitor.flaggedBlocked, done: monitor.flaggedDone, working: monitor.working, idle: monitor.idle,
                       showDots: model.showDots, opens: monitor.clickOpens, title: monitor.title)
    }

    var body: some View {
        if let geometry = model.geometry {
            pill(geometry)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }

    private func pill(_ geometry: NotchGeometry) -> some View {
        let expanded = model.expanded && !monitor.isEmpty
        let width = expanded ? geometry.expandedWidth(for: state) : geometry.collapsedSize(for: state).width
        let bubble = geometry.kind == .bubble
        let quiet = state == .quiet || { if case .busy = state { return true } else { return false } }()
        return VStack(spacing: 0) {
            row(geometry)
            if expanded {
                SessionSections(monitor: monitor, dark: !bubble)
                    .padding(.horizontal, 16)
                    .padding(.top, 6)
                    .padding(.bottom, 12)
                    .transition(.opacity)
            }
        }
        .frame(width: width)
        .fixedSize(horizontal: false, vertical: true)
        .foregroundStyle(bubble ? Color.primary : Color.white)
        .background {
            if bubble {
                BubbleBackground(radius: expanded ? 16 : geometry.notch.height / 2)
            } else {
                NotchShape(radius: 12).fill(.black)
            }
        }
        .opacity(bubble && quiet && !expanded ? (model.fullScreen ? 0 : 0.55) : 1)
        .background(GeometryReader { proxy in
            Color.clear
                .onAppear { model.drawnSize = proxy.size }
                .onChange(of: proxy.size) { _, size in model.drawnSize = size }
        })
        .animation(.spring(duration: 0.35, bounce: 0.15), value: state)
        .animation(.spring(duration: 0.3), value: expanded)
    }

    private func row(_ geometry: NotchGeometry) -> some View {
        HStack(spacing: 0) {
            if geometry.kind == .bubble, !isBlocked {
                rightWing.frame(maxWidth: .infinity)
            } else {
                leftWing.frame(maxWidth: .infinity, alignment: .leading)
                Color.clear.frame(width: geometry.centerGap)
                rightWing.frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .padding(.horizontal, geometry.kind == .bubble ? 10 : 12)
        .frame(height: geometry.notch.height)
        .lineLimit(1)
        .truncationMode(.tail)
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
    }

    private var isBlocked: Bool {
        if case .blocked = state { return true }
        return false
    }

    @ViewBuilder private var leftWing: some View {
        if case .blocked(let title, _, _) = state {
            HStack(spacing: 6) {
                PulseDot(glow: model.geometry?.kind == .bubble)
                Text(title).font(.system(size: 12, weight: .medium))
            }
        }
    }

    @ViewBuilder private var rightWing: some View {
        switch state {
        case .quiet:
            EmptyView()
        case .busy(let dots):
            HStack(spacing: 4) {
                ForEach(Array(dots.enumerated()), id: \.offset) { _, phase in
                    if phase == .working {
                        BreathingDot(color: Color(nsColor: MenuBarIcon.blue))
                    } else {
                        Circle().fill(Color.secondary.opacity(0.55)).frame(width: 7, height: 7)
                    }
                }
            }
        case .done:
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 13))
                .foregroundStyle(Color(nsColor: MenuBarIcon.green))
        case .blocked(_, let detail, let others):
            HStack(spacing: 6) {
                if let detail {
                    Text(detail).font(.system(size: 12)).opacity(0.75)
                }
                if others > 0 {
                    Text("+\(others)")
                        .font(.system(size: 11, weight: .semibold))
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(Capsule().fill(.primary.opacity(0.18)))
                }
            }
        }
    }
}

/// Flush with the screen top; only the bottom corners are rounded.
private struct NotchShape: Shape {
    var radius: CGFloat
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - radius))
        p.addQuadCurve(to: CGPoint(x: r.maxX - radius, y: r.maxY), control: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + radius, y: r.maxY))
        p.addQuadCurve(to: CGPoint(x: r.minX, y: r.maxY - radius), control: CGPoint(x: r.minX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

/// Menu-bar glass in a capsule or rounded panel; follows light and dark mode like the menu bar.
private struct BubbleBackground: View {
    var radius: CGFloat
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        MenuMaterial()
            .clipShape(shape)
            .overlay(shape.strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5))
            .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
    }
}

private struct MenuMaterial: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .menu
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }
    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}

private struct PulseDot: View {
    var glow = false
    var body: some View {
        let orange = Color(nsColor: MenuBarIcon.orange)
        TimelineView(.animation(minimumInterval: 1 / 30)) { context in
            Circle()
                .fill(orange)
                .frame(width: 8, height: 8)
                .shadow(color: orange, radius: glow ? 4 : 0)
                .opacity(0.35 + 0.65 * Breath.level(at: context.date, period: 1.8))
        }
    }
}
