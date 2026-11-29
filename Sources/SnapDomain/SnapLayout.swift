import CoreGraphics

/// Where a window snapped to a zone ends up.
public struct SnapTarget: Equatable, Sendable {
    public var zone: Zone
    /// The window's frame, in Cocoa's global coordinates.
    public var frame: CGRect
    public var displayIndex: Int
    /// The width as a fraction of the display, the full width, or the width that fits against a neighbor.
    public var width: WidthName
    /// It touches a window that was already there.
    public var isAttached: Bool

    public init(zone: Zone, frame: CGRect, displayIndex: Int, width: WidthName, isAttached: Bool = false) {
        self.zone = zone
        self.frame = frame
        self.displayIndex = displayIndex
        self.width = width
        self.isAttached = isAttached
    }
}

/// Everything needed to place a window in one column of one display: the widths it can take, in order, and the
/// neighbors it attaches to. Made when a preview appears; the session then moves between its widths.
///
/// With a gap (`SnapRules.windowGap`), the plan works on cells: the visible frame shrunk by half a gap all round,
/// split into grid widths, and neighbors' edges pushed out by half a gap. A window takes its cell less half a gap on
/// every side, so it ends a whole gap from the screen's edge and from its neighbors, and the widths keep their
/// fractions.
public struct ColumnPlan: Equatable, Sendable {
    public struct Width: Equatable, Sendable {
        /// The cell's width; the window is a gap narrower.
        public var points: CGFloat
        public var name: WidthName
        /// Fills the space up to a neighbor.
        public var fits: Bool
    }

    public var column: Column
    public var display: Display
    public var displayIndex: Int
    /// The neighbors' cell edges: half a gap outside their windows.
    public var neighbors: Neighbors
    /// The visible frame less half a gap all round: where the cells go.
    public var area: CGRect
    /// Half the gap: what each window gives up on every side of its cell.
    public var inset: CGFloat
    /// From narrowest to widest.
    public private(set) var widths: [Width]
    /// The width the preview starts at: the one that fits against neighbors, else `SnapRules.startSpan`.
    public private(set) var startIndex: Int

    public init(column: Column, display: Display, displayIndex: Int, neighbors: Neighbors = Neighbors(),
                rules: SnapRules = SnapRules()) {
        self.column = column
        self.display = display
        self.displayIndex = displayIndex
        let inset = max(rules.windowGap, 0) / 2
        self.inset = inset
        let visible = display.visibleFrame.insetBy(dx: inset, dy: inset)
        self.area = visible
        let neighbors = Neighbors(leftEdge: neighbors.leftEdge.map { $0 + inset },
                                  rightEdge: neighbors.rightEdge.map { $0 - inset })
        self.neighbors = neighbors
        var widths = (rules.minSpan...rules.maxSpan(for: column)).map { span in
            Width(points: (visible.width * CGFloat(span) / CGFloat(rules.gridColumns)).rounded(),
                  name: WidthName(span: span, of: rules.gridColumns), fits: false)
        }
        var startIndex = widths.firstIndex { $0.name == WidthName(span: rules.startSpan, of: rules.gridColumns) } ?? 0

        if let fit = neighbors.fittingWidth(for: column, in: visible), let first = widths.first, let last = widths.last,
           fit >= first.points - rules.attachTolerance, fit <= last.points + rules.attachTolerance {
            let fit = fit.rounded()
            if let near = widths.firstIndex(where: { abs($0.points - fit) <= rules.attachTolerance }) {
                widths[near].points = fit
                widths[near].fits = true
                startIndex = near
            } else {
                let index = widths.firstIndex { $0.points > fit } ?? widths.count
                widths.insert(Width(points: fit, name: .fit, fits: true), at: index)
                startIndex = index
            }
        }
        self.widths = widths
        self.startIndex = startIndex
    }

    /// Which way the pointer goes to make the window wider: the way its free edge moves, so the edge follows the
    /// pointer. 1 is right, -1 left. A side column grows away from its display edge; the center grows away from the
    /// one neighbor it's attached to, and to the right when it's attached to none or to both (it grows both ways).
    public var widerDirection: CGFloat {
        switch column {
        case .left: 1
        case .right: -1
        case .center: neighbors.rightEdge != nil && neighbors.leftEdge == nil ? -1 : 1
        }
    }

    /// The frame for the width at `index` (clamped) and a band of the display's height.
    public func target(widthIndex index: Int, band: Band) -> SnapTarget {
        let width = widths[min(max(index, 0), widths.count - 1)]
        let visible = area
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
        let cell = CGRect(x: x, y: y, width: w, height: height)
        return SnapTarget(zone: Zone(column, band), frame: cell.insetBy(dx: inset, dy: inset),
                          displayIndex: displayIndex, width: width.name, isAttached: attached)
    }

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
