import AppKit
import ApplicationServices

/// The private call every window manager uses to get an Accessibility window's window-server number. It's been
/// stable for many macOS versions; callers fall back to Accessibility (or to matching frames) when it fails.
@_silgen_name("_AXUIElementGetWindow")
private func axUIElementGetWindow(_ element: AXUIElement, _ windowID: UnsafeMutablePointer<CGWindowID>) -> AXError

/// What the window server knows about a window. It follows a window while it's being dragged; Accessibility
/// reports the old position until the drag ends (the app only hears about the move then).
enum WindowServer {
    static func windowID(of element: AXUIElement) -> CGWindowID? {
        var id: CGWindowID = 0
        return axUIElementGetWindow(element, &id) == .success && id != 0 ? id : nil
    }

    /// The window's frame in Quartz coordinates (top-left origin), right now.
    static func bounds(of id: CGWindowID) -> CGRect? {
        // The array holds raw window numbers, not objects: a Swift array bridged to CFArray would box them.
        var values: [UnsafeRawPointer?] = [UnsafeRawPointer(bitPattern: UInt(id))]
        guard let ids = CFArrayCreate(nil, &values, 1, nil),
              let list = CGWindowListCreateDescriptionFromArray(ids) as? [[String: Any]],
              let bounds = list.first?[kCGWindowBounds as String] as? NSDictionary else { return nil }
        return CGRect(dictionaryRepresentation: bounds)
    }
}
