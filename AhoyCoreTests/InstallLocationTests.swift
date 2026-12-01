import XCTest
@testable import AhoyCore

final class InstallLocationTests: XCTestCase {
    func testApplicationsFolders() {
        XCTAssertTrue(InstallLocation.isApplications(bundlePath: "/Applications/Ahoy.app", home: "/Users/me"))
        XCTAssertTrue(InstallLocation.isApplications(bundlePath: "/Users/me/Applications/Ahoy.app", home: "/Users/me"))
    }

    func testEverywhereElse() {
        for path in ["/Volumes/Ahoy/Ahoy.app", "/Users/me/Downloads/Ahoy.app",
                     "/private/var/folders/x/T/AppTranslocation/ABC/d/Ahoy.app", "/Applications-old/Ahoy.app"] {
            XCTAssertFalse(InstallLocation.isApplications(bundlePath: path, home: "/Users/me"), path)
        }
    }
}
