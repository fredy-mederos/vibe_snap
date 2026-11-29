import CoreGraphics

/// Follows the pointer during one window drag and says where the window would snap.
///
/// Touching an outer edge shows a preview and locks its column. The preview starts attached to the windows already
/// placed beside that column (see `NeighborFinder`), or at a third. While it's locked, sideways movement steps
/// through the column's widths (grid widths plus the one that fits against neighbors), one every
/// `SnapRules.pointsPerColumn` points: pulling away from the edge makes the window wider, pushing into it narrower
/// (the pointer doesn't move at the edge, but the mouse still reports how far it was pushed). For the center column,
/// the free edge follows the pointer: attached to a window on its right, left is wider; otherwise right is wider
/// (`ColumnPlan.widerDirection`). Sliding along a side edge into a corner picks the top or bottom half. Moving
/// well away from the edge drops the preview.
public struct SnapSession: Sendable {
    public var rules: SnapRules
    public private(set) var target: SnapTarget?

    private struct Lock: Sendable {
        var plan: ColumnPlan
        var entry: CGPoint
        /// Sideways movement since the preview appeared, towards a wider window, in points.
        var travel: CGFloat = 0
    }

    private var lock: Lock?

    public init(rules: SnapRules = SnapRules()) {
        self.rules = rules
    }

    /// Feeds one pointer move: where the pointer is now, and how far the mouse moved sideways (positive to the
    /// right), which is not zero when the pointer is pinned against an edge. `otherWindows` gives the frames of the
    /// other windows on screen; it's only asked when a preview appears. Returns where the window would snap.
    @discardableResult
    public mutating func pointerMoved(to point: CGPoint, deltaX: CGFloat, displays: [Display],
                                      otherWindows: () -> [CGRect] = { [] }) -> SnapTarget? {
        if var lock, !shouldRelease(lock, at: point, displays: displays) {
            let toWider = deltaX * lock.plan.widerDirection
            let lower = CGFloat(-lock.plan.startIndex) * rules.pointsPerColumn
            let upper = CGFloat(lock.plan.widths.count - 1 - lock.plan.startIndex) * rules.pointsPerColumn
            lock.travel = min(max(lock.travel + toWider, lower), upper)
            self.lock = lock
        } else {
            lock = nil
            if let hit = ZoneDetector(rules: rules).hit(at: point, displays: displays) {
                let display = displays[hit.displayIndex]
                let neighbors = NeighborFinder(rules: rules).neighbors(for: hit.zone.column, on: display,
                                                                       among: otherWindows())
                let plan = ColumnPlan(column: hit.zone.column, display: display, displayIndex: hit.displayIndex,
                                      neighbors: neighbors, rules: rules)
                lock = Lock(plan: plan, entry: point)
            }
        }
        target = lock.map { makeTarget($0, at: point) }
        return target
    }

    /// Forgets the drag: no preview, nothing locked.
    public mutating func reset() {
        lock = nil
        target = nil
    }

    private func shouldRelease(_ lock: Lock, at point: CGPoint, displays: [Display]) -> Bool {
        guard displays.indices.contains(lock.plan.displayIndex),
              ZoneDetector.displayIndex(containing: point, in: displays) == lock.plan.displayIndex else { return true }
        switch lock.plan.column {
        case .left: return point.x - lock.entry.x > rules.sideReleaseDistance
        case .right: return lock.entry.x - point.x > rules.sideReleaseDistance
        case .center: return lock.entry.y - point.y > rules.centerReleaseDistance
        }
    }

    private func makeTarget(_ lock: Lock, at point: CGPoint) -> SnapTarget {
        let plan = lock.plan
        let band: Band = plan.column == .center ? .full : ZoneDetector(rules: rules).band(at: point, in: plan.display.frame)
        let index = plan.startIndex + Int((lock.travel / rules.pointsPerColumn).rounded())
        return plan.target(widthIndex: index, band: band)
    }
}
