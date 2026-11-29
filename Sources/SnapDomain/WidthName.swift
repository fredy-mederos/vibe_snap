/// What a snap width is called, without words: a fraction of the display, the whole width, or the width that fits
/// against a neighbor. The UI turns it into text in the person's language.
public enum WidthName: Equatable, Hashable, Sendable, CustomStringConvertible {
    /// `numerator/denominator` of the display's width, already reduced ("1/3", "5/12").
    case fraction(Int, Int)
    case full
    /// Fills the space up to a neighbor, and that's no grid width.
    case fit

    /// `span` grid columns out of `grid`.
    public init(span: Int, of grid: Int) {
        if span >= grid {
            self = .full
        } else {
            let divisor = Self.gcd(span, grid)
            self = .fraction(span / divisor, grid / divisor)
        }
    }

    /// For logs, tests and the lab: "1/3", "Full width", "Fit".
    public var description: String {
        switch self {
        case let .fraction(numerator, denominator): "\(numerator)/\(denominator)"
        case .full: "Full width"
        case .fit: "Fit"
        }
    }

    private static func gcd(_ a: Int, _ b: Int) -> Int { b == 0 ? max(a, 1) : gcd(b, a % b) }
}
