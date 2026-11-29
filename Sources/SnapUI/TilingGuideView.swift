import AppKit
import SnapApplication

/// What to turn off in System Settings, grouped by where it is, with each switch named exactly as Settings names
/// it and whether it's on now.
public struct TilingGuide: Equatable, Sendable {
    public struct Item: Equatable, Sendable {
        public var option: MacTilingOption
        /// The switch's label, word for word as System Settings shows it.
        public var name: String
        public var isOn: Bool

        public init(option: MacTilingOption, name: String, isOn: Bool) {
            self.option = option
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

/// The guide as menu rows: a line on why, then each place in Settings and its switches, one by one. Each switch is
/// a row of its own that opens System Settings right at it.
@MainActor
public enum TilingGuideRows {
    /// One view per menu item, in order. `onOpen` gets the switch the person clicked.
    /// `settingsApp`: System Settings' name as the Mac shows it, for the hint at the end.
    public static func make(_ guide: TilingGuide, settingsApp: String, width: CGFloat = MenuMetrics.width,
                            onOpen: @escaping (MacTilingOption) -> Void) -> [NSView] {
        // The hint right under the intro, in the accent color: the rows below are links, and it should show.
        var rows: [NSView] = [MenuTextRow(L10n.text(.tilingIntro), color: .secondaryLabelColor, width: width),
                              MenuTextRow(L10n.text(.tilingClick, settingsApp), weight: .medium,
                                          color: .controlAccentColor, top: 2, width: width)]
        for group in guide.groups {
            rows.append(MenuTextRow(L10n.text(.tilingWhere, group.path.joined(separator: " › ")), weight: .semibold,
                                    color: .labelColor, top: 6, width: width))
            rows += group.items.map { item in TilingSwitchRow(item, width: width) { onOpen(item.option) } }
        }
        return rows
    }
}

/// A line or two of text the width of the menu.
@MainActor
final class MenuTextRow: NSView {
    init(_ text: String, size: CGFloat = 11, weight: NSFont.Weight = .regular, color: NSColor, top: CGFloat = 2,
         width: CGFloat = MenuMetrics.width) {
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: 10))
        let label = MenuText.wrapping(text, size: size, weight: weight, color: color,
                                      width: width - 2 * MenuMetrics.inset)
        addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: MenuMetrics.inset),
            label.topAnchor.constraint(equalTo: topAnchor, constant: top),
        ])
        frame.size.height = label.fittingSize.height + top + 3
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }
}

/// One switch: a dot that's orange while it's on and green once it's off, its name in quotes, its state, and an
/// arrow. The whole row highlights like a menu item and, clicked, closes the menu and opens Settings at it.
@MainActor
final class TilingSwitchRow: NSView {
    private let onClick: () -> Void
    private var hovering = false { didSet { needsDisplay = true } }

    init(_ item: TilingGuide.Item, width: CGFloat = MenuMetrics.width, onClick: @escaping () -> Void) {
        self.onClick = onClick
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: 10))
        let textWidth = width - 2 * MenuMetrics.inset

        let dot = DotView()
        dot.color = item.isOn ? .systemOrange : .systemGreen
        let state = NSTextField(labelWithString: L10n.text(item.isOn ? .tilingOn : .tilingOff))
        state.font = .systemFont(ofSize: 10, weight: .semibold)
        state.textColor = item.isOn ? .systemOrange : .systemGreen
        let arrow = NSImageView(image: NSImage(systemSymbolName: "arrow.up.forward.app", accessibilityDescription: nil)
            ?? NSImage())
        arrow.symbolConfiguration = .init(pointSize: 11, weight: .regular)
        arrow.contentTintColor = .controlAccentColor
        let locale = Locale(identifier: L10n.language)
        let quoted = (locale.quotationBeginDelimiter ?? "“") + item.name + (locale.quotationEndDelimiter ?? "”")
        let trailing = state.fittingSize.width + 6 + 14
        let name = MenuText.wrapping(quoted, color: item.isOn ? .labelColor : .secondaryLabelColor,
                                     width: textWidth - 7 - 8 - 8 - trailing - 8)

        for view in [dot, state, arrow] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
        }
        for view in [dot, name, state, arrow] as [NSView] { addSubview(view) }
        NSLayoutConstraint.activate([
            dot.leadingAnchor.constraint(equalTo: leadingAnchor, constant: MenuMetrics.inset + 6),
            dot.widthAnchor.constraint(equalToConstant: 7),
            dot.heightAnchor.constraint(equalToConstant: 7),
            dot.topAnchor.constraint(equalTo: name.topAnchor, constant: 4),
            name.leadingAnchor.constraint(equalTo: dot.trailingAnchor, constant: 8),
            name.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            arrow.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -MenuMetrics.inset),
            arrow.centerYAnchor.constraint(equalTo: state.centerYAnchor),
            arrow.widthAnchor.constraint(equalToConstant: 14),
            state.trailingAnchor.constraint(equalTo: arrow.leadingAnchor, constant: -6),
            state.firstBaselineAnchor.constraint(equalTo: name.firstBaselineAnchor),
        ])
        frame.size.height = name.fittingSize.height + 8
        setAccessibilityRole(.button)
        setAccessibilityLabel(quoted)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self))
    }

    override func mouseEntered(with event: NSEvent) { hovering = true }
    override func mouseExited(with event: NSEvent) { hovering = false }

    override func mouseUp(with event: NSEvent) {
        guard bounds.contains(convert(event.locationInWindow, from: nil)) else { return }
        hovering = false
        enclosingMenuItem?.menu?.cancelTracking()
        onClick()
    }

    override func draw(_ dirtyRect: NSRect) {
        guard hovering else { return }
        NSColor.labelColor.withAlphaComponent(0.1).setFill()
        NSBezierPath(roundedRect: bounds.insetBy(dx: 5, dy: 0), xRadius: 5, yRadius: 5).fill()
    }
}

@MainActor
enum MenuText {
    static func wrapping(_ text: String, size: CGFloat = 11, weight: NSFont.Weight = .regular, color: NSColor,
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
