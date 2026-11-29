import CoreGraphics
import Testing
import SnapApplication
import SnapDomain

// Fakes for the ports: a window that moves only when the test says so, a preview that records what it showed.

@MainActor
final class FakeWindow: MovableWindow {
    var current: CGRect?
    private(set) var applied: [CGRect] = []
    /// Runs as the window is moved, before it records the move.
    var onMove: (() -> Void)?

    init(_ frame: CGRect) { current = frame }

    var frame: CGRect? { current }
    func setFrame(_ frame: CGRect) {
        onMove?()
        applied.append(frame)
        current = frame
    }
}

@MainActor
struct FakeLocator: WindowLocating {
    var found: FakeWindow?
    func window(at point: CGPoint) -> MovableWindow? { found }
}

@MainActor
struct FakeWindowList: WindowListing {
    var placed: [CGRect] = []
    func frames(excluding window: MovableWindow) -> [CGRect] { placed }
}

@MainActor
struct FakeDisplays: DisplayProviding {
    var displays: [Display] = [Display(frame: CGRect(x: 0, y: 0, width: 3440, height: 1440),
                                       visibleFrame: CGRect(x: 0, y: 0, width: 3440, height: 1407))]
}

@MainActor
final class FakePreview: SnapPreviewing {
    private(set) var shown: [SnapTarget] = []
    private(set) var hides = 0
    var isVisible = false

    func show(_ target: SnapTarget) {
        shown.append(target)
        isVisible = true
    }

    func hide() {
        hides += 1
        isVisible = false
    }
}

@MainActor
struct FakeStrip: StageManagerStrip {
    var width: CGFloat?
    func width(on display: Display) -> CGFloat? { width }
}

@MainActor
final class FakeFence: PointerFencing {
    private(set) var fences: [CGFloat?] = []
    func fence(minX: CGFloat?) { fences.append(minX) }
}

@MainActor
@Suite struct StageManagerFenceTests {
    let window = FakeWindow(CGRect(x: 800, y: 300, width: 900, height: 700))
    let fence = FakeFence()

    func makeController(strip: CGFloat?) -> DragSnapController {
        DragSnapController(windows: FakeLocator(found: window), otherWindows: FakeWindowList(), displays: FakeDisplays(),
                           preview: FakePreview(), strip: FakeStrip(width: strip), pointerFence: fence)
    }

    func press(_ controller: DragSnapController, thenTo point: CGPoint) {
        controller.handle(.down(CGPoint(x: 1200, y: 990)))
        window.current = window.current?.offsetBy(dx: point.x - 1200, dy: point.y - 990)
        controller.handle(.dragged(point, deltaX: point.x - 1200))
    }

    @Test func theLeftColumnKeepsThePointerOutOfTheStrip() {
        let controller = makeController(strip: 250)
        press(controller, thenTo: CGPoint(x: 0, y: 700))
        #expect(fence.fences == [250])
        // Held at the fence, the mouse still widens the column.
        controller.handle(.dragged(CGPoint(x: 250, y: 700), deltaX: 140))
        #expect(controller.target?.width.description == "1/2")
        controller.handle(.up(CGPoint(x: 250, y: 700)))
        #expect(fence.fences == [250, nil])
        #expect(window.applied.last?.minX == 0)
    }

    @Test func theFenceIsDownBeforeTheWindowMoves() {
        // Moving the window waits on its app; the pointer mustn't be held (by an active event tap) meanwhile.
        let controller = makeController(strip: 250)
        press(controller, thenTo: CGPoint(x: 0, y: 700))
        var fenceWhileMoving: CGFloat?? = .none
        window.onMove = { [fence] in fenceWhileMoving = .some(fence.fences.last ?? nil) }
        controller.handle(.up(CGPoint(x: 250, y: 700)))
        #expect(fenceWhileMoving == .some(nil))
        #expect(window.applied.count == 1)
    }

    @Test func otherColumnsAndNoStageManagerLeaveThePointerAlone() {
        press(makeController(strip: 250), thenTo: CGPoint(x: 1720, y: 1440))
        #expect(fence.fences.allSatisfy { $0 == nil })
        let fence2 = FakeFence()
        let controller = DragSnapController(windows: FakeLocator(found: window), otherWindows: FakeWindowList(),
                                            displays: FakeDisplays(), preview: FakePreview(),
                                            strip: FakeStrip(width: nil), pointerFence: fence2)
        controller.handle(.down(CGPoint(x: 1200, y: 990)))
        window.current = window.current?.offsetBy(dx: -1200, dy: 0)
        controller.handle(.dragged(CGPoint(x: 0, y: 700), deltaX: -1200))
        #expect(fence2.fences.allSatisfy { $0 == nil })
    }

    @Test func leavingTheLeftColumnLiftsTheFence() {
        let controller = makeController(strip: 250)
        press(controller, thenTo: CGPoint(x: 0, y: 700))
        controller.handle(.cancel)
        #expect(fence.fences == [250, nil])
    }
}

@MainActor
@Suite struct DragSnapControllerTests {
    let window = FakeWindow(CGRect(x: 800, y: 300, width: 900, height: 700))
    let preview = FakePreview()

    func makeController(placed: [CGRect] = []) -> DragSnapController {
        DragSnapController(windows: FakeLocator(found: window), otherWindows: FakeWindowList(placed: placed),
                           displays: FakeDisplays(), preview: preview)
    }

    /// Drags the title bar from `from` to `to` in steps, moving the window along like the window server does.
    /// `lag`: steps the window stays put before it catches up with the pointer, as macOS does at the start of a
    /// drag (and a busy app's window does for longer).
    func drag(_ controller: DragSnapController, from: CGPoint, to: CGPoint, steps: Int = 10, movesWindow: Bool = true,
              lag: Int = 0) {
        controller.handle(.down(from))
        let start = window.current
        var last = from
        for step in 1...steps {
            let t = CGFloat(step) / CGFloat(steps)
            let point = CGPoint(x: from.x + (to.x - from.x) * t, y: from.y + (to.y - from.y) * t)
            if movesWindow, step > lag, let start {
                window.current = start.offsetBy(dx: point.x - from.x, dy: point.y - from.y)
            }
            controller.handle(.dragged(point, deltaX: point.x - last.x))
            last = point
        }
    }

    @Test func aWindowThatStartsMovingLateStillSnaps() {
        let controller = makeController()
        // The pointer travels about 270 pt before the window follows.
        drag(controller, from: CGPoint(x: 1200, y: 990), to: CGPoint(x: 1720, y: 1440), steps: 20, lag: 8)
        #expect(controller.isSnappingDrag)
        #expect(controller.target?.zone == Zone(.center))
        controller.handle(.up(CGPoint(x: 1720, y: 1440)))
        #expect(window.applied.count == 1)
    }

    @Test func droppingAtTheLeftEdgeSnapsTheWindow() {
        let controller = makeController()
        drag(controller, from: CGPoint(x: 1200, y: 990), to: CGPoint(x: 0, y: 990))
        #expect(controller.isSnappingDrag)
        #expect(preview.isVisible)
        #expect(preview.shown.last?.zone == Zone(.left))
        controller.handle(.up(CGPoint(x: 0, y: 990)))
        #expect(window.applied == [CGRect(x: 0, y: 0, width: 1147, height: 1407)])
        #expect(!preview.isVisible)
    }

    @Test func movingSidewaysWhileThePreviewShowsChangesTheWidth() {
        let controller = makeController()
        drag(controller, from: CGPoint(x: 1200, y: 990), to: CGPoint(x: 0, y: 990))
        for _ in 0..<4 { controller.handle(.dragged(CGPoint(x: 0, y: 990), deltaX: -35)) }
        #expect(controller.target?.width.description == "1/6")
        controller.handle(.up(CGPoint(x: 0, y: 990)))
        #expect(window.applied.last?.width == 573)
    }

    @Test func thePreviewOnlyRedrawsWhenItChanges() {
        let controller = makeController()
        drag(controller, from: CGPoint(x: 1200, y: 990), to: CGPoint(x: 0, y: 990))
        let shownBefore = preview.shown.count
        for _ in 0..<5 { controller.handle(.dragged(CGPoint(x: 0, y: 990), deltaX: -1)) }
        #expect(preview.shown.count == shownBefore)
    }

    @Test func droppingAwayFromTheEdgesLeavesTheWindowWhereItIs() {
        let controller = makeController()
        drag(controller, from: CGPoint(x: 1200, y: 990), to: CGPoint(x: 0, y: 990))
        drag(controller, from: CGPoint(x: 0, y: 990), to: CGPoint(x: 1000, y: 800))
        controller.handle(.up(CGPoint(x: 1000, y: 800)))
        #expect(window.applied.isEmpty)
    }

    @Test func dragsThatDontMoveTheWindowAreIgnored() {
        // Selecting text: the pointer reaches the edge, the window stays put.
        let controller = makeController()
        drag(controller, from: CGPoint(x: 1200, y: 600), to: CGPoint(x: 0, y: 600), movesWindow: false)
        #expect(!controller.isSnappingDrag)
        #expect(preview.shown.isEmpty)
        controller.handle(.up(CGPoint(x: 0, y: 600)))
        #expect(window.applied.isEmpty)
    }

    @Test func resizingIsIgnored() {
        let controller = makeController()
        controller.handle(.down(CGPoint(x: 800, y: 300)))
        window.current = CGRect(x: 790, y: 300, width: 910, height: 700)
        controller.handle(.dragged(CGPoint(x: 790, y: 300), deltaX: -10))
        controller.handle(.dragged(CGPoint(x: 0, y: 300), deltaX: -790))
        #expect(preview.shown.isEmpty)
    }

    @Test func noWindowUnderThePressDoesNothing() {
        let controller = DragSnapController(windows: FakeLocator(found: nil), otherWindows: FakeWindowList(),
                                            displays: FakeDisplays(), preview: preview)
        controller.handle(.down(CGPoint(x: 500, y: 500)))
        controller.handle(.dragged(CGPoint(x: 0, y: 500), deltaX: -500))
        controller.handle(.up(CGPoint(x: 0, y: 500)))
        #expect(preview.shown.isEmpty)
    }

    @Test func escapeDropsThePreviewForTheRestOfTheDrag() {
        let controller = makeController()
        drag(controller, from: CGPoint(x: 1200, y: 990), to: CGPoint(x: 0, y: 990))
        controller.handle(.cancel)
        #expect(!preview.isVisible)
        controller.handle(.dragged(CGPoint(x: 0, y: 990), deltaX: -5))
        #expect(!preview.isVisible)
        controller.handle(.up(CGPoint(x: 0, y: 990)))
        #expect(window.applied.isEmpty)
    }

    @Test func theCenterAttachesToAWindowAlreadyOnTheRight() {
        let controller = makeController(placed: [CGRect(x: 2293, y: 0, width: 1147, height: 1407)])
        drag(controller, from: CGPoint(x: 1200, y: 990), to: CGPoint(x: 1720, y: 1440))
        #expect(controller.target?.isAttached == true)
        controller.handle(.up(CGPoint(x: 1720, y: 1440)))
        #expect(window.applied.last == CGRect(x: 1146, y: 0, width: 1147, height: 1407))
    }

    @Test func theTopEdgeCentersTheWindow() {
        let controller = makeController()
        drag(controller, from: CGPoint(x: 1200, y: 990), to: CGPoint(x: 1720, y: 1440))
        controller.handle(.up(CGPoint(x: 1720, y: 1440)))
        #expect(window.applied.last == CGRect(x: 1147, y: 0, width: 1147, height: 1407))
    }
}

@MainActor
final class FakeEvents: PointerEventSource {
    private(set) var handler: (@MainActor (PointerEvent) -> Void)?
    private(set) var starts = 0, stops = 0

    func start(_ handler: @escaping @MainActor (PointerEvent) -> Void) {
        starts += 1
        self.handler = handler
    }

    func stop() {
        stops += 1
        handler = nil
    }
}

@MainActor
final class FakePermission: AccessibilityPermission {
    var granted: Bool
    private(set) var requests = 0
    init(granted: Bool) { self.granted = granted }
    var isGranted: Bool { granted }
    func request() { requests += 1 }
}

@MainActor
final class FakePreferences: PreferencesStoring {
    var isSnappingEnabled = true
    var windowGap: Double = 0
}

@MainActor
@Suite struct SnappingServiceTests {
    let events = FakeEvents()
    let preferences = FakePreferences()

    func makeService(_ permission: FakePermission) -> SnappingService {
        let controller = DragSnapController(windows: FakeLocator(), otherWindows: FakeWindowList(), displays: FakeDisplays(),
                                            preview: FakePreview())
        return SnappingService(events: events, controller: controller, permission: permission, preferences: preferences)
    }

    @Test func theGapIsRememberedAndUsedForTheNextSnap() {
        let window = FakeWindow(CGRect(x: 800, y: 300, width: 900, height: 700))
        let controller = DragSnapController(windows: FakeLocator(found: window), otherWindows: FakeWindowList(),
                                            displays: FakeDisplays(), preview: FakePreview())
        preferences.windowGap = 8
        let service = SnappingService(events: events, controller: controller,
                                      permission: FakePermission(granted: true), preferences: preferences)
        #expect(controller.windowGap == 8)
        service.windowGap = 12
        #expect(preferences.windowGap == 12)
        controller.handle(.down(CGPoint(x: 1200, y: 990)))
        window.current = window.current?.offsetBy(dx: -1200, dy: 0)
        controller.handle(.dragged(CGPoint(x: 0, y: 700), deltaX: -1200))
        controller.handle(.up(CGPoint(x: 0, y: 700)))
        // A third of 3428 pt (the visible width less 6 pt each side), 6 pt inside its cell.
        #expect(window.applied.last == CGRect(x: 12, y: 12, width: 1131, height: 1383))
    }

    @Test func listensWhenOnAndAllowed() {
        let service = makeService(FakePermission(granted: true))
        service.refresh()
        #expect(service.isActive)
        #expect(events.starts == 1)
        service.refresh()
        #expect(events.starts == 1)
    }

    @Test func turningItOffStopsListeningAndIsRemembered() {
        let service = makeService(FakePermission(granted: true))
        service.refresh()
        service.setEnabled(false)
        #expect(!service.isActive)
        #expect(events.stops == 1)
        #expect(!preferences.isSnappingEnabled)
    }

    @Test func waitsForThePermission() {
        let permission = FakePermission(granted: false)
        let service = makeService(permission)
        service.refresh()
        #expect(!service.isActive)
        permission.granted = true
        service.refresh()
        #expect(service.isActive)
    }

    @Test func turningItOnWithoutThePermissionAsksForIt() {
        preferences.isSnappingEnabled = false
        let permission = FakePermission(granted: false)
        let service = makeService(permission)
        service.setEnabled(true)
        #expect(permission.requests == 1)
        #expect(!service.isActive)
    }
}
