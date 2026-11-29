import AppKit
import MagnetApplication
import MagnetDomain

/// The translucent rectangle that shows where a dragged window would go, with its width ("1/3") in the middle.
/// It floats above other windows, never takes clicks and follows width changes with a short animation.
@MainActor
public final class SnapPreviewOverlay: SnapPreviewing {
    /// Space between the preview and the frame the window will get, so the window's own edges stay visible.
    static let inset: CGFloat = 6

    private lazy var panel: NSPanel = Self.makePanel(content: view)
    private let view = SnapPreviewView()

    public init() {}

    public func show(_ target: SnapTarget) {
        let frame = target.frame.insetBy(dx: Self.inset, dy: Self.inset)
        view.update(for: target)
        if panel.isVisible {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.12
                context.allowsImplicitAnimation = true
                panel.animator().setFrame(frame, display: true)
            }
        } else {
            panel.setFrame(frame, display: true)
            panel.alphaValue = 0
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.1
                panel.animator().alphaValue = 1
            }
        }
    }

    public func hide() {
        guard panel.isVisible else { return }
        panel.orderOut(nil)
    }

    private static func makePanel(content: NSView) -> NSPanel {
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: true)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.level = .floating
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle, .fullScreenAuxiliary]
        panel.animationBehavior = .none
        panel.contentView = content
        return panel
    }
}

/// The preview's drawing: an accent-colored rounded rectangle and a label with the width.
@MainActor
public final class SnapPreviewView: NSView {
    private let label = NSTextField(labelWithString: "")
    private let detail = NSTextField(labelWithString: "")
    private let stack = NSStackView()

    public override init(frame: NSRect = .zero) {
        super.init(frame: frame)
        wantsLayer = true

        label.font = .systemFont(ofSize: 34, weight: .semibold)
        detail.font = .monospacedDigitSystemFont(ofSize: 15, weight: .medium)
        stack.setViews([label, detail], in: .center)
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 4
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        applyColors()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    public func update(for target: SnapTarget) {
        label.stringValue = target.widthLabel
        let size = "\(Int(target.frame.width)) × \(Int(target.frame.height))"
        detail.stringValue = target.isAttached ? size + " · attached" : size
    }

    public override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyColors()
    }

    private func applyColors() {
        label.textColor = .labelColor
        detail.textColor = .secondaryLabelColor
        needsDisplay = true
    }

    public override func draw(_ dirtyRect: NSRect) {
        let lineWidth: CGFloat = 3
        let shape = NSBezierPath(roundedRect: bounds.insetBy(dx: lineWidth / 2, dy: lineWidth / 2), xRadius: 14, yRadius: 14)
        let accent = NSColor.controlAccentColor
        accent.withAlphaComponent(0.22).setFill()
        shape.fill()
        accent.withAlphaComponent(0.85).setStroke()
        shape.lineWidth = lineWidth
        shape.stroke()

        // A pill behind the width, so it reads over whatever is under the preview.
        let pill = stack.frame.insetBy(dx: -22, dy: -12)
        NSColor.windowBackgroundColor.withAlphaComponent(0.88).setFill()
        NSBezierPath(roundedRect: pill, xRadius: 14, yRadius: 14).fill()
    }

    public override func layout() {
        super.layout()
        needsDisplay = true
    }

    /// The view drawn into an image, for checking how a preview looks without showing it (magnet-lab).
    public func pngData(size: CGSize, for target: SnapTarget, appearance: NSAppearance? = nil) -> Data? {
        if let appearance { self.appearance = appearance }
        frame = CGRect(origin: .zero, size: size)
        update(for: target)
        applyColors()
        layoutSubtreeIfNeeded()
        guard let rep = bitmapImageRepForCachingDisplay(in: bounds) else { return nil }
        cacheDisplay(in: bounds, to: rep)
        return rep.representation(using: .png, properties: [:])
    }
}
