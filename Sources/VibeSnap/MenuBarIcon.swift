import AppKit

/// The menu bar icon: a wide screen with its middle column filled, drawn as a template so it follows the menu bar's
/// colors.
enum MenuBarIcon {
    static func make() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.set()
            let screen = NSBezierPath(roundedRect: NSRect(x: 1.2, y: 4.2, width: 15.6, height: 9.6), xRadius: 2.2, yRadius: 2.2)
            screen.lineWidth = 1.4
            screen.stroke()
            NSBezierPath(roundedRect: NSRect(x: 6.2, y: 5.9, width: 5.6, height: 6.2), xRadius: 1, yRadius: 1).fill()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = BuildInfo.name
        return image
    }
}
