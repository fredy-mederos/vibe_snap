/// A macOS setting that fights with snapping: macOS also shows a preview, or acts, when a window is dragged to the
/// edge where Vibe Snap snaps it.
public enum MacTilingOption: String, CaseIterable, Sendable {
    /// "Drag windows to left or right edge of screen to tile": macOS tiles the window into a half at the sides.
    case edgeTiling
    /// "Drag windows to menu bar to fill screen": macOS fills the screen at the top edge, where the center snaps.
    case menuBarFill
    /// "Drag windows to top of screen to enter Mission Control": holding a window at the top opens Mission Control,
    /// right while the person picks the center's width there.
    case missionControlTopDrag
    /// "Stage Manager": its strip of recent windows sits on the left edge, so a window dropped there for the left
    /// column also goes into the strip. No app can stop that, so it has to be off.
    case stageManager

    /// Where it is in Desktop & Dock.
    public var section: MacSettingsSection {
        switch self {
        case .stageManager: .desktopAndStageManager
        case .edgeTiling, .menuBarFill: .windows
        case .missionControlTopDrag: .missionControl
        }
    }
}

/// A section of System Settings → Desktop & Dock, in the order Settings shows them.
public enum MacSettingsSection: String, CaseIterable, Sendable {
    case desktopAndStageManager, windows, missionControl
}

/// One clashing setting and whether it's on now.
public struct MacTilingState: Equatable, Sendable {
    public var option: MacTilingOption
    public var isOn: Bool

    public init(option: MacTilingOption, isOn: Bool) {
        self.option = option
        self.isOn = isOn
    }
}

/// Reads the clashing macOS settings, and opens the place to change them.
@MainActor
public protocol SystemTilingSetting {
    /// The options this macOS has, in the order Settings shows them.
    var states: [MacTilingState] { get }
    /// Opens System Settings → Desktop & Dock, scrolled to `option`'s switch when there is one.
    func openSettings(at option: MacTilingOption?)
}

extension SystemTilingSetting {
    /// Some option is on, so the menu asks to turn it off.
    public var clashes: Bool { states.contains { $0.isOn } }
}

/// The words System Settings itself uses, in the language it shows them in, so the person finds the exact switch.
@MainActor
public protocol SystemSettingsWording {
    /// "System Settings", "Ajustes del Sistema"…
    var settingsAppName: String { get }
    /// "Desktop & Dock", "Escritorio y Dock"…
    var paneName: String { get }
    func name(of section: MacSettingsSection) -> String
    /// The setting's label, word for word.
    func name(of option: MacTilingOption) -> String
}
