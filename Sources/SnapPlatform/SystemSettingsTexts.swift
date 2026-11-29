import AppKit
import SnapApplication

/// The labels System Settings shows, read from its own string tables (Desktop & Dock is an extension in
/// /System/Library/ExtensionKit), in the language it shows them in. When a table or a string isn't there (another
/// macOS version), the English label stands in.
@MainActor
public final class SystemSettingsTexts: SystemSettingsWording {
    nonisolated private static let paneResources = URL(fileURLWithPath:
        "/System/Library/ExtensionKit/Extensions/DesktopSettings.appex/Contents/Resources")
    private static let settingsApp = "/System/Applications/System Settings.app"

    private let preferredLanguages: [String]
    private lazy var labels = Self.table(named: "Localizable", languages: preferredLanguages)
    private lazy var paneInfo = Self.table(named: "InfoPlist", languages: preferredLanguages)

    /// `preferredLanguages`: the person's languages, first choice first, like `Locale.preferredLanguages`.
    public init(preferredLanguages: [String] = Locale.preferredLanguages) {
        self.preferredLanguages = preferredLanguages
    }

    public var settingsAppName: String {
        Self.table(named: "InfoPlist", languages: preferredLanguages,
                   in: URL(fileURLWithPath: Self.settingsApp + "/Contents/Resources"))["CFBundleDisplayName"]
            ?? "System Settings"
    }

    public var paneName: String { paneInfo["CFBundleDisplayName"] ?? "Desktop & Dock" }

    public func name(of section: MacSettingsSection) -> String {
        let english = switch section {
        case .desktopAndStageManager: "Desktop & Stage Manager"
        case .windows: "Windows"
        case .missionControl: "Mission Control"
        }
        return labels[english] ?? english
    }

    public func name(of option: MacTilingOption) -> String {
        let english = switch option {
        case .edgeTiling: "Drag windows to left or right edge of screen to tile"
        case .menuBarFill: "Drag windows to menu bar to fill screen"
        case .missionControlTopDrag: "Drag windows to top of screen to enter Mission Control"
        case .stageManager: "Stage Manager"
        }
        return labels[english] ?? english
    }

    // MARK: String tables

    /// One language's strings from a `.loctable` (a property list of language → key → text). The language is the
    /// best match for `languages` among the table's, as macOS would pick it; English when none matches.
    nonisolated static func table(named name: String, languages: [String], in folder: URL = paneResources) -> [String: String] {
        let url = folder.appendingPathComponent("\(name).loctable")
        guard let data = try? Data(contentsOf: url),
              let all = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        else { return [:] }
        // "es_US~mac" holds the Mac's own wording over "es_US" (System Settings' name is "Configuración del
        // Sistema" there); other devices' variants don't matter.
        let available = Set(all.keys.filter { $0 != "LocProvenance" }.compactMap { key -> String? in
            if !key.contains("~") { return key }
            return key.hasSuffix("~mac") ? String(key.dropLast(4)) : nil
        })
        guard let language = bestLanguage(among: Array(available), for: languages) else { return [:] }
        let base = all[language] as? [String: String] ?? [:]
        let mac = all[language + "~mac"] as? [String: String] ?? [:]
        return base.merging(mac) { _, mac in mac }
    }

    /// The table's language ("es_US", "zh_CN") that suits the person's ("es-US", "zh-Hans-US") best.
    nonisolated static func bestLanguage(among available: [String], for languages: [String]) -> String? {
        // Tables name languages with underscores and old Chinese region codes; Bundle matches the modern form.
        func modern(_ table: String) -> String {
            switch table {
            case "zh_CN": "zh-Hans"
            case "zh_TW": "zh-Hant"
            case "zh_HK": "zh-Hant-HK"
            default: table.replacingOccurrences(of: "_", with: "-")
            }
        }
        let byModern = Dictionary(available.map { (modern($0), $0) }, uniquingKeysWith: { first, _ in first })
        let match = Bundle.preferredLocalizations(from: Array(byModern.keys), forPreferences: languages).first
        return match.flatMap { byModern[$0] } ?? (available.contains("en") ? "en" : nil)
    }
}
