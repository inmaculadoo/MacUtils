import XCTest
@testable import LigeroCore

final class DockPreviewTests: XCTestCase {
    // Bottom Dock on a 1470×956 screen; preview panel 6 pt above an icon.
    let dock = LRect(x: 454, y: 904, width: 562, height: 42)
    let panel = LRect(x: 520, y: 740, width: 300, height: 158)

    func keeps(_ x: Double, _ y: Double, dock: LRect? = nil) -> Bool {
        DockPreviewHover.keepsPreview(mouseX: x, mouseY: y, panel: panel, dock: dock ?? self.dock)
    }

    func testStaysOverPanelDockAndGap() {
        XCTAssertTrue(keeps(670, 800))   // on the panel
        XCTAssertTrue(keeps(670, 925))   // on the Dock icons
        XCTAssertTrue(keeps(670, 901))   // in the 6 pt gap between them
    }

    func testHidesAnywhereElse() {
        XCTAssertFalse(keeps(670, 400))  // moved up into a window
        XCTAssertFalse(keeps(1200, 925)) // beside the Dock
        XCTAssertFalse(keeps(100, 950))
    }

    func testWithoutDockFrameOnlyThePanelCounts() {
        XCTAssertTrue(DockPreviewHover.keepsPreview(mouseX: 670, mouseY: 800, panel: panel, dock: nil))
        XCTAssertFalse(DockPreviewHover.keepsPreview(mouseX: 670, mouseY: 925, panel: panel, dock: nil))
    }
}

final class DockPreviewLayoutTests: XCTestCase {
    func testFewWindowsMakeOneRow() {
        let l = DockPreviewLayout.make(count: 2, maxWidth: 1400)
        XCTAssertEqual(l.columns, 2)
        XCTAssertEqual(l.rows, 1)
        XCTAssertEqual(l.width, 2 * 192 + 10 + 20)
        XCTAssertEqual(l.height, 146 + 20)
        XCTAssertFalse(l.scrolls)
    }

    func testManyWindowsWrapInsteadOfLeavingTheScreen() {
        // 1470 pt screen minus margins: 7 columns of 192 + gaps = 1424 pt fit.
        let l = DockPreviewLayout.make(count: 10, maxWidth: 1430)
        XCTAssertLessThanOrEqual(l.width, 1430)
        XCTAssertEqual(l.columns, 7)
        XCTAssertEqual(l.rows, 2)
    }

    func testTooManyWindowsScrollAfterThreeRows() {
        let l = DockPreviewLayout.make(count: 40, maxWidth: 1000)
        XCTAssertEqual(l.rows, DockPreviewLayout.maxRows)
        XCTAssertTrue(l.scrolls)
    }

    func testNarrowScreenStillShowsOneColumn() {
        let l = DockPreviewLayout.make(count: 3, maxWidth: 100)
        XCTAssertEqual(l.columns, 1)
        XCTAssertEqual(l.rows, 3)
    }
}

final class DockPlacementTests: XCTestCase {
    // Measured on a 1470×956 screen: 28 pt tiles → 42 pt bar 10 pt above the
    // edge; magnified icons (large size 89) reach 108 pt above it.
    func testClearanceCoversMagnifiedIcons() {
        XCTAssertEqual(DockPlacement.clearance(barThickness: 42, magnification: true, largeSize: 89), 112)
        XCTAssertEqual(DockPlacement.clearance(barThickness: 42, magnification: false, largeSize: 89), 52)
    }

    func testLateNotificationAwayFromTheDockIsIgnored() {
        let screen = LRect(x: 0, y: 0, width: 1470, height: 956)
        XCTAssertTrue(DockPlacement.mouseNearDock(mouseX: 700, mouseY: 935, screen: screen, edge: .bottom, clearance: 112))
        XCTAssertFalse(DockPlacement.mouseNearDock(mouseX: 700, mouseY: 500, screen: screen, edge: .bottom, clearance: 112))
        XCTAssertTrue(DockPlacement.mouseNearDock(mouseX: 20, mouseY: 500, screen: screen, edge: .left, clearance: 52))
        XCTAssertFalse(DockPlacement.mouseNearDock(mouseX: 20, mouseY: 500, screen: screen, edge: .right, clearance: 52))
        XCTAssertFalse(DockPlacement.mouseNearDock(mouseX: 2000, mouseY: 935, screen: screen, edge: .bottom, clearance: 112))
    }
}
