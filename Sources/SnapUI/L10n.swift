import Foundation

/// The app's own words in the person's language. They live in `Localizable.strings` files, one per language, which
/// `scripts/build-app.sh` copies into the app (`Resources/Localization/<language>.lproj`); English is the reference
/// and every other language has the same keys (LocalizationTests checks it).
///
/// Code asks for a `L10n.Key`, never for a raw string, so a key can't be misspelled.
public enum L10n {
    /// Where the strings come from: the app bundle, or one language's folder when the lab draws in another language.
    nonisolated(unsafe) public static var bundle: Bundle = .main
    /// The language `bundle` answers in ("es", "pt-BR"…), for the macOS texts the guide quotes.
    public static var language: String {
        overriddenLanguage ?? Bundle.main.preferredLocalizations.first ?? "en"
    }

    public enum Key: String, CaseIterable, Sendable {
        case statusOn = "status.on"
        case statusOff = "status.off"
        case statusNeedsPermission = "status.needsPermission"
        case tooltipNeedsPermission = "tooltip.needsPermission"
        case tooltipUpdate = "tooltip.update"

        case allowAccessibility = "menu.allowAccessibility"
        case allowAccessibilitySubtitle = "menu.allowAccessibility.subtitle"

        case tilingHeader = "tiling.header"
        case tilingIntro = "tiling.intro"
        case tilingClick = "tiling.click"
        case tilingWhere = "tiling.where"
        case tilingOn = "tiling.on"
        case tilingOff = "tiling.off"
        case tilingOpen = "tiling.open"

        case howItWorks = "menu.howItWorks"
        case helpSides = "help.sides"
        case helpTop = "help.top"
        case helpCorners = "help.corners"
        case helpWidth = "help.width"
        case helpAttach = "help.attach"

        case gap = "menu.gap"
        case gapNone = "menu.gap.none"
        case gapPoints = "menu.gap.points"
        case openAtLogin = "menu.openAtLogin"
        case checkForUpdates = "menu.checkForUpdates"
        case checkingForUpdates = "menu.checkingForUpdates"
        case updateAvailable = "menu.updateAvailable"
        case updateAvailableSubtitle = "menu.updateAvailable.subtitle"
        case version = "menu.version"
        case versionSubtitle = "menu.version.subtitle"
        case versionTooltip = "menu.version.tooltip"
        case localChanges = "menu.version.localChanges"
        case quit = "menu.quit"

        case loginFailed = "alert.loginFailed"
        case checkFailed = "alert.checkFailed"
        case upToDateTitle = "alert.upToDate.title"
        case upToDateMessage = "alert.upToDate.message"
        case updateTitle = "alert.update.title"
        case updateMessage = "alert.update.message"
        case updateDownload = "alert.update.download"
        case updateNotes = "alert.update.notes"
        case updateLater = "alert.update.later"
        case updateNoVersion = "update.noVersion"
        case updateRateLimited = "update.rateLimited"
        case updateHTTPError = "update.httpError"

        case widthFull = "preview.full"
        case widthFit = "preview.fit"
        case attached = "preview.attached"
    }

    /// The text for `key`; the key itself when no strings file has it (shows up at once in the lab).
    public static func text(_ key: Key) -> String {
        bundle.localizedString(forKey: key.rawValue, value: key.rawValue, table: nil)
    }

    /// The text for `key` with its `%@`/`%d` placeholders filled in, in the language's own number style.
    public static func text(_ key: Key, _ arguments: CVarArg...) -> String {
        String(format: text(key), locale: Locale(identifier: language), arguments: arguments)
    }

    /// Answers in one language from a folder of `<language>.lproj` folders, as the app would for a person who
    /// uses that language (snap-lab's `--lang`). False when there's no such language.
    @discardableResult
    public static func use(language: String, from folder: URL) -> Bool {
        // "es-US" uses "es" when there's no "es-US" folder, as macOS would.
        let candidates = [language, String(language.prefix { $0 != "-" })]
        guard let bundle = candidates.lazy.compactMap({ Bundle(url: folder.appendingPathComponent("\($0).lproj")) })
            .first else { return false }
        self.bundle = bundle
        overriddenLanguage = language
        return true
    }

    nonisolated(unsafe) static var overriddenLanguage: String?
}
