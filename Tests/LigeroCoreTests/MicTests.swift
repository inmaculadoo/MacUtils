import XCTest
@testable import LigeroCore

final class MicTests: XCTestCase {
    func testDefaultsAndClearedShortcut() throws {
        let d = MicSettings.default
        XCTAssertTrue(d.shortcut?.isValidGlobalShortcut ?? false)
        XCTAssertTrue(d.showIndicator)
        var s = d
        s.shortcut = nil
        let decoded = try JSONDecoder().decode(MicSettings.self, from: JSONEncoder().encode(s))
        XCTAssertNil(decoded.shortcut)
        XCTAssertEqual(try JSONDecoder().decode(MicSettings.self, from: Data("{}".utf8)), .default)
    }

    func testMuteMethod() {
        XCTAssertEqual(MicMuteMethod.choose(muteSettable: true, volume: 0.5), .muteProperty)
        XCTAssertEqual(MicMuteMethod.choose(muteSettable: false, volume: 0.5), .volume(restoreTo: 0.5))
        // A device already at 0 comes back at a usable level, not silent.
        XCTAssertEqual(MicMuteMethod.choose(muteSettable: false, volume: 0), .volume(restoreTo: 0.75))
        XCTAssertEqual(MicMuteMethod.choose(muteSettable: false, volume: nil), .unsupported)
    }
}
