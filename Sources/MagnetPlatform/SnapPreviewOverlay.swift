import AppKit
import MagnetApplication
import MagnetDomain
import MagnetUI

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

