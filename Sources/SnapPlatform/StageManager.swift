import AppKit
import os
import SnapApplication
import SnapDomain

/// Stage Manager's strip, from its setting (`GloballyEnabled` in `com.apple.WindowManager`) and the thumbnails the
/// WindowManager process draws down the display's left side.
@MainActor
public struct StageManagerStripReader: StageManagerStrip {
    /// The least room kept for the strip (its thumbnails can be mid-animation, or hidden while a window covers
    /// them), and the room kept past the widest thumbnail.
    static let fallbackWidth: CGFloat = 260
    static let margin: CGFloat = 24

    public init() {}

    public func width(on display: Display) -> CGFloat? {
        let on = CFPreferencesCopyAppValue("GloballyEnabled" as CFString, "com.apple.WindowManager" as CFString)
        guard (on as? Bool) == true else { return nil }
        let thumbnails = Self.thumbnailFrames().filter {
            $0.minX >= display.frame.minX - 20 && $0.minX < display.frame.minX + 200
                && $0.maxY > display.frame.minY && $0.minY < display.frame.maxY
        }
        guard let reach = thumbnails.map(\.maxX).max() else { return Self.fallbackWidth }
        return min(max(reach - display.frame.minX + Self.margin, Self.fallbackWidth), 400)
    }

    /// The WindowManager process's windows on screen, in Cocoa coordinates.
    private static func thumbnailFrames() -> [CGRect] {
        guard let manager = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.WindowManager")
            .first?.processIdentifier,
              let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]]
        else { return [] }
        return list.compactMap { info in
            guard (info[kCGWindowOwnerPID as String] as? pid_t) == manager,
                  let bounds = info[kCGWindowBounds as String] as? NSDictionary,
                  let quartz = CGRect(dictionaryRepresentation: bounds), quartz.width < 400 else { return nil }
            return Screens.coordinates.flipped(quartz)
        }
    }
}

/// Holds the pointer right of a line by rewriting drag events before the rest of the system sees them: an active
/// event tap on the session, on only while a fence is up. Needs the Accessibility permission (snapping does).
@MainActor
public final class EventTapPointerFence: PointerFencing {
    /// Read by the tap's callback, which runs on the main run loop.
    nonisolated(unsafe) private static var minX: CGFloat?
    nonisolated(unsafe) private static var tap: CFMachPort?
    private var source: CFRunLoopSource?

    public init() {}

    nonisolated private static let log = Logger(subsystem: "com.fredymederos.VibeSnap", category: "fence")

    public func fence(minX: CGFloat?) {
        Self.minX = minX
        if minX != nil, Self.tap == nil { install() }
        if let tap = Self.tap { CGEvent.tapEnable(tap: tap, enable: minX != nil) }
        Self.log.notice("fence \(minX.map { "up at x \(Int($0))" } ?? "down", privacy: .public)")
    }

    private func install() {
        let mask = (1 << CGEventType.leftMouseDragged.rawValue) | (1 << CGEventType.leftMouseUp.rawValue)
        guard let tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                                          eventsOfInterest: CGEventMask(mask), callback: Self.callback,
                                          userInfo: nil) else { return }
        Self.tap = tap
        let source = CFMachPortCreateRunLoopSource(nil, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        self.source = source
    }

    private static let callback: CGEventTapCallBack = { _, type, event, _ in
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            log.notice("the tap was switched off by the system (\(type == .tapDisabledByTimeout ? "timeout" : "input", privacy: .public))")
            if minX != nil, let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return Unmanaged.passUnretained(event)
        }
        // Quartz and Cocoa share x, so the fence's x needs no flipping.
        if let minX, event.location.x < minX {
            event.location = CGPoint(x: minX, y: event.location.y)
        }
        // The button is up: the drag is over, so the fence goes down here too, even if Vibe Snap never hears of
        // the release. Nothing after it is held.
        if type == .leftMouseUp, minX != nil {
            log.notice("fence down at the button's release")
            minX = nil
            if let tap { CGEvent.tapEnable(tap: tap, enable: false) }
        }
        return Unmanaged.passUnretained(event)
    }
}
