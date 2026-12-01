# Ahoy

When a Claude Code session needs you or finishes, Ahoy shows it in the notch.
Click it to jump straight to that session, in the Claude app, Terminal, iTerm or VS Code.

![Ahoy in the notch: sessions in Terminal, iTerm, VS Code and the Claude app finish or ask questions; hovering opens the list, and clicks jump to each session](.github/readme/notch.gif)

## Install

1. Download `Ahoy-<version>.dmg` from [Releases](https://github.com/bsando/ahoy/releases/latest).
2. Open it and drag Ahoy into Applications.
3. Open Ahoy. The welcome window connects it to Claude Code; you'll see the exact change before anything is written.

Or with [Homebrew](https://brew.sh):

```bash
brew install --cask bsando/tap/ahoy-app
```

Needs macOS 14 or later. Ahoy is signed and notarized, and updates itself.

## What it shows

- **Needs you**: a session is waiting on a permission prompt or a question. The notch shows which one and what it's asking.
- **Done**: a session finished its turn. It stays green until you look at it, or for 30 minutes.
- **Working** (optional): a dot per session that's busy, while nothing needs you.

Hover over the notch to see every session. On a screen without a notch, Ahoy shows a small bubble in the same place.

**Where clicking works:** sessions started from any terminal show up in Ahoy. Clicking jumps to the session in the Claude app, Terminal, iTerm and VS Code (including sessions inside tmux in Terminal or iTerm). In other apps the session still shows, but a click does nothing.

## What it changes on your Mac

- **`~/.claude/settings.json`**: Ahoy adds one hook entry per Claude Code event it listens to. Your other settings and hooks are left alone, and the file is backed up first, to `~/Library/Application Support/Ahoy/`. Remove them any time in Settings › Claude Code.
- **Session files**: the hook writes a small status file per session to `~/Library/Application Support/Ahoy/sessions/`. Ahoy also reads session transcripts, and the Claude app's own session list, on your Mac to name sessions and notice when one moves on. Nothing leaves your Mac.
- **Terminal and iTerm**: the first time it needs to, macOS asks whether Ahoy may control Terminal or iTerm. That's how Ahoy finds the right tab to jump to, and tells which session you're already looking at.
- **Network**: Ahoy only goes online to check GitHub for updates, which you can turn off in Settings.

## Settings

Open Settings from the Ahoy menu bar icon. You can choose:

- whether Ahoy opens at login, and checks for updates automatically;
- which screens show Ahoy, or the menu bar icon only;
- whether working sessions show as dots while nothing needs you;
- whether sessions are named by title, folder, or both;
- which session a click opens, and whether hovering marks done sessions as seen;
- not to flag the session you're already looking at, and whether VS Code being in front counts;
- how long done sessions stay green, and when idle sessions are cleared;
- whether working and idle sessions appear, and whether times are shown.

## Uninstall

1. Settings › Claude Code › **Remove**, to take Ahoy's hooks out of `~/.claude/settings.json`.
2. Quit Ahoy and move it to the Trash.
3. Delete `~/Library/Application Support/Ahoy` to remove its session files and settings backups.

## Build from source

```bash
brew install xcodegen
xcodegen generate
xcodebuild -project Ahoy.xcodeproj -scheme Ahoy -destination 'platform=macOS' test
```

Open `Ahoy.xcodeproj` in Xcode to run it. `AhoyCore` holds the logic and its tests; `ahoy-hook` is the small tool Claude Code runs; `Ahoy` is the app.

Maintainers release with `scripts/release.sh <version>`, which needs a Developer ID certificate, a `notarytool` profile, the Sparkle signing key and `create-dmg`. After publishing the release, `scripts/bump-cask.sh <version>` points the Homebrew cask at it.

## Licence

[MIT](LICENSE)
