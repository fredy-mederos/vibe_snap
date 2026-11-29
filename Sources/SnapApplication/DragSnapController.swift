import CoreGraphics
import SnapDomain

/// Turns pointer events into snapping: notices when a drag is moving a window, shows the preview while the pointer
/// is at an edge, and moves the window there when the button is released.
///
/// A drag counts as a window drag once the window under the press moves without changing size; anything else
/// (selecting text, resizing, dragging files) is left alone. The window is looked up at the press, before the
/// window server starts moving it. There's no deadline: macOS starts moving a window only after the pointer has
/// travelled a bit, and a slow app's window can lag well behind the pointer.
@MainActor
public final class DragSnapController {
    private let windows: WindowLocating
    private let displays: DisplayProviding
    private let otherWindows: WindowListing
    private let preview: SnapPreviewing
    private let strip: StageManagerStrip?
    private let pointerFence: PointerFencing?
    private var fencedAt: CGFloat?
    private var session: SnapSession
    /// Says what the controller decides and why (the app logs it; snap-lab live prints it).
    public var trace: ((String) -> Void)?

    private enum Phase {
        case idle
        case watching(window: MovableWindow, initial: CGRect)
        case snapping(window: MovableWindow)
        /// Not a window drag, or cancelled: nothing happens until the button is released.
        case ignoring
    }

    private var phase: Phase = .idle
    private var shown: SnapTarget?

    /// `strip` and `pointerFence` keep a window snapping to the left column out of Stage Manager's strip: while
    /// that preview shows, the pointer is held just right of the strip (the width still follows the mouse, which
    /// reports its movement either way). Without them, nothing is held.
    public init(windows: WindowLocating, otherWindows: WindowListing, displays: DisplayProviding,
                preview: SnapPreviewing, strip: StageManagerStrip? = nil, pointerFence: PointerFencing? = nil,
                rules: SnapRules = SnapRules()) {
        self.windows = windows
        self.otherWindows = otherWindows
        self.displays = displays
        self.preview = preview
        self.strip = strip
        self.pointerFence = pointerFence
        self.session = SnapSession(rules: rules)
    }

    /// The room between snapped windows and around them (`SnapRules.windowGap`); takes effect at the next preview.
    public var windowGap: CGFloat {
        get { session.rules.windowGap }
        set { session.rules.windowGap = max(newValue, 0) }
    }

    /// Where the dragged window would snap now; nil when there's no preview.
    public var target: SnapTarget? { session.target }

    /// Whether the current drag is moving a window.
    public var isSnappingDrag: Bool {
        if case .snapping = phase { return true }
        return false
    }

    /// Handling an event slower than this is traced: the pointer events come from the main thread.
    static let slowHandling: Duration = .milliseconds(50)

    public func handle(_ event: PointerEvent) {
        let start = ContinuousClock.now
        process(event)
        let took = ContinuousClock.now - start
        if took > Self.slowHandling { trace?("slow: \(took) handling \(event)") }
    }

    private func process(_ event: PointerEvent) {
        switch event {
        case .down(let point):
            finish(applying: false)
            if let window = windows.window(at: point), let initial = window.frame {
                phase = .watching(window: window, initial: initial)
                trace?("press at \(Self.text(point)): window \(Self.text(initial))")
            } else {
                phase = .ignoring
                trace?("press at \(Self.text(point)): no movable window there")
            }
        case .dragged(let point, let deltaX):
            dragged(to: point, deltaX: deltaX)
        case .up:
            finish(applying: true)
        case .cancel:
            if case .idle = phase { return }
            finish(applying: false)
            phase = .ignoring
        }
    }

    private func dragged(to point: CGPoint, deltaX: CGFloat) {
        switch phase {
        case .idle, .ignoring:
            return
        case .watching(let window, let initial):
            guard let current = window.frame else {
                phase = .ignoring
                trace?("drag: the window's frame can't be read any more")
                return
            }
            let moved = abs(current.minX - initial.minX) > 0.5 || abs(current.minY - initial.minY) > 0.5
            let resized = abs(current.width - initial.width) > 1 || abs(current.height - initial.height) > 1
            if resized {
                phase = .ignoring
                trace?("drag: the window is being resized, not moved")
            } else if moved {
                phase = .snapping(window: window)
                trace?("drag: the window moves along (now \(Self.text(current)))")
                track(point, deltaX: deltaX, window: window)
            }
        case .snapping(let window):
            track(point, deltaX: deltaX, window: window)
        }
    }

    private func track(_ point: CGPoint, deltaX: CGFloat, window: MovableWindow) {
        let target = session.pointerMoved(to: point, deltaX: deltaX, displays: displays.displays) {
            otherWindows.frames(excluding: window)
        }
        fenceStageManagerStrip(for: target)
        guard target != shown else { return }
        shown = target
        trace?(target.map { "preview \($0.zone) \($0.width) at \(Self.text($0.frame)), pointer \(Self.text(point))" }
            ?? "no preview, pointer \(Self.text(point))")
        if let target { preview.show(target) } else { preview.hide() }
    }

    private func finish(applying: Bool) {
        // Drop the fence first: moving the window waits on its app, and the pointer shouldn't wait with it.
        setFence(nil)
        if applying, case .snapping(let window) = phase, let target = session.target {
            window.setFrame(target.frame)
            trace?("release: moved the window to \(Self.text(target.frame)), it's now \(window.frame.map(Self.text) ?? "?")")
        } else if applying, case .snapping = phase {
            trace?("release: no preview, the window stays")
        }
        if shown != nil { preview.hide() }
        shown = nil
        session.reset()
        phase = .idle
    }

    /// Holds the pointer right of Stage Manager's strip while the left column's preview shows on that display. The
    /// strip is measured once, when the preview appears: its thumbnails move about while a window is dragged.
    private func fenceStageManagerStrip(for target: SnapTarget?) {
        guard let target, target.zone.column == .left, displays.displays.indices.contains(target.displayIndex),
              let strip else { return setFence(nil) }
        if fencedAt != nil, shown?.zone.column == .left, shown?.displayIndex == target.displayIndex { return }
        let display = displays.displays[target.displayIndex]
        setFence(strip.width(on: display).map { display.frame.minX + $0 })
    }

    private func setFence(_ minX: CGFloat?) {
        guard minX != fencedAt else { return }
        fencedAt = minX
        pointerFence?.fence(minX: minX)
        if let minX { trace?("Stage Manager is on: the pointer stays right of its strip, at x \(Int(minX))") }
    }

    private static func text(_ point: CGPoint) -> String { "\(Int(point.x)),\(Int(point.y))" }
    private static func text(_ rect: CGRect) -> String {
        "x \(Int(rect.minX)) y \(Int(rect.minY)) w \(Int(rect.width)) h \(Int(rect.height))"
    }
}
