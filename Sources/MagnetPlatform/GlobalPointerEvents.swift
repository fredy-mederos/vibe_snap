import AppKit
import MagnetApplication

/// Pointer events from every other app, through NSEvent's global monitors. Escape while dragging cancels.
@MainActor
public final class GlobalPointerEvents: PointerEventSource {
    private var monitors: [Any] = []
    private var isButtonDown = false

    public init() {}

    public func start(_ handler: @escaping @MainActor (PointerEvent) -> Void) {
        stop()
        let mouse = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp]) {
            [weak self] event in
            let type = event.type, deltaX = event.deltaX
            MainActor.assumeIsolated {
                let location = NSEvent.mouseLocation
                switch type {
                case .leftMouseDown:
                    self?.isButtonDown = true
                    handler(.down(location))
                case .leftMouseDragged:
                    handler(.dragged(location, deltaX: deltaX))
                case .leftMouseUp:
                    self?.isButtonDown = false
                    handler(.up(location))
                default:
                    break
                }
            }
        }
        // Key events from other apps only arrive with the Accessibility permission, which snapping needs anyway.
        let keys = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let isEscape = event.keyCode == 53
            MainActor.assumeIsolated {
                if isEscape, self?.isButtonDown == true { handler(.cancel) }
            }
        }
        monitors = [mouse, keys].compactMap { $0 }
    }

    public func stop() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
        isButtonDown = false
    }
}
