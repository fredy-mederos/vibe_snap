import AppKit

/// A nearly opaque backdrop laid over the menu's glass, so its words (and the green and orange states) read well on
/// any wallpaper. macOS gives an app no say in how see-through its menu is, so this adds a view to the menu's window,
/// behind the items and in front of the glass; a bit of the glass still shows through.
@MainActor
public enum MenuBackdrop {
    /// How much of the window background color covers the glass: 1 is solid.
    public static let opacity: CGFloat = 0.9
    /// A bit rounder than macOS's menus, so the backdrop's corners never poke out past the glass.
    static let cornerRadius: CGFloat = 16

    /// Adds the backdrop to the menu's `window`, once.
    public static func install(in window: NSWindow) {
        guard let content = window.contentView, let frame = content.superview,
              !frame.subviews.contains(where: { $0 is BackdropView }) else { return }
        let backdrop = BackdropView(frame: frame.bounds)
        backdrop.autoresizingMask = [.width, .height]
        frame.addSubview(backdrop, positioned: .below, relativeTo: content)
    }
}

/// Fills itself with the window background color, in the menu's light or dark appearance; lets clicks through.
@MainActor
final class BackdropView: NSView {
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerRadius = MenuBackdrop.cornerRadius
        layer?.cornerCurve = .continuous
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer?.backgroundColor = NSColor.windowBackgroundColor.withAlphaComponent(MenuBackdrop.opacity).cgColor
        }
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}
