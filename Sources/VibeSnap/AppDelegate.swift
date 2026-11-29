import AppKit
import OSLog
import SnapApplication
import SnapDomain
import SnapPlatform

/// The composition root: builds the platform adapters, hands them to the application's services and the menu.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var snapping: SnappingService!
    private var menu: StatusMenuController!
    private let updater = AppUpdater()
    private var permissionWatch: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let permission = SystemAccessibilityPermission()
        let controller = DragSnapController(windows: WindowServerLocator(), otherWindows: OnScreenWindows(),
                                            displays: Screens(),
                                            preview: SnapPreviewOverlay(), strip: StageManagerStripReader(),
                                            pointerFence: EventTapPointerFence())
        // Every press and decision, kept by the system log so a drag that went wrong can be looked up afterwards:
        // /usr/bin/log show --last 1h --predicate 'subsystem == "com.fredymederos.VibeSnap"'
        let log = Logger(subsystem: "com.fredymederos.VibeSnap", category: "drag")
        controller.trace = { log.notice("\($0, privacy: .public)") }
        snapping = SnappingService(events: GlobalPointerEvents(), controller: controller, permission: permission,
                                   preferences: UserDefaultsPreferences())
        menu = StatusMenuController(snapping: snapping, loginItem: MainAppLoginItem(),
                                    systemTiling: MacTilingSettings(),
                                    settingsWording: SystemSettingsTexts(), updater: updater)
        if DebugLaunchOptions.dumpMenuIfAsked(menu) { return }

        if snapping.isEnabled && !snapping.hasPermission { snapping.requestPermission() }
        snapping.refresh()
        menu.refreshIcon()
        watchPermission()
        updater.start()
        DebugLaunchOptions.apply()
    }

    /// macOS doesn't say when the Accessibility permission changes: look every couple of seconds, and start
    /// snapping as soon as it's granted (or stop if it's taken away).
    private func watchPermission() {
        permissionWatch = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                let wasActive = self.snapping.isActive
                self.snapping.refresh()
                if wasActive != self.snapping.isActive { self.menu.refreshIcon() }
            }
        }
    }
}
