import AppKit
import ApplicationServices
import SnapApplication
import SnapDomain

/// Another app's window, reached through Accessibility.
@MainActor
public final class AccessibilityWindow: MovableWindow {
    public let element: AXUIElement
    public let pid: pid_t
    /// Its window-server number, to follow it while it's dragged; nil when the private call fails.
    public let windowID: CGWindowID?

    public init(element: AXUIElement, pid: pid_t) {
        self.element = element
        self.pid = pid
        windowID = WindowServer.windowID(of: element)
    }

    public var title: String? { element.string(kAXTitleAttribute) }

    /// The window server's frame, which follows a drag as it happens; Accessibility's (which only updates when
    /// the drag ends) when the window server doesn't know the window.
    public var frame: CGRect? {
        if let windowID, let bounds = WindowServer.bounds(of: windowID) {
            return Screens.coordinates.flipped(bounds)
        }
        return accessibilityFrame
    }

    /// Where Accessibility says the window is.
    public var accessibilityFrame: CGRect? {
        guard let position = element.point(kAXPositionAttribute), let size = element.size(kAXSizeAttribute) else {
            return nil
        }
        return Screens.coordinates.flipped(CGRect(origin: position, size: size))
    }

    public func setFrame(_ frame: CGRect) {
        let target = Screens.coordinates.flipped(frame)
        // Apps with "enhanced user interface" on (turned on by assistive apps) animate every change, which makes a
        // size-then-position move land in the wrong place. Turn it off while moving, as other window managers do.
        let app = AXUIElementCreateApplication(pid)
        let enhanced = app.bool("AXEnhancedUserInterface") ?? false
        if enhanced { app.set("AXEnhancedUserInterface", kCFBooleanFalse) }
        defer { if enhanced { app.set("AXEnhancedUserInterface", kCFBooleanTrue) } }

        // Size first (so the move isn't clamped by the old size), then position, then size again (a window
        // moved to another display can only take its size there).
        element.set(kAXSizeAttribute, target.size.axValue)
        element.set(kAXPositionAttribute, target.origin.axValue)
        element.set(kAXSizeAttribute, target.size.axValue)
    }
}

/// Finds the window under a point with Accessibility's hit test.
@MainActor
public struct AccessibilityWindowLocator: WindowLocating {
    private let systemWide: AXUIElement

    public init() {
        systemWide = AXUIElementCreateSystemWide()
        // A busy app shouldn't freeze the drag: give up on it quickly.
        AXUIElementSetMessagingTimeout(systemWide, 0.3)
    }

    public func window(at point: CGPoint) -> MovableWindow? {
        accessibilityWindow(at: point)
    }

    public func accessibilityWindow(at point: CGPoint) -> AccessibilityWindow? {
        let position = Screens.coordinates.flipped(point)
        var hit: AXUIElement?
        guard AXUIElementCopyElementAtPosition(systemWide, Float(position.x), Float(position.y), &hit) == .success,
              let hit, let window = Self.window(containing: hit) else { return nil }
        var pid: pid_t = 0
        guard AXUIElementGetPid(window, &pid) == .success, pid != getpid() else { return nil }
        AXUIElementSetMessagingTimeout(window, 0.3)
        guard window.isSettable(kAXPositionAttribute) else { return nil }
        return AccessibilityWindow(element: window, pid: pid)
    }

    /// The window an element belongs to: itself, its window attribute, or the nearest window among its parents.
    static func window(containing element: AXUIElement) -> AXUIElement? {
        if element.string(kAXRoleAttribute) == kAXWindowRole as String { return element }
        if let window = element.element(kAXWindowAttribute) { return window }
        var current = element
        for _ in 0..<32 {
            guard let parent = current.element(kAXParentAttribute) else { return nil }
            if parent.string(kAXRoleAttribute) == kAXWindowRole as String { return parent }
            current = parent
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
