import AppKit

/// What to turn off in System Settings, grouped by where it is, with each switch named exactly as Settings names
/// it and whether it's on now.
public struct TilingGuide: Equatable, Sendable {
    public struct Item: Equatable, Sendable {
        /// The switch's label, word for word as System Settings shows it.
        public var name: String
        public var isOn: Bool

        public init(name: String, isOn: Bool) {
            self.name = name
            self.isOn = isOn
        }
    }

    public struct Group: Equatable, Sendable {
        /// Where the switches are: "System Settings", "Desktop & Dock", "Windows".
        public var path: [String]
        public var items: [Item]

        public init(path: [String], items: [Item]) {
            self.path = path
            self.items = items
        }
    }

    public var groups: [Group]

    public init(groups: [Group]) {
        self.groups = groups
    }
}

/// The guide as a menu row: a line on why, then each place in Settings and its switches, one by one, with a dot
/// that's orange while the switch is still on and green once it's off.
@MainActor
public final class TilingGuideView: NSView {
    private static let textWidth = MenuMetrics.width - 2 * MenuMetrics.inset

    public init(guide: TilingGuide) {
        super.init(frame: NSRect(x: 0, y: 0, width: MenuMetrics.width, height: 10))
        var views: [NSView] = [Self.wrapping(L10n.text(.tilingIntro), size: 11, color: .secondaryLabelColor,
                                             width: Self.textWidth)]
        var paths: [NSView] = []
        for group in guide.groups {
            let path = Self.wrapping(L10n.text(.tilingWhere, group.path.joined(separator: " › ")), size: 11,
                                     weight: .semibold, color: .labelColor, width: Self.textWidth)
            views.append(path)
            paths.append(path)
            views += group.items.map(Self.row)
        }
        let stack = NSStackView(views: views)
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 6
        // More room above each place in Settings than between its switches.
        for (index, view) in views.enumerated() where index > 0 && paths.contains(view) {
            stack.setCustomSpacing(10, after: views[index - 1])
        }
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: MenuMetrics.inset),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -MenuMetrics.inset),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 2),
        ])
        frame.size.height = stack.fittingSize.height + 8
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private static func row(_ item: TilingGuide.Item) -> NSView {
        let dot = DotView()
        dot.color = item.isOn ? .systemOrange : .systemGreen
        dot.translatesAutoresizingMaskIntoConstraints = false
        let state = NSTextField(labelWithString: L10n.text(item.isOn ? .tilingOn : .tilingOff))
        state.font = .systemFont(ofSize: 10, weight: .semibold)
        state.textColor = item.isOn ? .systemOrange : .systemGreen
        state.setContentCompressionResistancePriority(.required, for: .horizontal)
        state.setContentHuggingPriority(.required, for: .horizontal)
        let locale = Locale(identifier: L10n.language)
        let quoted = (locale.quotationBeginDelimiter ?? "“") + item.name + (locale.quotationEndDelimiter ?? "”")
        let stateWidth = max(state.fittingSize.width, 1)
        let name = wrapping(quoted, size: 11, color: item.isOn ? .labelColor : .secondaryLabelColor,
                            width: textWidth - 7 - 6 - 8 - stateWidth - 8)

        let row = NSView()
        for view in [dot, name, state] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(view)
        }
        NSLayoutConstraint.activate([
            row.widthAnchor.constraint(equalToConstant: textWidth),
            dot.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 6),
            dot.widthAnchor.constraint(equalToConstant: 7),
            dot.heightAnchor.constraint(equalToConstant: 7),
            dot.topAnchor.constraint(equalTo: name.topAnchor, constant: 4),
            name.leadingAnchor.constraint(equalTo: dot.trailingAnchor, constant: 8),
            name.topAnchor.constraint(equalTo: row.topAnchor),
            name.bottomAnchor.constraint(equalTo: row.bottomAnchor),
            state.leadingAnchor.constraint(greaterThanOrEqualTo: name.trailingAnchor, constant: 8),
            state.trailingAnchor.constraint(equalTo: row.trailingAnchor),
            state.firstBaselineAnchor.constraint(equalTo: name.firstBaselineAnchor),
        ])
        return row
    }

    private static func wrapping(_ text: String, size: CGFloat, weight: NSFont.Weight = .regular, color: NSColor,
                                 width: CGFloat) -> NSTextField {
        let label = NSTextField(wrappingLabelWithString: text)
        label.font = .systemFont(ofSize: size, weight: weight)
        label.textColor = color
        label.preferredMaxLayoutWidth = width
        label.isSelectable = false
        label.translatesAutoresizingMaskIntoConstraints = false
        label.widthAnchor.constraint(lessThanOrEqualToConstant: width).isActive = true
        return label
    }
}
