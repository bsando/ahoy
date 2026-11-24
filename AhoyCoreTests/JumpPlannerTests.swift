import XCTest
import AhoyCore

final class JumpPlannerTests: XCTestCase {
    private let waitingList = JumpStep.openURL("claude://code/needs-input")

    private func script(_ steps: [JumpStep]) -> String? {
        guard case .appleScript(let source)? = steps.first else { return nil }
        return source
    }

    func testDesktopWithSessionIdOpensThatSession() {
        let host = HostInfo(entrypoint: "claude-desktop", hostSessionId: "local_1e99f77d-0220-40e5-96e9-da97e86c1ec0")
        XCTAssertEqual(JumpPlanner.steps(for: host),
                       [.openURL("claude://code/needs-input?session=local_1e99f77d-0220-40e5-96e9-da97e86c1ec0")])
    }

    func testDesktopWithoutIdOpensWaitingList() {
        XCTAssertEqual(JumpPlanner.steps(for: HostInfo(entrypoint: "claude-desktop")), [waitingList])
    }

    func testDesktopMalformedIdFallsBack() {
        for id in ["", "local_", "local_a&b=c", "local_\"x", "abc", "local_" + String(repeating: "a", count: 65)] {
            XCTAssertEqual(JumpPlanner.steps(for: HostInfo(entrypoint: "claude-desktop", hostSessionId: id)),
                           [waitingList], id)
        }
    }

    func testTmuxSelectsPaneThenActivates() {
        let host = HostInfo(tmuxPane: "%3", bundleId: "com.mitchellh.ghostty", tmuxSocket: "/tmp/s")
        XCTAssertEqual(JumpPlanner.steps(for: host), [
            .run(tool: "tmux", arguments: ["-S", "/tmp/s", "select-window", "-t", "%3"]),
            .run(tool: "tmux", arguments: ["-S", "/tmp/s", "select-pane", "-t", "%3"]),
            .activate(bundleId: "com.mitchellh.ghostty"),
        ])
    }

    func testTmuxWithoutSocketOrBundle() {
        XCTAssertEqual(JumpPlanner.steps(for: HostInfo(tmuxPane: "%3")), [
            .run(tool: "tmux", arguments: ["select-window", "-t", "%3"]),
            .run(tool: "tmux", arguments: ["select-pane", "-t", "%3"]),
        ])
    }

    func testITermSelectsSessionByUUID() {
        let steps = JumpPlanner.steps(for: HostInfo(itermSessionId: "w0t1p0:ABC-123"))
        XCTAssertEqual(steps.count, 2)
        XCTAssertTrue(script(steps)?.contains("unique id of s is \"ABC-123\"") ?? false)
        XCTAssertEqual(steps.last, .activate(bundleId: "com.googlecode.iterm2"))
    }

    func testITermScriptEscapesId() {
        let steps = JumpPlanner.steps(for: HostInfo(itermSessionId: "w0:a\"b\\c"))
        XCTAssertTrue(script(steps)?.contains("\"a\\\"b\\\\c\"") ?? false)
    }

    func testTerminalSelectsTabByTTY() {
        let steps = JumpPlanner.steps(for: HostInfo(termProgram: "Apple_Terminal", tty: "/dev/ttys003"))
        XCTAssertTrue(script(steps)?.contains("tty of t is \"/dev/ttys003\"") ?? false)
        XCTAssertEqual(steps.last, .activate(bundleId: "com.apple.Terminal"))
    }

    func testOtherHostActivatesItsApp() {
        let host = HostInfo(termProgram: "vscode", bundleId: "com.microsoft.VSCode")
        XCTAssertEqual(JumpPlanner.steps(for: host), [.activate(bundleId: "com.microsoft.VSCode")])
    }

    func testNothingKnownMeansNoSteps() {
        XCTAssertEqual(JumpPlanner.steps(for: HostInfo()), [])
    }

    func testAppleScriptLiteralEscapes() {
        XCTAssertEqual(JumpPlanner.appleScriptLiteral("a\"b\\c"), "\"a\\\"b\\\\c\"")
    }
}
