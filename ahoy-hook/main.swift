import Foundation
import AhoyCore

// Claude Code runs this on every hook event. It must never print to stdout
// and must always exit 0, so an Ahoy bug can never block or alter a session.

let input = FileHandle.standardInput.readDataToEndOfFile()
if let event = HookEvent.decode(input) {
    let store = StateStore()
    let host = HostInfo.from(environment: ProcessInfo.processInfo.environment, tty: parentTTY())
    let action = EventReducer.reduce(event, existing: store.load(event.sessionId), host: host, now: Date())
    try? store.apply(action)
}
exit(0)
