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

    public init() {}

    public func maxSpan(for column: Column) -> Int {
        column == .center ? maxCenterSpan : maxSideSpan
    }
}
