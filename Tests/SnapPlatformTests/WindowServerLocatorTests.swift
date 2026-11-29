import CoreGraphics
import Testing
@testable import SnapPlatform

/// Which window a press lands on, from the window server's list (front to back, Quartz coordinates).
@MainActor
@Suite struct WindowServerLocatorTests {
    typealias Entry = WindowServerLocator.Entry
    let own: pid_t = 1, stageManager: pid_t = 2, finder: pid_t = 3, claude: pid_t = 4, dock: pid_t = 5

    func pick(_ entries: [Entry], at point: CGPoint) -> Entry? {
        WindowServerLocator.pick(entries, at: point, ownPID: own, stageManagerPID: stageManager)
    }

    @Test func aPressFindsTheFrontmostNormalWindow() {
        let back = Entry(number: 10, pid: claude, layer: 0, bounds: CGRect(x: 0, y: 0, width: 2000, height: 1200))
        let front = Entry(number: 11, pid: finder, layer: 0, bounds: CGRect(x: 500, y: 300, width: 800, height: 600))
        #expect(pick([front, back], at: CGPoint(x: 600, y: 400))?.number == 11)
        #expect(pick([front, back], at: CGPoint(x: 100, y: 100))?.number == 10)
    }

    @Test func panelsTheDockAndVibeSnapItselfDontCount() {
        let dock = Entry(number: 15, pid: dock, layer: 20, bounds: CGRect(x: 0, y: 0, width: 3440, height: 1440))
        let preview = Entry(number: 20, pid: own, layer: 0, bounds: CGRect(x: 0, y: 0, width: 1147, height: 1407))
        let hidden = Entry(number: 21, pid: finder, layer: 0, bounds: CGRect(x: 0, y: 0, width: 900, height: 900),
                           alpha: 0)
        let window = Entry(number: 42, pid: claude, layer: 0, bounds: CGRect(x: 0, y: 0, width: 2000, height: 1300))
        #expect(pick([dock, preview, hidden, window], at: CGPoint(x: 300, y: 300))?.number == 42)
    }

    @Test func aPressOnStageManagersStripFindsNothing() {
        // The thumbnail is drawn by Stage Manager; the app's real window sits shrunk behind it, and a big window
        // further back.
        let thumbnail = Entry(number: 727, pid: stageManager, layer: 0, bounds: CGRect(x: 16, y: 687, width: 116, height: 97))
        let shrunk = Entry(number: 4279, pid: finder, layer: 0, bounds: CGRect(x: 16, y: 687, width: 116, height: 97))
        let behind = Entry(number: 42, pid: claude, layer: 0, bounds: CGRect(x: 0, y: 38, width: 2280, height: 1296))
        #expect(pick([thumbnail, shrunk, behind], at: CGPoint(x: 74, y: 735)) == nil)
        // In some states the thumbnails sit on a higher layer; still nothing.
        var raised = thumbnail
        raised.layer = 19
        #expect(pick([raised, shrunk, behind], at: CGPoint(x: 74, y: 735)) == nil)
        // Beside the strip, the window behind is found as usual.
        #expect(pick([thumbnail, shrunk, behind], at: CGPoint(x: 1000, y: 735))?.number == 42)
    }

    @Test func aBigStageManagerWindowDoesntBlockPresses() {
        let cover = Entry(number: 9, pid: stageManager, layer: 0, bounds: CGRect(x: 0, y: 0, width: 3440, height: 1440))
        let window = Entry(number: 42, pid: claude, layer: 0, bounds: CGRect(x: 0, y: 0, width: 2000, height: 1300))
        #expect(pick([cover, window], at: CGPoint(x: 300, y: 300))?.number == 42)
    }
}
