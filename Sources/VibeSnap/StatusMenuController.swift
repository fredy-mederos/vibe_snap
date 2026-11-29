import AppKit
import SnapApplication
import SnapPlatform
import SnapUI
import UpdateCheck

/// The menu bar icon and its menu: the snapping switch, the Accessibility permission when it's missing, Open at
/// Login, updates, the version and Quit. The menu is rebuilt each time it opens, from the services' current state.
@MainActor
final class StatusMenuController: NSObject, NSMenuDelegate {
    private let snapping: SnappingService
    private let loginItem: LoginItemControlling
    private let systemTiling: SystemTilingSetting
    private let settingsWording: SystemSettingsWording
    private let updater: AppUpdater
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()
    /// The header in the menu that's open, to update when its switch flips.
    private var header: MenuHeaderView?

    init(snapping: SnappingService, loginItem: LoginItemControlling, systemTiling: SystemTilingSetting,
         settingsWording: SystemSettingsWording, updater: AppUpdater) {
        self.snapping = snapping
        self.loginItem = loginItem
        self.systemTiling = systemTiling
        self.settingsWording = settingsWording
        self.updater = updater
        super.init()
        menu.delegate = self
        menu.autoenablesItems = false
        statusItem.menu = menu
        updater.onChange = { [weak self] in self?.refreshIcon() }
        refreshIcon()
    }

    /// Dims the icon while snapping is off or not allowed, and marks a waiting update.
    func refreshIcon() {
        guard let button = statusItem.button else { return }
        if button.image == nil { button.image = MenuBarIcon.make() }
        button.appearsDisabled = !snapping.isActive
        var tips = [BuildInfo.name]
        if !snapping.isEnabled { tips.append(L10n.text(.statusOff)) } else if !snapping.hasPermission {
            tips.append(L10n.text(.tooltipNeedsPermission))
        }
        if let release = updater.available { tips.append(L10n.text(.tooltipUpdate, release.version)) }
        button.toolTip = tips.joined(separator: " · ")
    }

    // MARK: NSMenuDelegate

    func menuNeedsUpdate(_ menu: NSMenu) {
        snapping.refresh()
        refreshIcon()
        build(menu, rowWidth: MenuMetrics.width)
        // A long item title (the version, a long language) makes the menu wider than the custom rows, which would
        // leave empty room on their right: make them again as wide as the menu.
        let menuWidth = menu.size.width.rounded(.down)
        if menuWidth > MenuMetrics.width { build(menu, rowWidth: menuWidth) }
    }

    private func makeHeader(width: CGFloat) -> MenuHeaderView {
        let header = MenuHeaderView(title: BuildInfo.name, icon: NSApp.applicationIconImage, width: width) { [weak self] on in
            guard let self else { return }
            snapping.setEnabled(on)
            self.header?.update(status: status, isEnabled: snapping.isEnabled)
            refreshIcon()
        }
        header.onWindow = { MenuBackdrop.install(in: $0) }
        header.update(status: status, isEnabled: snapping.isEnabled)
        return header
    }

    /// Fills the menu, with the custom rows `rowWidth` wide.
    private func build(_ menu: NSMenu, rowWidth: CGFloat) {
        menu.removeAllItems()
        let header = makeHeader(width: rowWidth)
        self.header = header
        menu.addItem(viewItem(header))

        if snapping.isEnabled && !snapping.hasPermission {
            menu.addItem(.separator())
            menu.addItem(item(L10n.text(.allowAccessibility), #selector(openAccessibility), symbol: "lock.shield",
                              subtitle: L10n.text(.allowAccessibilitySubtitle), tint: .systemOrange))
        }
        let tiling = systemTiling.states
        if snapping.isEnabled && tiling.contains(where: \.isOn) {
            menu.addItem(.separator())
            menu.addItem(.sectionHeader(title: L10n.text(.tilingHeader)))
            let guide = TilingGuide.make(states: tiling, wording: settingsWording)
            TilingGuideRows.make(guide, settingsApp: settingsWording.settingsAppName, width: rowWidth) { [systemTiling] option in systemTiling.openSettings(at: option) }
                .map(viewItem).forEach(menu.addItem)
            menu.addItem(item(L10n.text(.tilingOpen, settingsWording.paneName), #selector(openTilingSettings),
                              symbol: "gearshape", tint: .systemOrange))
        }

        menu.addItem(.separator())
        menu.addItem(.sectionHeader(title: L10n.text(.howItWorks)))
        menu.addItem(viewItem(MenuHelpView(width: rowWidth)))

        menu.addItem(.separator())
        menu.addItem(gapItem())
        let login = item(L10n.text(.openAtLogin), #selector(toggleLoginItem), symbol: "power")
        login.state = loginItem.isEnabled ? .on : .off
        login.isEnabled = loginItem.isAvailable
        menu.addItem(login)
        menu.addItem(updatesItem())

        menu.addItem(.separator())
        let version = item(L10n.text(.version, BuildInfo.version), #selector(copyVersion), symbol: "info.circle",
                           subtitle: L10n.text(.versionSubtitle, BuildInfo.buildDescription))
        version.toolTip = L10n.text(.versionTooltip, BuildInfo.summary)
        menu.addItem(version)
        let quit = item(L10n.text(.quit, BuildInfo.name), #selector(NSApplication.terminate(_:)), key: "q",
                        symbol: "rectangle.portrait.and.arrow.right")
        quit.target = NSApp
        menu.addItem(quit)
    }

    /// The menu as it would open now, one line per item (title, subtitle, or the kind of custom row), for checking
    /// the real app's words from a script (`-DumpMenu`).
    func describeMenu() -> String {
        menuNeedsUpdate(menu)
        return menu.items.map { item in
            if item.isSeparatorItem { return "———" }
            if let view = item.view { return "[\(type(of: view))]" + Self.texts(in: view).map { " \($0)" }.joined() }
            var line = item.title
            if #available(macOS 14.4, *), let subtitle = item.subtitle { line += " — \(subtitle)" }
            if item.state == .on { line = "✓ " + line }
            return line
        }.joined(separator: "\n")
    }

    private static func texts(in view: NSView) -> [String] {
        let own = (view as? NSTextField).map { [$0.stringValue] } ?? []
        return own + view.subviews.flatMap(texts)
    }

    private var status: SnappingStatus {
        if !snapping.isEnabled { return .off }
        return snapping.hasPermission ? .on : .needsPermission
    }

    /// A submenu of gap sizes, the current one checked; the title says the current size.
    private func gapItem() -> NSMenuItem {
        let item = item(L10n.text(.gap), #selector(noAction), symbol: "rectangle.split.3x1")
        item.action = nil
        let current = snapping.windowGap
        if #available(macOS 14.4, *) { item.subtitle = Self.gapName(current) }
        let choices = NSMenu()
        for gap in SnappingService.gapChoices {
            let choice = NSMenuItem(title: Self.gapName(gap), action: #selector(chooseGap(_:)), keyEquivalent: "")
            choice.target = self
            choice.representedObject = gap
            choice.state = gap == current ? .on : .off
            choices.addItem(choice)
        }
        item.submenu = choices
        return item
    }

    private static func gapName(_ gap: Double) -> String {
        gap == 0 ? L10n.text(.gapNone) : L10n.text(.gapPoints, Int(gap))
    }

    @objc private func noAction() {}

    @objc private func chooseGap(_ sender: NSMenuItem) {
        if let gap = sender.representedObject as? Double { snapping.windowGap = gap }
    }

    private func updatesItem() -> NSMenuItem {
        if let release = updater.available {
            return item(L10n.text(.updateAvailable, release.version), #selector(downloadUpdate),
                        symbol: "arrow.down.circle.fill", subtitle: L10n.text(.updateAvailableSubtitle, BuildInfo.version),
                        tint: .systemGreen)
        }
        let checking = item(L10n.text(updater.isChecking ? .checkingForUpdates : .checkForUpdates), #selector(checkForUpdates),
                            symbol: "arrow.triangle.2.circlepath")
        checking.isEnabled = !updater.isChecking
        return checking
    }

    // MARK: Actions

    @objc private func openAccessibility() {
        snapping.requestPermission()
    }

    @objc private func openTilingSettings() {
        systemTiling.openSettings(at: nil)
    }

    @objc private func toggleLoginItem() {
        do {
            try loginItem.setEnabled(!loginItem.isEnabled)
        } catch {
            alert(L10n.text(.loginFailed), error.localizedDescription)
        }
    }

    @objc private func checkForUpdates() {
        Task {
            await updater.check()
            if let release = updater.available {
                offer(release)
            } else if let failure = updater.failure {
                alert(L10n.text(.checkFailed), failure)
            } else {
                alert(L10n.text(.upToDateTitle), L10n.text(.upToDateMessage, BuildInfo.name, BuildInfo.version))
            }
        }
    }

    @objc private func downloadUpdate() {
        if let release = updater.available { offer(release) }
    }

    @objc private func copyVersion() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(BuildInfo.summary, forType: .string)
    }

    // MARK: Helpers

    private func offer(_ release: Release) {
        let alert = NSAlert()
        alert.messageText = L10n.text(.updateTitle, BuildInfo.name, release.version)
        alert.informativeText = L10n.text(.updateMessage, BuildInfo.version)
        alert.addButton(withTitle: L10n.text(.updateDownload))
        alert.addButton(withTitle: L10n.text(.updateNotes))
        alert.addButton(withTitle: L10n.text(.updateLater))
        NSApp.activate()
        switch alert.runModal() {
        case .alertFirstButtonReturn: updater.download(release)
        case .alertSecondButtonReturn: NSWorkspace.shared.open(release.pageURL)
        default: break
        }
    }

    private func alert(_ title: String, _ message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        NSApp.activate()
        alert.runModal()
    }

    private func item(_ title: String, _ action: Selector, key: String = "", symbol: String? = nil,
                      subtitle: String? = nil, tint: NSColor? = nil) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        if let symbol, let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil) {
            if let tint {
                item.image = image.withSymbolConfiguration(.init(paletteColors: [tint]))
            } else {
                item.image = image
            }
        }
        if let subtitle, #available(macOS 14.4, *) { item.subtitle = subtitle }
        return item
    }

    private func viewItem(_ view: NSView) -> NSMenuItem {
        let item = NSMenuItem()
        item.view = view
        return item
    }
}
