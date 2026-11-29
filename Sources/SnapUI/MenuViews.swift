import AppKit

/// What the menu's header says about snapping.
public enum SnappingStatus: Equatable, Sendable {
    case on, off, needsPermission

    var text: String {
        switch self {
        case .on: L10n.text(.statusOn)
        case .off: L10n.text(.statusOff)
        case .needsPermission: L10n.text(.statusNeedsPermission)
        }
    }

    var color: NSColor {
        switch self {
        case .on: .systemGreen
        case .off: .tertiaryLabelColor
        case .needsPermission: .systemOrange
        }
    }
}

/// The sizes custom menu rows use. Rows are made `width` wide unless the menu is wider (a long item title), then
/// as wide as the menu, so nothing leaves empty room on the right.
public enum MenuMetrics {
    public static let width: CGFloat = 300
    public static let inset: CGFloat = 14
}

/// The top of the menu: the app's icon and name, a status line with a colored dot, and the snapping switch.
@MainActor
public final class MenuHeaderView: NSView {
    private let icon = NSImageView()
    private let title = NSTextField(labelWithString: "")
    /// Wraps to a second line when a language says it at length.
    private let status = NSTextField(wrappingLabelWithString: "")
    private let dot = DotView()
    private let toggle = NSSwitch()
    private let onToggle: (Bool) -> Void

    public init(title: String, icon image: NSImage?, width: CGFloat = MenuMetrics.width,
                onToggle: @escaping (Bool) -> Void) {
        self.onToggle = onToggle
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: 58))
        icon.image = image
        icon.imageScaling = .scaleProportionallyUpOrDown
        self.title.stringValue = title
        self.title.font = .systemFont(ofSize: 13, weight: .semibold)
        status.font = .systemFont(ofSize: 11)
        status.textColor = .secondaryLabelColor
        status.isSelectable = false
        status.maximumNumberOfLines = 2
        // The room between the icon and the switch, less the dot.
        status.preferredMaxLayoutWidth = width - 2 * MenuMetrics.inset - 34 - 10 - 8 - 40 - 12
        toggle.controlSize = .small
        toggle.target = self
        toggle.action = #selector(switched)

        let statusRow = NSStackView(views: [dot, status])
        statusRow.spacing = 5
        let texts = NSStackView(views: [self.title, statusRow])
        texts.orientation = .vertical
        texts.alignment = .leading
        texts.spacing = 2
        for view in [icon, texts, toggle] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        NSLayoutConstraint.activate([
            icon.leadingAnchor.constraint(equalTo: leadingAnchor, constant: MenuMetrics.inset),
            icon.centerYAnchor.constraint(equalTo: centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: 34),
            icon.heightAnchor.constraint(equalToConstant: 34),
            texts.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 10),
            texts.centerYAnchor.constraint(equalTo: centerYAnchor),
            texts.trailingAnchor.constraint(lessThanOrEqualTo: toggle.leadingAnchor, constant: -8),
            toggle.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -MenuMetrics.inset),
            toggle.centerYAnchor.constraint(equalTo: centerYAnchor),
            dot.widthAnchor.constraint(equalToConstant: 7),
            dot.heightAnchor.constraint(equalToConstant: 7),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// Called with the menu's window each time the menu opens with this row in it.
    public var onWindow: ((NSWindow) -> Void)?

    public override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let window { onWindow?(window) }
    }

    public func update(status value: SnappingStatus, isEnabled: Bool) {
        status.stringValue = value.text
        dot.color = value.color
        toggle.state = isEnabled ? .on : .off
    }

    @objc private func switched() {
        onToggle(toggle.state == .on)
    }
}

/// A small filled circle.
@MainActor
final class DotView: NSView {
    var color: NSColor = .tertiaryLabelColor { didSet { needsDisplay = true } }

    override func draw(_ dirtyRect: NSRect) {
        color.setFill()
        NSBezierPath(ovalIn: bounds).fill()
    }
}

/// How to use it, in two short lines with a symbol each, under a tiny picture of the three columns.
@MainActor
public final class MenuHelpView: NSView {
    public init(width: CGFloat = MenuMetrics.width) {
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: 10))
        let rows: [(String, String)] = [
            ("macwindow", L10n.text(.helpDrag)),
            ("arrow.left.and.right", L10n.text(.helpWidth)),
        ]
        let lines = rows.map { symbol, text in Self.row(symbol: symbol, text: text, width: width) }
        let stack = NSStackView(views: [ColumnsPicture()] + lines)
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 6
        stack.setCustomSpacing(10, after: stack.views[0])
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: MenuMetrics.inset),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -MenuMetrics.inset),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            stack.views[0].widthAnchor.constraint(equalToConstant: width - 2 * MenuMetrics.inset),
            stack.views[0].heightAnchor.constraint(equalToConstant: 46),
        ])
        frame.size.height = stack.fittingSize.height + 10
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private static func row(symbol: String, text: String, width: CGFloat) -> NSView {
        let image = NSImageView(image: NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            ?? NSImage(systemSymbolName: "circle", accessibilityDescription: nil)!)
        image.symbolConfiguration = .init(pointSize: 11, weight: .medium)
        image.contentTintColor = .secondaryLabelColor
        image.translatesAutoresizingMaskIntoConstraints = false
        image.widthAnchor.constraint(equalToConstant: 18).isActive = true
        let label = NSTextField(wrappingLabelWithString: text)
        label.isSelectable = false
        label.preferredMaxLayoutWidth = width - 2 * MenuMetrics.inset - 24
        label.font = .systemFont(ofSize: 11)
        label.textColor = .secondaryLabelColor
        let row = NSStackView(views: [image, label])
        row.spacing = 6
        row.alignment = .firstBaseline
        return row
    }
}

/// A wide screen with three columns, the middle one highlighted: what the app does, at a glance.
@MainActor
final class ColumnsPicture: NSView {
    override func draw(_ dirtyRect: NSRect) {
        let screen = bounds.insetBy(dx: 1, dy: 1)
        let outline = NSBezierPath(roundedRect: screen, xRadius: 6, yRadius: 6)
        NSColor.quaternaryLabelColor.withAlphaComponent(0.12).setFill()
        outline.fill()
        NSColor.tertiaryLabelColor.setStroke()
        outline.lineWidth = 1
        outline.stroke()

        let inner = screen.insetBy(dx: 5, dy: 5)
        let gap: CGFloat = 4
        let widths: [CGFloat] = [0.25, 0.45, 0.30].map { ($0 * (inner.width - 2 * gap)).rounded() }
        var x = inner.minX
        for (index, width) in widths.enumerated() {
            let rect = NSRect(x: x, y: inner.minY, width: width, height: inner.height)
            let shape = NSBezierPath(roundedRect: rect, xRadius: 3, yRadius: 3)
            if index == 1 {
                NSColor.controlAccentColor.withAlphaComponent(0.35).setFill()
                shape.fill()
                NSColor.controlAccentColor.setStroke()
                shape.lineWidth = 1.5
                shape.stroke()
                // Resize handles on both sides: the width follows the pointer.
                NSColor.controlAccentColor.setFill()
                for handleX in [rect.minX - 1.5, rect.maxX - 1.5] {
                    NSBezierPath(roundedRect: NSRect(x: handleX, y: rect.midY - 7, width: 3, height: 14),
                                 xRadius: 1.5, yRadius: 1.5).fill()
                }
            } else {
                NSColor.quaternaryLabelColor.setFill()
                shape.fill()
            }
            x += width + gap
        }
    }
}

/// Draws custom menu rows into an image, for checking them without opening the menu (snap-lab menu).
@MainActor
public enum MenuSnapshot {
    /// `gap`: room between rows; real menu items with views touch, so 0 matches the menu.
    public static func png(of views: [NSView], appearance: NSAppearance?, gap: CGFloat = 0) -> Data? {
        let width = views.map(\.frame.width).max() ?? MenuMetrics.width
        let height = views.reduce(0) { $0 + $1.frame.height } + CGFloat(views.count - 1) * gap
        let container = NSView(frame: NSRect(x: 0, y: 0, width: width, height: height))
        container.appearance = appearance
        container.wantsLayer = true
        (appearance ?? NSAppearance.currentDrawing()).performAsCurrentDrawingAppearance {
            container.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
        }
        var y = height
        for view in views {
            y -= view.frame.height
            view.frame.origin = CGPoint(x: 0, y: y)
            container.addSubview(view)
            y -= gap
        }
        container.layoutSubtreeIfNeeded()
        guard let rep = container.bitmapImageRepForCachingDisplay(in: container.bounds) else { return nil }
        container.cacheDisplay(in: container.bounds, to: rep)
        return rep.representation(using: .png, properties: [:])
    }
}
