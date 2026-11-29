import CoreGraphics

/// The edges of windows already on a display that a newly snapped window can attach to.
public struct Neighbors: Equatable, Sendable {
    /// The right edge of the nearest window on the left: a new window's left edge would touch it.
    public var leftEdge: CGFloat?
    /// The left edge of the nearest window on the right: a new window's right edge would touch it.
    public var rightEdge: CGFloat?

    public init(leftEdge: CGFloat? = nil, rightEdge: CGFloat? = nil) {
        self.leftEdge = leftEdge
        self.rightEdge = rightEdge
    }

    /// The width that fills the space up to the neighbors, when there is one: for the left column, up to the window
    /// on its right; for the right column, from the window on its left; for the center, between two windows.
    func fittingWidth(for column: Column, in visible: CGRect) -> CGFloat? {
        switch column {
        case .left: rightEdge.map { $0 - visible.minX }
        case .right: leftEdge.map { visible.maxX - $0 }
        case .center: leftEdge.flatMap { left in rightEdge.map { $0 - left } }
        }
    }
}

/// Finds the windows a new snapped window should attach to: column-like windows (tall, not maximized) on the same
/// display that were placed in columns: against the display's left or right side, or against such a window. A
/// window floating in the middle isn't a neighbor.
public struct NeighborFinder: Sendable {
    public var rules: SnapRules

    public init(rules: SnapRules = SnapRules()) {
        self.rules = rules
    }

    /// `windows`: the frames of the other windows on screen (not the one being dragged), front to back or in any order.
    public func neighbors(for column: Column, on display: Display, among windows: [CGRect]) -> Neighbors {
        let visible = display.visibleFrame
        let minimum = visible.width * CGFloat(rules.minSpan) / CGFloat(rules.gridColumns)
        let columns = placedColumns(among: windows, in: visible)
        switch column {
        case .left:
            // The nearest window to the right that leaves room for the narrowest left column.
            let edges = columns.map(\.minX).filter { $0 >= visible.minX + minimum - rules.touchDistance }
            return Neighbors(rightEdge: edges.min())
        case .right:
            let edges = columns.map(\.maxX).filter { $0 <= visible.maxX - minimum + rules.touchDistance }
            return Neighbors(leftEdge: edges.max())
        case .center:
            let left = columns.filter { $0.midX < visible.midX }.map(\.maxX).max()
            let right = columns.filter { $0.midX > visible.midX }.map(\.minX).min()
            if let left, let right {
                // No room between them for even the narrowest window: attach to neither.
                guard right - left >= minimum - rules.touchDistance else { return Neighbors() }
            }
            return Neighbors(leftEdge: left, rightEdge: right)
        }
    }

    /// The column-like windows chained to the display's sides: touching the left or right side, or touching (edge to
    /// edge) a window that does. With a gap, "touching" means a gap apart.
    func placedColumns(among windows: [CGRect], in visible: CGRect) -> [CGRect] {
        let tolerance = rules.touchDistance
        var remaining = windows.filter { isColumn($0, in: visible) }
        var placed: [CGRect] = []
        var edges: [CGFloat] = [visible.minX, visible.maxX]
        var grew = true
        while grew {
            grew = false
            for (index, frame) in remaining.enumerated().reversed()
            where edges.contains(where: { abs($0 - frame.minX) <= tolerance || abs($0 - frame.maxX) <= tolerance }) {
                placed.append(frame)
                edges += [frame.minX, frame.maxX]
                remaining.remove(at: index)
                grew = true
            }
        }
        return placed
    }

    /// A window that looks like one placed in a column: on this display, at least as tall as `minNeighborHeight` of
    /// it, and not covering (almost) all of its width.
    func isColumn(_ frame: CGRect, in visible: CGRect) -> Bool {
        let overlap = frame.intersection(visible)
        guard !overlap.isNull, overlap.width >= 100 else { return false }
        return overlap.height >= visible.height * rules.minNeighborHeight
            && frame.width <= visible.width * rules.maxNeighborWidth
            && frame.midX >= visible.minX && frame.midX <= visible.maxX
    }
}
