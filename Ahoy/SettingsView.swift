import SwiftUI
import ServiceManagement
import AhoyCore

struct SettingsView: View {
    let updater: Updater
    @AppStorage("settingsTab") private var tab = "general"

    var body: some View {
        TabView(selection: $tab) {
            GeneralTab(updater: updater).tabItem { Label("General", systemImage: "gearshape") }.tag("general")
            NotchTab().tabItem { Label("Notch", systemImage: "rectangle.topthird.inset.filled") }.tag("notch")
            SessionsTab().tabItem { Label("Sessions", systemImage: "list.bullet") }.tag("sessions")
            ClaudeCodeTab().tabItem { Label("Claude Code", systemImage: "terminal") }.tag("claudeCode")
        }
        .frame(width: 460)
    }
}

private struct GeneralTab: View {
    @Bindable var updater: Updater
    @AppStorage(AhoySettings.nameByKey) private var nameBy = NameBy.title
    @State private var openAtLogin = LoginItem.isEnabled
    @State private var loginProblem: String?

    var body: some View {
        Form {
            Section {
                // A plain binding, not onChange: flipping the toggle back after a failure must not
                // run a second register or unregister that undoes the first and hides the reason.
                Toggle("Open Ahoy at login", isOn: Binding(get: { openAtLogin }, set: { on in
                    loginProblem = LoginItem.set(on)
                    openAtLogin = LoginItem.isEnabled
                }))
                if let loginProblem {
                    HStack {
                        Text(loginProblem).font(.callout).foregroundStyle(.secondary)
                        Spacer()
                        Button("Open Login Items") { SMAppService.openSystemSettingsLoginItems() }
                    }
                }
            }
            Section {
                Picker("Name sessions by", selection: $nameBy) {
                    Text("Session title").tag(NameBy.title)
                    Text("Folder name").tag(NameBy.folder)
                    Text("Both").tag(NameBy.both)
                }
            }
            Section {
                LabeledContent("Ahoy", value: Updater.version)
                Toggle("Automatically check for updates", isOn: $updater.automaticallyChecks)
                Button("Check for Updates…") { updater.checkForUpdates() }
                    .disabled(!updater.canCheckForUpdates)
            }
        }
        .formStyle(.grouped)
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct NotchTab: View {
    @AppStorage(AhoySettings.showOnKey) private var showOn = ScreenChoice.every
    @AppStorage(AhoySettings.quietDotsKey) private var quietDots = false
    @AppStorage(AhoySettings.hoverMarksSeenKey) private var hoverMarksSeen = true
    @AppStorage(AhoySettings.clickOpensKey) private var clickOpens = ClickOpens.longestWaiting
    @AppStorage(AhoySettings.ignoreViewedKey) private var ignoreViewed = true
    @AppStorage(AhoySettings.vsCodeInFrontIsViewedKey) private var vsCodeInFront = false

    var body: some View {
        Form {
            Section {
                Picker("Show on", selection: $showOn) {
                    Text("Every screen").tag(ScreenChoice.every)
                    Text("Main screen").tag(ScreenChoice.main)
                    Text("Screen with the notch").tag(ScreenChoice.notchOnly)
                    Text("Nowhere (menu bar only)").tag(ScreenChoice.nowhere)
                }
                Toggle("Show working sessions as dots while quiet", isOn: $quietDots)
            }
            Section {
                Toggle("Hovering marks done sessions as seen", isOn: $hoverMarksSeen)
                Picker("Clicking opens", selection: $clickOpens) {
                    Text("Session waiting longest").tag(ClickOpens.longestWaiting)
                    Text("Most recent").tag(ClickOpens.mostRecent)
                }
            }
            Section {
                Toggle("Don't flag the session I'm looking at", isOn: $ignoreViewed)
                Toggle("Treat VS Code sessions as seen while VS Code is in front", isOn: $vsCodeInFront)
                    .padding(.leading, 20)
                    .disabled(!ignoreViewed)
            } footer: {
                Text("VS Code doesn't say which window you're in, so this hides every VS Code session while it's in front.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct SessionsTab: View {
    @AppStorage(AhoySettings.doneMinutesKey) private var doneMinutes = 30
    @AppStorage(AhoySettings.sweepHoursKey) private var sweepHours = 24
    @AppStorage(AhoySettings.showWorkingKey) private var showWorking = true
    @AppStorage(AhoySettings.showIdleKey) private var showIdle = true
    @AppStorage(AhoySettings.showElapsedKey) private var showElapsed = true

    var body: some View {
        Form {
            Section {
                Picker("Done sessions stay green for", selection: $doneMinutes) {
                    ForEach(AhoySettings.doneMinuteChoices, id: \.self) { Text("\($0) min").tag($0) }
                }
                Picker("Remove idle sessions after", selection: $sweepHours) {
                    ForEach(AhoySettings.sweepHourChoices, id: \.self) { hours in
                        Text(hours == 72 ? "3 days" : "\(hours) hour\(hours == 1 ? "" : "s")").tag(hours)
                    }
                }
            }
            Section {
                Toggle("Show working sessions", isOn: $showWorking)
                Toggle("Show idle sessions", isOn: $showIdle)
                Toggle("Show time in each state", isOn: $showElapsed)
            } footer: {
                Text("Blocked and done sessions always show.").font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct ClaudeCodeTab: View {
    @State private var status = HookSetup.status()

    var body: some View {
        Form {
            Section {
                HStack {
                    switch status {
                    case .installed:
                        Label("Hooks installed", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                        Spacer()
                        Button("Remove") { HookSetup.uninstall(); status = HookSetup.status() }
                    case .notInstalled:
                        Label("Hooks not installed", systemImage: "circle.dashed")
                        Spacer()
                        Button("Install…") { HookSetup.install(); status = HookSetup.status() }
                    case .stale:
                        Label("Hooks point at a moved app", systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(Color(nsColor: MenuBarIcon.orange))
                        Spacer()
                        Button("Repair") { HookSetup.install(); status = HookSetup.status() }
                    }
                }
            } footer: {
                Text("Ahoy adds one entry per hook event to ~/.claude/settings.json.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { status = HookSetup.status() }
    }
}
