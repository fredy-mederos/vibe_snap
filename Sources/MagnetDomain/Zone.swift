import CoreGraphics

// Coordinates in this module are Cocoa's global ones: points, origin at the bottom-left corner of the main display,
// y growing upwards (what NSScreen and NSEvent.mouseLocation use). The platform layer converts at its edges.

/// One display, as snapping needs it.
public struct Display: Equatable, Sendable {
    /// The whole display: where the pointer can go.
    public var frame: CGRect
    /// Without the menu bar and the Dock: where snapped windows go.
    public var visibleFrame: CGRect

    public init(frame: CGRect, visibleFrame: CGRect) {
        self.frame = frame
        self.visibleFrame = visibleFrame
    }
}

/// The column a window snaps into. Widths are counted in columns of a grid (`SnapRules.gridColumns`).
public enum Column: String, CaseIterable, Sendable {
    case left, center, right
}

/// Which part of the display's height the window takes.
public enum Band: String, CaseIterable, Sendable {
    case full, top, bottom
}

/// Where a dragged window would go: a column, and the whole height or one half of it (the corners).
public struct Zone: Equatable, Hashable, Sendable, CustomStringConvertible {
    public var column: Column
    public var band: Band

    public init(_ column: Column, _ band: Band = .full) {
        self.column = column
        self.band = band
    }

    public var description: String { band == .full ? column.rawValue : "\(column.rawValue)-\(band.rawValue)" }
}

/// A display edge the pointer can push against.
public enum Edge: String, Sendable {
    case left, right, top, bottom
}
