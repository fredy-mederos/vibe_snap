import CoreGraphics

/// Converts between Cocoa's global coordinates (origin at the main display's bottom-left, y up) and the ones
/// Accessibility and Quartz events use (origin at its top-left, y down). Both use points; the main display's
/// height is the pivot.
public struct ScreenCoordinates: Equatable, Sendable {
    public var mainDisplayHeight: CGFloat

    public init(mainDisplayHeight: CGFloat) {
        self.mainDisplayHeight = mainDisplayHeight
    }

    public func flipped(_ point: CGPoint) -> CGPoint {
        CGPoint(x: point.x, y: mainDisplayHeight - point.y)
    }

    /// The same rectangle in the other system: works both ways.
    public func flipped(_ rect: CGRect) -> CGRect {
        CGRect(x: rect.minX, y: mainDisplayHeight - rect.maxY, width: rect.width, height: rect.height)
    }
}
