import CoreGraphics
import MagnetDomain

/// Turns pointer events into snapping: notices when a drag is moving a window, shows the preview while the pointer
/// is at an edge, and moves the window there when the button is released.
///
/// A drag counts as a window drag when the window under the press moves without changing size within the first
/// `detectionDistance` points; anything else (selecting text, resizing, dragging files) is left alone. The window
/// is looked up at the press, before the window server starts moving it.
@MainActor
public final class DragSnapController {
    private let windows: WindowLocating
    private let displays: DisplayProviding
    private let otherWindows: WindowListing
    private let preview: SnapPreviewing
    private var session: SnapSession
    /// How far the pointer may move before the window under it has to have moved along.
    public var detectionDistance: CGFloat = 40

    private enum Phase {
        case idle
        case watching(start: CGPoint, window: MovableWindow, initial: CGRect)
        case snapping(window: MovableWindow)
        /// Not a window drag, or cancelled: nothing happens until the button is released.
        case ignoring
    }

    private var phase: Phase = .idle
    private var shown: SnapTarget?

    public init(windows: WindowLocating, otherWindows: WindowListing, displays: DisplayProviding,
                preview: SnapPreviewing, rules: SnapRules = SnapRules()) {
        self.windows = windows
        self.otherWindows = otherWindows
        self.displays = displays
        self.preview = preview
        self.session = SnapSession(rules: rules)
    }

    /// Where the dragged window would snap now; nil when there's no preview.
    public var target: SnapTarget? { session.target }

    /// Whether the current drag is moving a window.
    public var isSnappingDrag: Bool {
        if case .snapping = phase { return true }
        return false
    }

    public func handle(_ event: PointerEvent) {
        switch event {
        case .down(let point):
            finish(applying: false)
            if let window = windows.window(at: point), let initial = window.frame {
                phase = .watching(start: point, window: window, initial: initial)
            } else {
                phase = .ignoring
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
        case .watching(let start, let window, let initial):
            guard let current = window.frame else {
                phase = .ignoring
                return
            }
            let moved = abs(current.minX - initial.minX) > 0.5 || abs(current.minY - initial.minY) > 0.5
            let resized = abs(current.width - initial.width) > 1 || abs(current.height - initial.height) > 1
            if resized {
                phase = .ignoring
            } else if moved {
                phase = .snapping(window: window)
                track(point, deltaX: deltaX, window: window)
            } else if hypot(point.x - start.x, point.y - start.y) > detectionDistance {
                phase = .ignoring
            }
        case .snapping(let window):
            track(point, deltaX: deltaX, window: window)
        }
    }

    private func track(_ point: CGPoint, deltaX: CGFloat, window: MovableWindow) {
        let target = session.pointerMoved(to: point, deltaX: deltaX, displays: displays.displays) {
            otherWindows.frames(excluding: window)
        }
        guard target != shown else { return }
        shown = target
        if let target { preview.show(target) } else { preview.hide() }
    }

    private func finish(applying: Bool) {
        if applying, case .snapping(let window) = phase, let target = session.target {
            window.setFrame(target.frame)
        }
        if shown != nil { preview.hide() }
        shown = nil
        session.reset()
        phase = .idle
    }
}
