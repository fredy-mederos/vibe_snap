import AppKit
import Testing
import SnapApplication
@testable import SnapUI

/// The menu's custom rows take the width they're given, so they fill a menu that a long item made wider.
@MainActor
@Suite(.serialized) struct MenuRowsTests {
    let guide = TilingGuide(groups: [TilingGuide.Group(
        path: ["System Settings", "Desktop & Dock", "Windows"],
        items: [TilingGuide.Item(option: .edgeTiling, name: "Drag windows to left or right edge of screen to tile",
                                 isOn: true)])])

    @Test func rowsFillTheWidthTheyAreGiven() {
        let header = MenuHeaderView(title: "Vibe Snap", icon: nil, width: 360) { _ in }
        let help = MenuHelpView(width: 360)
        let rows = TilingGuideRows.make(guide, settingsApp: "System Settings", width: 360) { _ in }
        for view in [header, help] + rows { #expect(view.frame.width == 360) }
    }

    @Test func rowsDefaultToTheMenusWidth() {
        let rows = [MenuHeaderView(title: "Vibe Snap", icon: nil) { _ in }, MenuHelpView()]
            + TilingGuideRows.make(guide, settingsApp: "System Settings") { _ in }
        for view in rows { #expect(view.frame.width == MenuMetrics.width) }
    }

    @Test func aWiderRowWrapsIntoFewerLines() {
        let narrow = TilingGuideRows.make(guide, settingsApp: "System Settings") { _ in }
        let wide = TilingGuideRows.make(guide, settingsApp: "System Settings", width: 600) { _ in }
        // The switch row: its name is long enough to wrap in a narrow menu.
        #expect(wide.last!.frame.height < narrow.last!.frame.height)
    }
}
