import CoreGraphics

/// Finds the zone a pointer at a display's edge points to. Only outer edges count: an edge another display touches
/// is where the pointer crosses over, not where it pushes.
///
/// - Left edge: the left column (its top or bottom half near the corners).
/// - Right edge: the right column, the same way.
/// - Top edge: the center column; near the corners, the top half of the left or right column.
/// - Bottom edge: near the corners only, the bottom half of the left or right column.
public struct ZoneDetector: Sendable {
    public var rules: SnapRules

    public init(rules: SnapRules = SnapRules()) {
        self.rules = rules
    }

    public struct Hit: Equatable, Sendable {
        public var zone: Zone
        public var edge: Edge
        public var displayIndex: Int
    }

    public func hit(at point: CGPoint, displays: [Display]) -> Hit? {
        guard let index = Self.displayIndex(containing: point, in: displays) else { return nil }
        let frame = displays[index].frame
        let tolerance = rules.edgeTolerance
        let nudge = tolerance + 2

        let atLeft = point.x <= frame.minX + tolerance
            && Self.displayIndex(containing: CGPoint(x: frame.minX - nudge, y: point.y), in: displays) == nil
        let atRight = point.x >= frame.maxX - 1 - tolerance
            && Self.displayIndex(containing: CGPoint(x: frame.maxX + nudge, y: point.y), in: displays) == nil
        let atTop = point.y >= frame.maxY - 1 - tolerance
            && Self.displayIndex(containing: CGPoint(x: point.x, y: frame.maxY + nudge), in: displays) == nil
        let atBottom = point.y <= frame.minY + tolerance
            && Self.displayIndex(containing: CGPoint(x: point.x, y: frame.minY - nudge), in: displays) == nil

        if atLeft || atRight {
            let column: Column = atLeft ? .left : .right
            return Hit(zone: Zone(column, band(at: point, in: frame)), edge: atLeft ? .left : .right, displayIndex: index)
        }
        if atTop || atBottom {
            let corner = frame.width * rules.cornerFraction
            let side: Column? = point.x <= frame.minX + corner ? .left : point.x >= frame.maxX - corner ? .right : nil
            let edge: Edge = atTop ? .top : .bottom
            if let side { return Hit(zone: Zone(side, atTop ? .top : .bottom), edge: edge, displayIndex: index) }
            if atTop { return Hit(zone: Zone(.center), edge: .top, displayIndex: index) }
        }
        return nil
    }

    /// For the left and right columns: the top or bottom half near the corners, else the whole height.
    public func band(at point: CGPoint, in frame: CGRect) -> Band {
        let corner = frame.height * rules.cornerFraction
        if point.y >= frame.maxY - corner { return .top }
        if point.y <= frame.minY + corner { return .bottom }
        return .full
    }

    /// The display under a point. Edges count as inside: the pointer rests on the last row and column of pixels.
    public static func displayIndex(containing point: CGPoint, in displays: [Display]) -> Int? {
        displays.firstIndex { display in
            let frame = display.frame
            return point.x >= frame.minX && point.x <= frame.maxX && point.y >= frame.minY && point.y <= frame.maxY
        }
    }
}
