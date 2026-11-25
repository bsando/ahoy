import SwiftUI
import AhoyCore

@Observable
final class NotchModel {
    var geometry: NotchGeometry?
    var expanded = false
    var showDots = false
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
        PillState.from(blocked: monitor.blocked, done: monitor.done, working: monitor.working, idle: monitor.idle,
                       showDots: model.showDots, title: monitor.title)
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
        return VStack(spacing: 0) {
            notchRow(geometry)
            if expanded {
                SessionSections(monitor: monitor, dark: true)
                    .padding(.horizontal, 16)
                    .padding(.top, 6)
                    .padding(.bottom, 12)
                    .transition(.opacity)
            }
        }
        .frame(width: width)
        .fixedSize(horizontal: false, vertical: true)
        .background(NotchShape(radius: 12).fill(.black))
        .background(GeometryReader { proxy in
            Color.clear
                .onAppear { model.drawnSize = proxy.size }
                .onChange(of: proxy.size) { _, size in model.drawnSize = size }
        })
        .animation(.spring(duration: 0.35, bounce: 0.15), value: state)
        .animation(.spring(duration: 0.3), value: expanded)
    }

    private func notchRow(_ geometry: NotchGeometry) -> some View {
        HStack(spacing: 0) {
            leftWing.frame(maxWidth: .infinity, alignment: .leading)
            Color.clear.frame(width: geometry.notch.width)
            rightWing.frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal, 12)
        .frame(height: geometry.notch.height)
        .foregroundStyle(.white)
        .lineLimit(1)
        .truncationMode(.tail)
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
    }

    @ViewBuilder private var leftWing: some View {
        if case .blocked(let title, _, _) = state {
            HStack(spacing: 6) {
                PulseDot()
                Text(title).font(.system(size: 12, weight: .medium))
            }
        }
    }

    @ViewBuilder private var rightWing: some View {
        switch state {
        case .quiet, .busy:
            EmptyView()
        case .done:
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 13))
                .foregroundStyle(Color(nsColor: MenuBarIcon.green))
        case .blocked(_, let detail, let others):
            HStack(spacing: 6) {
                if let detail {
                    Text(detail).font(.system(size: 12)).foregroundStyle(.white.opacity(0.75))
                }
                if others > 0 {
                    Text("+\(others)")
                        .font(.system(size: 11, weight: .semibold))
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(Capsule().fill(.white.opacity(0.18)))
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

private struct PulseDot: View {
    @State private var bright = false
    var body: some View {
        Circle()
            .fill(Color(nsColor: MenuBarIcon.orange))
            .frame(width: 8, height: 8)
            .opacity(bright ? 1 : 0.35)
            .onAppear { withAnimation(.easeInOut(duration: 0.9).repeatForever()) { bright = true } }
    }
}
