import AppKit
import ApplicationServices
import SnapApplication
import SnapDomain

/// Another app's window: found and followed through the window server, moved through Accessibility.
///
/// Nothing asks the app anything until the window has to move. Then Accessibility is asked only for the app's list
/// of windows, never for what's inside them: Chrome and Electron apps (Claude, Slack, VS Code…) build a costly
/// accessibility tree for any app that looks inside their windows, and stall for seconds, window drags included.
@MainActor
public final class ServerWindow: MovableWindow {
    public let windowID: CGWindowID
    public let pid: pid_t
    /// Where it was when it was found, to tell it apart from the app's other windows if the window number can't be
    /// read from Accessibility.
    private let initial: CGRect
    private var resolved: AXUIElement??

    init(windowID: CGWindowID, pid: pid_t, frame: CGRect) {
        self.windowID = windowID
        self.pid = pid
        initial = frame
    }

    /// The window server's frame, which follows a drag as it happens; nil once the window is gone.
    public var frame: CGRect? {
        WindowServer.bounds(of: windowID).map(Screens.coordinates.flipped)
    }

    /// Its title, from Accessibility (asks the app).
    public var title: String? { element?.string(kAXTitleAttribute) }

    public func setFrame(_ frame: CGRect) {
        guard let element, element.isSettable(kAXPositionAttribute) else { return }
        let target = Screens.coordinates.flipped(frame)
        // Apps with "enhanced user interface" on (turned on by assistive apps) animate every change, which makes a
        // size-then-position move land in the wrong place. Turn it off while moving, as other window managers do.
        let app = Self.application(pid)
        let enhanced = app.bool("AXEnhancedUserInterface") ?? false
        if enhanced { app.set("AXEnhancedUserInterface", kCFBooleanFalse) }
        defer { if enhanced { app.set("AXEnhancedUserInterface", kCFBooleanTrue) } }

        // Size first (so the move isn't clamped by the old size), then position, then size again (a window
        // moved to another display can only take its size there).
        element.set(kAXSizeAttribute, target.size.axValue)
        element.set(kAXPositionAttribute, target.origin.axValue)
        element.set(kAXSizeAttribute, target.size.axValue)
    }

    /// The window's Accessibility element, looked up the first time it's needed.
    private var element: AXUIElement? {
        if let resolved { return resolved }
        let found = Self.accessibilityWindow(id: windowID, among: Self.application(pid).elements(kAXWindowsAttribute),
                                             near: [initial, frame].compactMap { $0 })
        resolved = .some(found)
        return found
    }

    /// The app's window with this window number; when the number can't be read, the one of the same size nearest
    /// to where the window is or was (Accessibility's position lags behind a drag).
    static func accessibilityWindow(id: CGWindowID, among windows: [AXUIElement], near frames: [CGRect]) -> AXUIElement? {
        if let match = windows.first(where: { WindowServer.windowID(of: $0) == id }) { return match }
        let candidates = windows.compactMap { window -> (AXUIElement, CGFloat)? in
            guard let position = window.point(kAXPositionAttribute), let size = window.size(kAXSizeAttribute) else {
                return nil
            }
            let frame = Screens.coordinates.flipped(CGRect(origin: position, size: size))
            guard let reference = frames.first, abs(frame.width - reference.width) <= 2,
                  abs(frame.height - reference.height) <= 2 else { return nil }
            let distance = frames.map { hypot($0.minX - frame.minX, $0.minY - frame.minY) }.min() ?? .infinity
            return (window, distance)
        }
        return candidates.min { $0.1 < $1.1 }?.0
    }

    private static func application(_ pid: pid_t) -> AXUIElement {
        let app = AXUIElementCreateApplication(pid)
        // A busy app shouldn't freeze Vibe Snap (or the pointer, while the Stage Manager fence is up).
        AXUIElementSetMessagingTimeout(app, 0.3)
        return app
    }
}

/// Finds the window under a point from the window server's list, front to back: the first normal window (layer 0)
/// of another app that covers the point. Reading that list asks no app anything, so a click costs nothing.
///
/// A press on Stage Manager's strip finds nothing: its thumbnails (and the shrunken windows behind them) belong to
/// Stage Manager, which moves them itself when one is dragged onto the desktop. Vibe Snap stays out of that drag.
@MainActor
public struct WindowServerLocator: WindowLocating {
    /// Stage Manager's process draws the strip's thumbnails.
    static let stageManagerBundleID = "com.apple.WindowManager"
    /// Stage Manager windows at least this big aren't thumbnails, so they don't stop a press.
    static let thumbnailLimit = CGSize(width: 500, height: 500)

    public init() {}

    public func window(at point: CGPoint) -> MovableWindow? {
        serverWindow(at: point)
    }

    public func serverWindow(at point: CGPoint) -> ServerWindow? {
        let coordinates = Screens.coordinates
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else { return nil }
        let entries = list.compactMap(Entry.init)
        let stageManager = NSRunningApplication.runningApplications(withBundleIdentifier: Self.stageManagerBundleID)
            .first?.processIdentifier
        guard let hit = Self.pick(entries, at: coordinates.flipped(point), ownPID: getpid(),
                                  stageManagerPID: stageManager) else { return nil }
        return ServerWindow(windowID: hit.number, pid: hit.pid, frame: coordinates.flipped(hit.bounds))
    }

    /// One window in the window server's list, in Quartz coordinates.
    struct Entry: Equatable {
        var number: CGWindowID
        var pid: pid_t
        var layer: Int
        var bounds: CGRect
        var alpha: Double = 1

        init(number: CGWindowID, pid: pid_t, layer: Int, bounds: CGRect, alpha: Double = 1) {
            self.number = number
            self.pid = pid
            self.layer = layer
            self.bounds = bounds
            self.alpha = alpha
        }

        init?(_ info: [String: Any]) {
            guard let number = info[kCGWindowNumber as String] as? CGWindowID,
                  let pid = info[kCGWindowOwnerPID as String] as? pid_t,
                  let bounds = info[kCGWindowBounds as String] as? NSDictionary,
                  let quartz = CGRect(dictionaryRepresentation: bounds) else { return nil }
            self.init(number: number, pid: pid, layer: info[kCGWindowLayer as String] as? Int ?? 0, bounds: quartz,
                      alpha: info[kCGWindowAlpha as String] as? Double ?? 1)
        }
    }

    /// The window a press at `point` lands on, from `entries` front to back: nil on a Stage Manager thumbnail,
    /// else the frontmost visible normal window of another app.
    static func pick(_ entries: [Entry], at point: CGPoint, ownPID: pid_t, stageManagerPID: pid_t?) -> Entry? {
        for entry in entries where entry.alpha > 0 && entry.bounds.contains(point) {
            if entry.pid == stageManagerPID {
                // A thumbnail stops the press; anything else of Stage Manager's is never a window to snap.
                if entry.bounds.width < thumbnailLimit.width, entry.bounds.height < thumbnailLimit.height { return nil }
                continue
            }
            if entry.layer == 0, entry.pid != ownPID { return entry }
        }
        return nil
    }
}

/// Typed access to Accessibility attributes.
extension AXUIElement {
    func value(_ attribute: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(self, attribute as CFString, &value) == .success ? value : nil
    }

    func string(_ attribute: String) -> String? { value(attribute) as? String }

    func bool(_ attribute: String) -> Bool? { (value(attribute) as? NSNumber)?.boolValue }

    func elements(_ attribute: String) -> [AXUIElement] {
        guard let value = value(attribute), CFGetTypeID(value) == CFArrayGetTypeID() else { return [] }
        return (value as! [AnyObject]).compactMap { item in
            CFGetTypeID(item) == AXUIElementGetTypeID() ? (item as! AXUIElement) : nil
        }
    }

    func element(_ attribute: String) -> AXUIElement? {
        guard let value = value(attribute), CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    func point(_ attribute: String) -> CGPoint? {
        var point = CGPoint.zero
        guard let value = axValue(attribute), AXValueGetValue(value, .cgPoint, &point) else { return nil }
        return point
    }

    func size(_ attribute: String) -> CGSize? {
        var size = CGSize.zero
        guard let value = axValue(attribute), AXValueGetValue(value, .cgSize, &size) else { return nil }
        return size
    }

    private func axValue(_ attribute: String) -> AXValue? {
        guard let value = value(attribute), CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        return (value as! AXValue)
    }

    func isSettable(_ attribute: String) -> Bool {
        var settable: DarwinBoolean = false
        return AXUIElementIsAttributeSettable(self, attribute as CFString, &settable) == .success && settable.boolValue
    }

    @discardableResult
    func set(_ attribute: String, _ value: CFTypeRef) -> Bool {
        AXUIElementSetAttributeValue(self, attribute as CFString, value) == .success
    }
}

extension CGPoint {
    var axValue: AXValue {
        var point = self
        return AXValueCreate(.cgPoint, &point)!
    }
}

extension CGSize {
    var axValue: AXValue {
        var size = self
        return AXValueCreate(.cgSize, &size)!
    }
}
