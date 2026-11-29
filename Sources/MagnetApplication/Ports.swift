import CoreGraphics
import MagnetDomain

// What the application layer needs from the system. MagnetPlatform implements these with Accessibility, AppKit and
// ServiceManagement; tests and magnet-lab use fakes. Frames and points are in Cocoa's global coordinates.

/// Another app's window that can be moved and resized.
@MainActor
public protocol MovableWindow: AnyObject {
    /// Where the window is now; nil when its app stopped answering.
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
}

/// macOS's own edge tiling (Desktop & Dock → "Drag windows to screen edges to tile"), which fights with snapping:
/// both show a preview and both move the window on release.
@MainActor
public protocol SystemTilingSetting {
    var isEdgeTilingOn: Bool { get }
    /// Opens the settings where the person can turn it off.
    func openSettings()
}

/// The other windows on screen, so a snapped window can attach to the ones already placed.
@MainActor
public protocol WindowListing {
    /// The frames of the normal windows on screen on the current Space, except `window` (the one being dragged).
    func frames(excluding window: MovableWindow) -> [CGRect]
}
