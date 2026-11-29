import CoreGraphics

/// The numbers behind snapping. The defaults are tuned for a wide display; tests use them too.
public struct SnapRules: Equatable, Sendable {
    /// Widths snap to this many columns of the display's visible width (12: thirds, quarters and halves line up).
    public var gridColumns: Int = 12
    /// The width a preview starts at, in grid columns (4 of 12: a third).
    public var startSpan: Int = 4
    /// The narrowest a snapped window gets, in grid columns.
    public var minSpan: Int = 2
    /// The widest a window snapped to the left or the right gets.
    public var maxSideSpan: Int = 9
    /// The widest a centered window gets (the whole width: maximized).
    public var maxCenterSpan: Int = 12
    /// How far the pointer moves sideways, in points, to add or take one grid column.
    public var pointsPerColumn: CGFloat = 70
    /// How close to an edge, in points, the pointer has to be to show a preview.
    public var edgeTolerance: CGFloat = 2
    /// The part of each edge, from the corners, that snaps to a top or bottom half (a fraction of the display's
    /// height for the side edges and of its width for the top and bottom edges).
    public var cornerFraction: CGFloat = 0.15
    /// Moving the pointer this far from the left or right edge drops the preview.
    public var sideReleaseDistance: CGFloat = 420
    /// Moving the pointer this far down from the top edge drops a centered preview.
    public var centerReleaseDistance: CGFloat = 160

    /// How close, in points, a window's edge has to be to a neighbor's to count as touching it, and a fitting width
    /// to a grid width to take the grid width's place.
    public var attachTolerance: CGFloat = 8
    /// The shortest a window can be, as a fraction of the display's height, to count as a neighbor to attach to.
    public var minNeighborHeight: CGFloat = 0.4
    /// The widest it can be, as a fraction of the display's width (wider ones are maximized windows, not neighbors).
    public var maxNeighborWidth: CGFloat = 0.85
    /// The room, in points, between snapped windows, and between them and the screen's edges (0: they touch).
    /// Every window keeps half of it on each side, so two neighbors are a whole gap apart, as is a window from the
    /// screen's edge.
    public var windowGap: CGFloat = 0

    /// How far apart two edges may be and still count as touching: windows placed with a gap are a gap apart.
    public var touchDistance: CGFloat { attachTolerance + windowGap }

    public init() {}

    public func maxSpan(for column: Column) -> Int {
        column == .center ? maxCenterSpan : maxSideSpan
    }
}
