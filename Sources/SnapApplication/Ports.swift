import CoreGraphics
import SnapDomain

// What the application layer needs from the system. SnapPlatform implements these with Accessibility, AppKit and
// ServiceManagement; tests and snap-lab use fakes. Frames and points are in Cocoa's global coordinates.

/// Another app's window that can be moved and resized.
@MainActor
public protocol MovableWindow: AnyObject {
    /// Where the window is now, following a drag while it happens; nil when its app stopped answering.
    var frame: CGRect? { get }
    func setFrame(_ frame: CGRect)
}

/// Finds the window under a point (the one a mouse press landed on).
@MainActor
public protocol WindowLocating {
    func window(at point: CGPoint) -> MovableWindow?
}

/// The connected displays.
@MainActor
public protocol DisplayProviding {
    var displays: [Display] { get }
}

/// Shows where a dragged window would go.
@MainActor
public protocol SnapPreviewing {
    func show(_ target: SnapTarget)
    func hide()
}

/// Stage Manager's strip of recent windows down a display's left side. Held over it for about a second, a dragged
/// window is taken into the strip when it's let go, whatever an app does afterwards.
@MainActor
public protocol StageManagerStrip {
    /// How far the strip reaches into a display from its left side, in points; nil while Stage Manager is off.
    func width(on display: Display) -> CGFloat?
}

/// Keeps the pointer, as the rest of the system sees it, from going left of a line while a drag goes on.
@MainActor
public protocol PointerFencing {
    /// `minX`: the leftmost x (global) the pointer may take; nil lets it go anywhere again.
    func fence(minX: CGFloat?)
}

/// What the pointer does, system-wide, with the primary button.
public enum PointerEvent: Equatable, Sendable {
    case down(CGPoint)
    /// Where the pointer is, and how far the mouse moved sideways (positive to the right). The movement is reported
    /// even when the pointer is pinned against a display edge.
    case dragged(CGPoint, deltaX: CGFloat)
    case up(CGPoint)
    /// The person asked to drop the preview (Escape).
    case cancel
}

/// Delivers pointer events from every app while started.
@MainActor
public protocol PointerEventSource: AnyObject {
    func start(_ handler: @escaping @MainActor (PointerEvent) -> Void)
    func stop()
}

/// Moving other apps' windows needs the Accessibility permission.
@MainActor
public protocol AccessibilityPermission {
    var isGranted: Bool { get }
    /// Asks macOS to show its prompt (once), or opens the Accessibility settings.
    func request()
}

/// Opening the app when the person logs in.
@MainActor
public protocol LoginItemControlling {
    var isAvailable: Bool { get }
    var isEnabled: Bool { get }
    func setEnabled(_ enabled: Bool) throws
}

/// The person's choices, kept between launches.
@MainActor
public protocol PreferencesStoring: AnyObject {
    var isSnappingEnabled: Bool { get set }
    /// The room between snapped windows, in points (0: none).
    var windowGap: Double { get set }
}

/// The other windows on screen, so a snapped window can attach to the ones already placed.
@MainActor
public protocol WindowListing {
    /// The frames of the normal windows on screen on the current Space, except `window` (the one being dragged).
    func frames(excluding window: MovableWindow) -> [CGRect]
}
