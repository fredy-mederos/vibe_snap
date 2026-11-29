import MagnetDomain

/// Turning snapping on and off: listens to the pointer only while it's on and allowed, and remembers the choice.
@MainActor
public final class SnappingService {
    private let events: PointerEventSource
    private let controller: DragSnapController
    private let permission: AccessibilityPermission
    private let preferences: PreferencesStoring
    private var isListening = false

    public init(events: PointerEventSource, controller: DragSnapController, permission: AccessibilityPermission,
                preferences: PreferencesStoring) {
        self.events = events
        self.controller = controller
        self.permission = permission
        self.preferences = preferences
    }

    /// The person's switch in the menu.
    public var isEnabled: Bool { preferences.isSnappingEnabled }

    /// Whether macOS lets the app move other apps' windows.
    public var hasPermission: Bool { permission.isGranted }

    /// Snapping is on and working.
    public var isActive: Bool { isListening }

    public func setEnabled(_ enabled: Bool) {
        preferences.isSnappingEnabled = enabled
        if enabled && !permission.isGranted { permission.request() }
        refresh()
    }

    public func requestPermission() {
        permission.request()
    }

    /// Starts or stops listening to match the switch and the permission; call at launch and when either changes.
    public func refresh() {
        let shouldListen = preferences.isSnappingEnabled && permission.isGranted
        guard shouldListen != isListening else { return }
        isListening = shouldListen
        if shouldListen {
            events.start { [controller] event in controller.handle(event) }
        } else {
            events.stop()
            controller.handle(.cancel)
            controller.handle(.up(.zero))
        }
    }
}
