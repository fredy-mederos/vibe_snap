import CoreGraphics

/// Follows the pointer during one window drag and says where the window would snap.
///
/// Touching an outer edge shows a preview and locks its column. While it's locked, sideways movement changes the
/// width, one grid column every `SnapRules.pointsPerColumn` points: pulling away from the edge makes the window
/// wider, pushing into it narrower (the pointer doesn't move at the edge, but the mouse still reports how far it
/// was pushed). For the center column, right is wider and left narrower. Sliding along a side edge into a corner
/// picks the top or bottom half. Moving well away from the edge drops the preview.
public struct SnapSession: Sendable {
    public var rules: SnapRules
    public private(set) var target: SnapTarget?

    private struct Lock: Sendable {
        var column: Column
        var displayIndex: Int
        var entry: CGPoint
        /// Sideways movement since the preview appeared, towards a wider window, in points.
        var travel: CGFloat = 0
    }

    private var lock: Lock?

    public init(rules: SnapRules = SnapRules()) {
        self.rules = rules
    }

    /// Feeds one pointer move: where the pointer is now, and how far the mouse moved sideways (positive to the
    /// right), which is not zero when the pointer is pinned against an edge. Returns where the window would snap.
    @discardableResult
    public mutating func pointerMoved(to point: CGPoint, deltaX: CGFloat, displays: [Display]) -> SnapTarget? {
        if var lock, !shouldRelease(lock, at: point, displays: displays) {
            let toWider = lock.column == .right ? -deltaX : deltaX
            let lower = CGFloat(rules.minSpan - rules.startSpan) * rules.pointsPerColumn
            let upper = CGFloat(rules.maxSpan(for: lock.column) - rules.startSpan) * rules.pointsPerColumn
            lock.travel = min(max(lock.travel + toWider, lower), upper)
            self.lock = lock
        } else {
            lock = nil
            if let hit = ZoneDetector(rules: rules).hit(at: point, displays: displays) {
                lock = Lock(column: hit.zone.column, displayIndex: hit.displayIndex, entry: point)
            }
        }
        target = lock.map { makeTarget($0, at: point, displays: displays) }
        return target
    }

    /// Forgets the drag: no preview, nothing locked.
    public mutating func reset() {
        lock = nil
        target = nil
    }

    private func shouldRelease(_ lock: Lock, at point: CGPoint, displays: [Display]) -> Bool {
        guard displays.indices.contains(lock.displayIndex),
              ZoneDetector.displayIndex(containing: point, in: displays) == lock.displayIndex else { return true }
        switch lock.column {
        case .left: return point.x - lock.entry.x > rules.sideReleaseDistance
        case .right: return lock.entry.x - point.x > rules.sideReleaseDistance
        case .center: return lock.entry.y - point.y > rules.centerReleaseDistance
        }
    }

    private func makeTarget(_ lock: Lock, at point: CGPoint, displays: [Display]) -> SnapTarget {
        let display = displays[lock.displayIndex]
        let band: Band = lock.column == .center ? .full : ZoneDetector(rules: rules).band(at: point, in: display.frame)
        let span = rules.startSpan + Int((lock.travel / rules.pointsPerColumn).rounded())
        return SnapLayout(rules: rules).target(zone: Zone(lock.column, band), span: span,
                                               displayIndex: lock.displayIndex, display: display)
    }
}
