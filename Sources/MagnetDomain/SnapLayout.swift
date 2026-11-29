import CoreGraphics

/// Where a window snapped to a zone ends up.
public struct SnapTarget: Equatable, Sendable {
    public var zone: Zone
    /// The window's frame, in Cocoa's global coordinates.
    public var frame: CGRect
    public var displayIndex: Int
    /// The width as a fraction of the display ("1/3", "5/12", "Full width"), or "Fit" when it fills the space up
    /// to a neighbor and that's no grid width.
    public var widthLabel: String
    /// It touches a window that was already there.
    public var isAttached: Bool

    public init(zone: Zone, frame: CGRect, displayIndex: Int, widthLabel: String, isAttached: Bool = false) {
        self.zone = zone
        self.frame = frame
        self.displayIndex = displayIndex
        self.widthLabel = widthLabel
        self.isAttached = isAttached
    }
}

/// Everything needed to place a window in one column of one display: the widths it can take, in order, and the
/// neighbors it attaches to. Made when a preview appears; the session then moves between its widths.
public struct ColumnPlan: Equatable, Sendable {
    public struct Width: Equatable, Sendable {
        public var points: CGFloat
        public var label: String
        /// Fills the space up to a neighbor.
        public var fits: Bool
    }

    public var column: Column
    public var display: Display
    public var displayIndex: Int
    public var neighbors: Neighbors
    /// From narrowest to widest.
    public private(set) var widths: [Width]
    /// The width the preview starts at: the one that fits against neighbors, else `SnapRules.startSpan`.
    public private(set) var startIndex: Int

    public init(column: Column, display: Display, displayIndex: Int, neighbors: Neighbors = Neighbors(),
                rules: SnapRules = SnapRules()) {
        self.column = column
        self.display = display
        self.displayIndex = displayIndex
        self.neighbors = neighbors
        let visible = display.visibleFrame
        var widths = (rules.minSpan...rules.maxSpan(for: column)).map { span in
            Width(points: (visible.width * CGFloat(span) / CGFloat(rules.gridColumns)).rounded(),
                  label: Self.label(span: span, of: rules.gridColumns), fits: false)
        }
        var startIndex = widths.firstIndex { $0.label == Self.label(span: rules.startSpan, of: rules.gridColumns) } ?? 0

        if let fit = neighbors.fittingWidth(for: column, in: visible), let first = widths.first, let last = widths.last,
           fit >= first.points - rules.attachTolerance, fit <= last.points + rules.attachTolerance {
            let fit = fit.rounded()
            if let near = widths.firstIndex(where: { abs($0.points - fit) <= rules.attachTolerance }) {
                widths[near].points = fit
                widths[near].fits = true
                startIndex = near
            } else {
                let index = widths.firstIndex { $0.points > fit } ?? widths.count
                widths.insert(Width(points: fit, label: "Fit", fits: true), at: index)
                startIndex = index
            }
        }
        self.widths = widths
        self.startIndex = startIndex
    }

    /// The frame for the width at `index` (clamped) and a band of the display's height.
    public func target(widthIndex index: Int, band: Band) -> SnapTarget {
        let width = widths[min(max(index, 0), widths.count - 1)]
        let visible = display.visibleFrame
        let w = width.points
        var x: CGFloat
        var attached = width.fits
        switch column {
        case .left:
            x = visible.minX
        case .right:
            x = visible.maxX - w
        case .center:
            switch (neighbors.leftEdge, neighbors.rightEdge) {
            case let (left?, right?): x = (left + right) / 2 - w / 2
            case let (left?, nil): x = left; attached = true
            case let (nil, right?): x = right - w; attached = true
            case (nil, nil): x = visible.midX - w / 2
            }
        }
        x = min(max(x.rounded(), visible.minX), visible.maxX - w)
        let half = (visible.height / 2).rounded()
        let (y, height): (CGFloat, CGFloat) = switch band {
        case .full: (visible.minY, visible.height)
        case .top: (visible.maxY - half, half)
        case .bottom: (visible.minY, visible.height - half)
        }
        return SnapTarget(zone: Zone(column, band), frame: CGRect(x: x, y: y, width: w, height: height),
                          displayIndex: displayIndex, widthLabel: width.label, isAttached: attached)
    }

    /// "1/3", "5/12", "Full width".
    static func label(span: Int, of grid: Int) -> String {
        if span >= grid { return "Full width" }
        let divisor = gcd(span, grid)
        return "\(span / divisor)/\(grid / divisor)"
    }

    private static func gcd(_ a: Int, _ b: Int) -> Int { b == 0 ? max(a, 1) : gcd(b, a % b) }
}

/// Places windows without neighbors: a zone and a width in grid columns. For listing zones and showing previews.
public struct SnapLayout: Sendable {
    public var rules: SnapRules

    public init(rules: SnapRules = SnapRules()) {
        self.rules = rules
    }

    public func target(zone: Zone, span: Int, displayIndex: Int, display: Display) -> SnapTarget {
        let plan = ColumnPlan(column: zone.column, display: display, displayIndex: displayIndex, rules: rules)
        let span = min(max(span, rules.minSpan), rules.maxSpan(for: zone.column))
        return plan.target(widthIndex: span - rules.minSpan, band: zone.band)
    }

    public func frame(zone: Zone, span: Int, in visible: CGRect) -> CGRect {
        target(zone: zone, span: span, displayIndex: 0, display: Display(frame: visible, visibleFrame: visible)).frame
    }
}
