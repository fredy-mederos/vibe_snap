import AppKit
import ApplicationServices
import SnapApplication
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
        static let windowGap = "snapping.windowGap"
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: [Key.snappingEnabled: true, Key.windowGap: 0.0])
    }

    public var isSnappingEnabled: Bool {
        get { defaults.bool(forKey: Key.snappingEnabled) }
        set { defaults.set(newValue, forKey: Key.snappingEnabled) }
    }

    public var windowGap: Double {
        get { defaults.double(forKey: Key.windowGap) }
        set { defaults.set(newValue, forKey: Key.windowGap) }
    }
}

/// The clashing settings as macOS stores them: tiling in `com.apple.WindowManager`, Mission Control's top drag in
/// `com.apple.dock`. A key that was never changed is missing, and these are all on by default (macOS 15 and later).
public struct MacTilingSettings: SystemTilingSetting {
    public init() {}

    public var states: [MacTilingState] {
        guard #available(macOS 15, *) else { return [] }
        return MacTilingOption.allCases.map { MacTilingState(option: $0, isOn: Self.isOn($0)) }
    }

    public func openSettings(at option: MacTilingOption?) {
        var address = "x-apple.systempreferences:com.apple.Desktop-Settings.extension"
        if let option { address += "?" + Self.anchor(of: option) }
        NSWorkspace.shared.open(URL(string: address)!)
    }

    /// The pane's anchor for each switch: what `anchors of pane id "com.apple.Desktop-Settings.extension"` lists in
    /// System Settings' AppleScript dictionary. A link with it opens the pane at that switch.
    nonisolated public static func anchor(of option: MacTilingOption) -> String {
        switch option {
        case .edgeTiling: "dragToScreenEdge"
        case .menuBarFill: "dragToTopScreenEdge"
        case .missionControlTopDrag: "enterMissionControlByTopWindowDrag"
        case .stageManager: "StageManager"
        }
    }

    private static func isOn(_ option: MacTilingOption) -> Bool {
        let (domain, key) = switch option {
        case .edgeTiling: ("com.apple.WindowManager", "EnableTilingByEdgeDrag")
        case .menuBarFill: ("com.apple.WindowManager", "EnableTopTilingByEdgeDrag")
        case .missionControlTopDrag: ("com.apple.dock", "enterMissionControlByTopWindowDrag")
        case .stageManager: ("com.apple.WindowManager", "GloballyEnabled")
        }
        let value = CFPreferencesCopyAppValue(key as CFString, domain as CFString)
        // Stage Manager is off until turned on; the others are on until turned off.
        return (value as? Bool) ?? (option != .stageManager)
    }
}
