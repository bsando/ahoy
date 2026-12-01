import XCTest
@testable import AhoyCore

final class SettingsFileTests: XCTestCase {
    func testWriteCreatesMissingFolder() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let file = SettingsFile(url: root.appendingPathComponent("new/.claude/settings.json"))
        try file.update { _ in ["a": 1] }
        XCTAssertEqual(try file.read()["a"] as? Int, 1)
    }
}
