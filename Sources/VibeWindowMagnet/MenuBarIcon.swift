import AppKit

/// The menu bar icon: a small horseshoe magnet, drawn as a template so it follows the menu bar's colors.
enum MenuBarIcon {
    static func make() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.set()
            let center = NSPoint(x: 9, y: 10)
            let radius: CGFloat = 5.2
            // The arch and the legs.
            let arch = NSBezierPath()
            arch.move(to: NSPoint(x: center.x - radius, y: 6.2))
            arch.line(to: NSPoint(x: center.x - radius, y: center.y))
            arch.appendArc(withCenter: center, radius: radius, startAngle: 180, endAngle: 0, clockwise: true)
            arch.line(to: NSPoint(x: center.x + radius, y: 6.2))
            arch.lineWidth = 3.6
            arch.lineCapStyle = .butt
            arch.stroke()
            // The poles, apart from the legs by a thin gap.
            for x in [center.x - radius, center.x + radius] {
                NSBezierPath(rect: NSRect(x: x - 1.8, y: 2, width: 3.6, height: 3.2)).fill()
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = BuildInfo.name
        return image
    }
}
