import AppKit
import MagnetApplication
import MagnetDomain

/// The connected displays, from NSScreen.
@MainActor
public struct Screens: DisplayProviding {
    public init() {}

    public var displays: [Display] {
        NSScreen.screens.map { Display(frame: $0.frame, visibleFrame: $0.visibleFrame) }
    }

    /// Cocoa ↔ Accessibility conversion for the current main display.
    public static var coordinates: ScreenCoordinates {
        ScreenCoordinates(mainDisplayHeight: NSScreen.screens.first?.frame.height ?? 0)
    }
}
