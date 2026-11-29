extension Zone {
    /// Reads a zone's description back: "left", "center", "right-top", "left-bottom"…
    public init?(name: String) {
        let parts = name.lowercased().split(separator: "-").map(String.init)
        guard let first = parts.first, let column = Column(rawValue: first), parts.count <= 2 else { return nil }
        let band = parts.count == 2 ? Band(rawValue: parts[1]) : .full
        guard let band else { return nil }
        self.init(column, band)
    }
}
