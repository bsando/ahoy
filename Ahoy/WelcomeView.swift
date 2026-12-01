import SwiftUI
import AhoyCore

struct WelcomeView: View {
    let close: () -> Void
    @State private var status = HookSetup.status()
    @State private var openAtLogin = true
    private let inApplications = HookSetup.isInApplications

    private var connected: Bool { status == .installed }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 64, height: 64)
                Text("Welcome to Ahoy").font(.system(size: 20, weight: .bold))
                Text("When a Claude Code session needs you or finishes, Ahoy shows it in the notch.\n\nClick it to jump straight to that session, in the Claude app, Terminal, iTerm or VS\u{00A0}Code.")
                    .font(.system(size: 13)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.bottom, 16)

            if inApplications {
                WelcomeAnimation().padding(.bottom, 18)
            } else {
                moveNote.padding(.bottom, 8)
            }

            Divider()
            step(number: 1, done: connected,
                 title: connected ? "Claude Code connected" : "Connect Claude Code",
                 detail: connected ? "New sessions report to Ahoy. Restart running ones to include them."
                                   : "Adds Ahoy's hook to ~/.claude/settings.json. You'll see the change first.") {
                if connected {
                    Text("Done").font(.system(size: 12, weight: .semibold)).foregroundStyle(Color(nsColor: MenuBarIcon.green))
                } else {
                    Button("Set Up…", action: setUp).buttonStyle(.borderedProminent)
                }
            }
            Divider()
            step(number: 2, done: false, title: "Open Ahoy at login", detail: "So it's there whenever Claude Code is.") {
                Toggle("", isOn: $openAtLogin).labelsHidden().toggleStyle(.checkbox)
            }
            .disabled(!inApplications)
            Divider()

            HStack {
                Text(inApplications ? "Settings are in the Ahoy menu bar icon." : "")
                    .font(.system(size: 11.5)).foregroundStyle(.secondary)
                Spacer()
                footerButton
            }
            .padding(.top, 12)
        }
        .padding(.horizontal, 28)
        .padding(.top, 4)
        .padding(.bottom, 20)
        .frame(width: 590)
    }

    @ViewBuilder private var footerButton: some View {
        if !inApplications {
            Button("Quit Ahoy") { NSApp.terminate(nil) }
        } else if connected {
            Button("Done") {
                _ = LoginItem.set(openAtLogin)
                close()
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.defaultAction)
        } else {
            Button("Not now", action: close)
        }
    }

    private var moveNote: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Move Ahoy to Applications first").font(.system(size: 13, weight: .semibold)).foregroundStyle(.orange)
            Text("Quit Ahoy, drag it into your Applications folder in Finder, then open it from there.")
                .font(.system(size: 11.5)).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 8).fill(.orange.opacity(0.12)))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(.orange.opacity(0.35)))
    }

    private func step(number: Int, done: Bool, title: String, detail: String,
                      @ViewBuilder trailing: () -> some View) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(done ? Color(nsColor: MenuBarIcon.green) : Color.secondary.opacity(0.25))
                if done {
                    Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(.black)
                } else {
                    Text("\(number)").font(.system(size: 11, weight: .semibold))
                }
            }
            .frame(width: 22, height: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .semibold))
                Text(detail).font(.system(size: 11.5)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            trailing()
        }
        .padding(.vertical, 12)
        .opacity(inApplications ? 1 : 0.4)
        .disabled(!inApplications)
    }

    private func setUp() {
        HookSetup.install()
        status = HookSetup.status()
        if connected { _ = LoginItem.set(openAtLogin) }
    }
}
