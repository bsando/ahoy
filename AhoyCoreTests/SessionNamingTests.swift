import XCTest
import AhoyCore

final class SessionNamingTests: XCTestCase {
    func testTitle() { XCTAssertEqual(SessionNaming.name(title: "Mac checks", folder: "lampkeep", by: .title), "Mac checks") }
    func testTitleFallsBackToFolder() { XCTAssertEqual(SessionNaming.name(title: nil, folder: "lampkeep", by: .title), "lampkeep") }
    func testFolder() { XCTAssertEqual(SessionNaming.name(title: "Mac checks", folder: "lampkeep", by: .folder), "lampkeep") }
    func testBoth() { XCTAssertEqual(SessionNaming.name(title: "Mac checks", folder: "lampkeep", by: .both), "Mac checks · lampkeep") }
    func testBothWithoutATitle() {
        XCTAssertEqual(SessionNaming.name(title: nil, folder: "lampkeep", by: .both), "lampkeep")
        XCTAssertEqual(SessionNaming.name(title: "", folder: "lampkeep", by: .both), "lampkeep")
    }
    func testBothWhenTheTitleIsTheFolder() { XCTAssertEqual(SessionNaming.name(title: "ahoy", folder: "ahoy", by: .both), "ahoy") }
}
