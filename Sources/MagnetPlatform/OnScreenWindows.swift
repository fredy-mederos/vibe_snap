import AppKit
import ApplicationServices
import MagnetApplication

/// The private call every window manager uses to get an Accessibility window's window-server number. It's been
/// stable for many macOS versions; if it ever fails, windows are matched by their frame instead.
@_silgen_name("_AXUIElementGetWindow")
private func axUIElementGetWindow(_ element: AXUIElement, _ windowID: UnsafeMutablePointer<CGWindowID>) -> AXError

/// The normal windows on screen, from the window server's list. Their frames are readable without the Screen
/// Recording permission (only titles would need it, and they aren't used).
@MainActor
public struct OnScreenWindows: WindowListing {
    public init() {}

    public func frames(excluding window: MovableWindow) -> [CGRect] {
        frames(excludingID: (window as? AccessibilityWindow).flatMap(Self.windowID), frame: window.frame)
    }

    /// Every normal window on screen (magnet-lab shows them).
    public func allFrames() -> [CGRect] {
        frames(excludingID: nil, frame: nil)
    }

    private func frames(excludingID excludedID: CGWindowID?, frame excludedFrame: CGRect?) -> [CGRect] {
        let ownPID = getpid()
        let coordinates = Screens.coordinates
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else { return [] }
        return list.compactMap { info in
            guard (info[kCGWindowLayer as String] as? Int) == 0,
                  (info[kCGWindowAlpha as String] as? Double ?? 1) > 0,
                  (info[kCGWindowOwnerPID as String] as? pid_t) != ownPID,
                  let bounds = info[kCGWindowBounds as String] as? NSDictionary,
                  let quartz = CGRect(dictionaryRepresentation: bounds) else { return nil }
            if let excludedID, (info[kCGWindowNumber as String] as? CGWindowID) == excludedID { return nil }
            let frame = coordinates.flipped(quartz)
            if excludedID == nil, let excludedFrame, Self.sameWindow(frame, excludedFrame) { return nil }
            return frame
        }
    }

    static func windowID(of window: AccessibilityWindow) -> CGWindowID? {
        var id: CGWindowID = 0
        return axUIElementGetWindow(window.element, &id) == .success && id != 0 ? id : nil
    }

    /// The window being dragged may have moved a little between the two reads.
    private static func sameWindow(_ a: CGRect, _ b: CGRect) -> Bool {
        abs(a.width - b.width) <= 2 && abs(a.height - b.height) <= 2 && abs(a.minX - b.minX) <= 40 && abs(a.minY - b.minY) <= 40
    }
}
