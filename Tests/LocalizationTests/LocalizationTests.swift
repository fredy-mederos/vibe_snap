import Foundation
import Testing
import SnapApplication
@testable import SnapPlatform
@testable import SnapUI

/// The strings files in Resources/Localization, as build-app.sh copies them into the app.
private let folder = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .appendingPathComponent("Resources/Localization")

/// The same languages as the other Vibe apps.
private let languages = ["ar", "de", "en", "es", "fr", "hi", "id", "it", "ja", "ko", "ms", "nl", "pl", "pt-BR", "ru",
                         "th", "tr", "uk", "vi", "zh-Hans", "zh-Hant"]

private func strings(_ language: String) throws -> [String: String] {
    let url = folder.appendingPathComponent("\(language).lproj/Localizable.strings")
    let data = try Data(contentsOf: url)
    return try #require(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: String])
}

/// "%@", "%d", "%1$@"… in order, with positions made explicit, so "%@ %@" and "%1$@ %2$@" compare equal.
private func placeholders(_ text: String) -> [String] {
    let pattern = try! NSRegularExpression(pattern: "%(?:(\\d+)\\$)?([@dfs])")
    let matches = pattern.matches(in: text, range: NSRange(text.startIndex..., in: text))
    return matches.enumerated().map { index, match in
        let position = Range(match.range(at: 1), in: text).map { String(text[$0]) } ?? "\(index + 1)"
        return position + (Range(match.range(at: 2), in: text).map { String(text[$0]) } ?? "")
    }.sorted()
}

/// Serialized: some tests switch L10n to another language, which every test shares.
@Suite(.serialized) struct LocalizationTests {
    @Test func everyLanguageIsThere() throws {
        let found = try FileManager.default.contentsOfDirectory(atPath: folder.path)
            .filter { $0.hasSuffix(".lproj") }.map { String($0.dropLast(6)) }
        #expect(Set(found) == Set(languages))
    }

    @Test func englishHasExactlyTheKeysTheCodeUses() throws {
        let english = try strings("en")
        #expect(Set(english.keys) == Set(L10n.Key.allCases.map(\.rawValue)))
    }

    @Test(arguments: languages)
    func languageHasEveryKeyWithTheSamePlaceholders(_ language: String) throws {
        let english = try strings("en")
        let translated = try strings(language)
        #expect(Set(translated.keys) == Set(english.keys), "\(language) keys differ")
        for (key, text) in english {
            let other = try #require(translated[key], "\(language) misses \(key)")
            #expect(!other.trimmingCharacters(in: .whitespaces).isEmpty, "\(language) \(key) is empty")
            #expect(placeholders(other) == placeholders(text), "\(language) \(key): \(other)")
        }
    }

    @Test func formatsFillPlaceholdersInTheLanguagesOrder() {
        #expect(L10n.use(language: "es", from: folder))
        defer { L10n.bundle = .main; L10n.overriddenLanguage = nil }
        #expect(L10n.text(.statusOn) == "Imán de ventanas activado")
        #expect(L10n.text(.updateTitle, "Vibe Snap", "1.2.0") == "Vibe Snap 1.2.0 está disponible")
        #expect(L10n.text(.updateHTTPError, 500) == "GitHub respondió con un error (HTTP 500).")
    }

    @Test func missingLanguageIsRefused() {
        #expect(!L10n.use(language: "xx", from: folder))
    }

    @Test func aRegionalLanguageUsesItsBaseLanguage() {
        #expect(L10n.use(language: "es-US", from: folder))
        defer { L10n.bundle = .main; L10n.overriddenLanguage = nil }
        #expect(L10n.text(.tilingOff) == "Desactivado")
    }
}

@Suite struct SystemSettingsWordingTests {
    @Test func picksTheTableLanguageForThePersonsLanguage() {
        let tables = ["en", "es", "es_419", "es_US", "pt_BR", "pt_PT", "zh_CN", "zh_TW", "zh_HK", "de"]
        #expect(SystemSettingsTexts.bestLanguage(among: tables, for: ["es-US", "en-US"]) == "es_US")
        #expect(SystemSettingsTexts.bestLanguage(among: tables, for: ["es-ES"]) == "es")
        #expect(SystemSettingsTexts.bestLanguage(among: tables, for: ["pt-BR"]) == "pt_BR")
        #expect(SystemSettingsTexts.bestLanguage(among: tables, for: ["zh-Hans-CN"]) == "zh_CN")
        #expect(SystemSettingsTexts.bestLanguage(among: tables, for: ["zh-Hant-TW"]) == "zh_TW")
        #expect(SystemSettingsTexts.bestLanguage(among: tables, for: ["de-DE"]) == "de")
    }

    /// Reads this Mac's System Settings, so it only checks what's there (macOS 15 and later has these labels).
    @MainActor @Test func readsSystemSettingsOwnLabels() throws {
        let spanish = SystemSettingsTexts(preferredLanguages: ["es-US"])
        guard spanish.name(of: .edgeTiling) != "Drag windows to left or right edge of screen to tile" else { return }
        #expect(spanish.paneName == "Escritorio y Dock")
        #expect(spanish.name(of: .windows) == "Ventanas")
        #expect(spanish.name(of: .stageManager) == "Organizador visual")
        #expect(spanish.name(of: .desktopAndStageManager) == "Escritorio y Organizador visual")
        #expect(spanish.name(of: .menuBarFill) == "Arrastrar ventanas a la barra de menús para llenar la pantalla")
        #expect(spanish.name(of: .missionControlTopDrag).contains("Mission Control"))
        #expect(spanish.settingsAppName == "Configuración del Sistema")
        #expect(SystemSettingsTexts(preferredLanguages: ["es-ES"]).settingsAppName == "Ajustes del Sistema")
        let english = SystemSettingsTexts(preferredLanguages: ["en-US"])
        #expect(english.name(of: .edgeTiling) == "Drag windows to left or right edge of screen to tile")
    }
}

@Suite struct SettingsLinkTests {
    /// The anchors System Settings lists for Desktop & Dock (`get name of anchors of pane id
    /// "com.apple.Desktop-Settings.extension"`, macOS 26): every switch links to one of its own.
    @Test func everySwitchHasItsOwnAnchor() {
        let anchors = MacTilingOption.allCases.map(MacTilingSettings.anchor)
        #expect(Set(anchors).count == MacTilingOption.allCases.count)
        #expect(Set(anchors).isSubset(of: ["dragToScreenEdge", "dragToTopScreenEdge",
                                           "enterMissionControlByTopWindowDrag", "StageManager"]))
    }
}
