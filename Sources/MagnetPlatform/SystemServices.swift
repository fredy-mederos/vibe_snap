import AppKit
import ApplicationServices
import MagnetApplication
import ServiceManagement

/// The Accessibility permission (System Settings → Privacy & Security → Accessibility).
@MainActor
public struct SystemAccessibilityPermission: AccessibilityPermission {
    public init() {}

    public var isGranted: Bool { AXIsProcessTrusted() }

    public func request() {
        // Shows macOS's prompt the first time; after that it does nothing, so open the settings pane too.
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        if !AXIsProcessTrustedWithOptions(options) {
            Self.openSettings()
        }
    }

    public static func openSettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        NSWorkspace.shared.open(url)
    }
}

/// Login items only work from a real .app bundle, not from `swift run`.
@MainActor
public struct MainAppLoginItem: LoginItemControlling {
    public init() {}

    public var isAvailable: Bool {
        Bundle.main.bundleIdentifier != nil && Bundle.main.bundleURL.pathExtension == "app"
    }

    public var isEnabled: Bool { isAvailable && SMAppService.mainApp.status == .enabled }

    public func setEnabled(_ enabled: Bool) throws {
        guard isAvailable else { return }
        if enabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }
}

/// The person's choices, in UserDefaults.
@MainActor
public final class UserDefaultsPreferences: PreferencesStoring {
    private let defaults: UserDefaults
    private enum Key {
        static let snappingEnabled = "snapping.enabled"
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: [Key.snappingEnabled: true])
    }

    public var isSnappingEnabled: Bool {
        get { defaults.bool(forKey: Key.snappingEnabled) }
        set { defaults.set(newValue, forKey: Key.snappingEnabled) }
    }
}

/// macOS's edge tiling switch, read from the window manager's preferences (on unless turned off; macOS 15 and later).
@MainActor
public struct WindowManagerTilingSetting: SystemTilingSetting {
    public init() {}

    public var isEdgeTilingOn: Bool {
        guard #available(macOS 15, *) else { return false }
        let value = UserDefaults(suiteName: "com.apple.WindowManager")?.object(forKey: "EnableTilingByEdgeDrag")
        return (value as? Bool) ?? true
    }

    public func openSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Desktop-Settings.extension")!)
    }
}
