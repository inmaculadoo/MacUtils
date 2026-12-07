/// When the Dock preview panel should stay on screen (SPEC §4.6).
public enum DockPreviewHover {
    /// True while the mouse is over the panel or the Dock's icon list, or in
    /// the small gap between them. Everything is in top-left coordinates.
    public static func keepsPreview(mouseX: Double, mouseY: Double, panel: LRect, dock: LRect?,
                                    margin: Double = 8) -> Bool {
        if panel.insetBy(-margin).contains(x: mouseX, y: mouseY) { return true }
        guard let dock else { return false }
        return dock.insetBy(-margin).contains(x: mouseX, y: mouseY)
    }
}

/// Size of the Dock preview grid, computed up front so the panel gets its
/// final size before SwiftUI has laid the new windows out (asking the view
/// for its fitting size right after a change returned the previous app's).
public struct DockPreviewLayout: Equatable, Sendable {
    public static let cellWidth: Double = 192    // 180 pt thumbnail + 6 pt padding each side
    public static let cellHeight: Double = 146   // 110 pt thumbnail + title row + padding
    public static let spacing: Double = 10
    public static let inset: Double = 10
    /// Never more rows than this; extra windows scroll.
    public static let maxRows = 3

    public var columns: Int
    public var rows: Int
    public var width: Double
    public var height: Double
    /// More windows than fit: the grid scrolls vertically.
    public var scrolls: Bool

    /// `count` windows in a panel at most `maxWidth` wide (the screen minus a
    /// margin). Rows are filled left to right.
    public static func make(count: Int, maxWidth: Double) -> DockPreviewLayout {
        let n = max(1, count)
        let fit = Int((maxWidth - 2 * inset + spacing) / (cellWidth + spacing))
        let columns = max(1, min(n, fit))
        let neededRows = (n + columns - 1) / columns
        let rows = min(neededRows, maxRows)
        let width = Double(columns) * cellWidth + Double(columns - 1) * spacing + 2 * inset
        let height = Double(rows) * cellHeight + Double(rows - 1) * spacing + 2 * inset
        return DockPreviewLayout(columns: columns, rows: rows, width: width, height: height,
                                 scrolls: neededRows > maxRows)
    }
}

/// Where the Dock is once it has finished showing (SPEC §4.6). The preview
/// was placed from the hovered icon's frame, read while an auto-hiding Dock
/// was still sliding in: it landed on top of the icons, covered them, and
/// the Dock stopped reporting the icon under the mouse.
public enum DockPlacement {
    public enum Edge: String, Sendable { case bottom, left, right }

    /// Gap between the screen edge and the Dock bar.
    public static let margin: Double = 10

    /// Distance from the screen edge that the shown Dock covers, magnified
    /// icons included. `barThickness` is the icon list's thickness (42 pt for
    /// a 28 pt tile); magnified icons stand ~15 % taller than `largeSize`.
    public static func clearance(barThickness: Double, magnification: Bool, largeSize: Double) -> Double {
        margin + max(barThickness, magnification ? (largeSize * 1.15).rounded() : 0)
    }

    /// Whether the mouse is still where the Dock is (within `clearance` of
    /// its edge, plus a little), on the display `screen` (top-left coords).
    /// A late "hovered icon changed" while the mouse is elsewhere is ignored.
    public static func mouseNearDock(mouseX x: Double, mouseY y: Double, screen: LRect,
                                     edge: Edge, clearance: Double, slack: Double = 12) -> Bool {
        guard screen.contains(x: x, y: y) || (x >= screen.minX && x <= screen.maxX && y >= screen.minY && y <= screen.maxY) else {
            return false
        }
        let reach = clearance + slack
        switch edge {
        case .bottom: return screen.maxY - y <= reach
        case .left: return x - screen.minX <= reach
        case .right: return screen.maxX - x <= reach
        }
    }
}
