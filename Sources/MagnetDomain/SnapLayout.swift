import CoreGraphics

/// Where a window snapped to a zone ends up.
public struct SnapTarget: Equatable, Sendable {
    public var zone: Zone
    /// Its width, in grid columns.
    public var span: Int
    public var gridColumns: Int
    /// The window's frame, in Cocoa's global coordinates.
    public var frame: CGRect
    public var displayIndex: Int

    public init(zone: Zone, span: Int, gridColumns: Int, frame: CGRect, displayIndex: Int) {
        self.zone = zone
        self.span = span
        self.gridColumns = gridColumns
        self.frame = frame
        self.displayIndex = displayIndex
    }

    /// The width as a fraction of the display, reduced: "1/3", "5/12", "Full width".
    public var widthLabel: String {
        if span >= gridColumns { return "Full width" }
        let divisor = Self.gcd(span, gridColumns)
        return "\(span / divisor)/\(gridColumns / divisor)"
    }

    private static func gcd(_ a: Int, _ b: Int) -> Int { b == 0 ? max(a, 1) : gcd(b, a % b) }
}

/// Turns a zone and a width in grid columns into a frame inside a display's visible area.
public struct SnapLayout: Sendable {
    public var rules: SnapRules

    public init(rules: SnapRules = SnapRules()) {
        self.rules = rules
    }

    public func target(zone: Zone, span: Int, displayIndex: Int, display: Display) -> SnapTarget {
        let span = min(max(span, rules.minSpan), rules.maxSpan(for: zone.column))
        return SnapTarget(zone: zone, span: span, gridColumns: rules.gridColumns,
                          frame: frame(zone: zone, span: span, in: display.visibleFrame), displayIndex: displayIndex)
    }

    public func frame(zone: Zone, span: Int, in visible: CGRect) -> CGRect {
        let width = (visible.width * CGFloat(span) / CGFloat(rules.gridColumns)).rounded()
        let x: CGFloat = switch zone.column {
        case .left: visible.minX
        case .center: (visible.midX - width / 2).rounded()
        case .right: visible.maxX - width
        }
        let half = (visible.height / 2).rounded()
        let (y, height): (CGFloat, CGFloat) = switch zone.band {
        case .full: (visible.minY, visible.height)
        case .top: (visible.maxY - half, half)
        case .bottom: (visible.minY, visible.height - half)
        }
        return CGRect(x: x, y: y, width: width, height: height)
    }
}
