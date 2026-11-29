import AppKit
import MagnetApplication
import MagnetPlatform
import MagnetUI
import UpdateCheck

/// The menu bar icon and its menu: the snapping switch, the Accessibility permission when it's missing, Open at
/// Login, updates, the version and Quit. The menu is rebuilt each time it opens, from the services' current state.
@MainActor
final class StatusMenuController: NSObject, NSMenuDelegate {
    private let snapping: SnappingService
    private let loginItem: LoginItemControlling
    private let systemTiling: SystemTilingSetting
    private let updater: AppUpdater
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()
    private lazy var header: MenuHeaderView = MenuHeaderView(title: BuildInfo.name, icon: NSApp.applicationIconImage) { [weak self] on in
        guard let self else { return }
        snapping.setEnabled(on)
        header.update(status: status, isEnabled: snapping.isEnabled)
        refreshIcon()
    }
    private let help = MenuHelpView()

    init(snapping: SnappingService, loginItem: LoginItemControlling, systemTiling: SystemTilingSetting,
         updater: AppUpdater) {
        self.snapping = snapping
        self.loginItem = loginItem
        self.systemTiling = systemTiling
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
        if !snapping.isEnabled { tips.append("Snapping is off") } else if !snapping.hasPermission {
            tips.append("Needs Accessibility access")
        }
        if let release = updater.available { tips.append("Update available: \(release.version)") }
        button.toolTip = tips.joined(separator: " · ")
    }

    // MARK: NSMenuDelegate

    func menuNeedsUpdate(_ menu: NSMenu) {
        snapping.refresh()
        refreshIcon()
        menu.removeAllItems()

        header.update(status: status, isEnabled: snapping.isEnabled)
        menu.addItem(viewItem(header))

        var warnings: [NSMenuItem] = []
        if snapping.isEnabled && !snapping.hasPermission {
            warnings.append(item("Allow Accessibility Access…", #selector(openAccessibility), symbol: "lock.shield",
                                 subtitle: "Needed to move other apps' windows", tint: .systemOrange))
        }
        if snapping.isEnabled && systemTiling.isEdgeTilingOn {
            warnings.append(item("Turn Off macOS Edge Tiling…", #selector(openTilingSettings),
                                 symbol: "exclamationmark.triangle", subtitle: "macOS tiles at the edges too, and they clash",
                                 tint: .systemOrange))
        }
        if !warnings.isEmpty {
            menu.addItem(.separator())
            warnings.forEach(menu.addItem)
        }

        menu.addItem(.separator())
        menu.addItem(.sectionHeader(title: "How It Works"))
        menu.addItem(viewItem(help))

        menu.addItem(.separator())
        let login = item("Open at Login", #selector(toggleLoginItem), symbol: "power")
        login.state = loginItem.isEnabled ? .on : .off
        login.isEnabled = loginItem.isAvailable
        menu.addItem(login)
        menu.addItem(updatesItem())

        menu.addItem(.separator())
        let version = item("Version \(BuildInfo.version)", #selector(copyVersion), symbol: "info.circle",
                           subtitle: "Build \(BuildInfo.buildDescription) · click to copy")
        version.toolTip = "Copy “\(BuildInfo.summary)”"
        menu.addItem(version)
        let quit = item("Quit \(BuildInfo.name)", #selector(NSApplication.terminate(_:)), key: "q",
                        symbol: "rectangle.portrait.and.arrow.right")
        quit.target = NSApp
        menu.addItem(quit)
    }

    private var status: SnappingStatus {
        if !snapping.isEnabled { return .off }
        return snapping.hasPermission ? .on : .needsPermission
    }

    private func updatesItem() -> NSMenuItem {
        if let release = updater.available {
            return item("Update Available: \(release.version)…", #selector(downloadUpdate), symbol: "arrow.down.circle.fill",
                        subtitle: "You have \(BuildInfo.version)", tint: .systemGreen)
        }
        let checking = item(updater.isChecking ? "Checking for Updates…" : "Check for Updates…", #selector(checkForUpdates),
                            symbol: "arrow.triangle.2.circlepath")
        checking.isEnabled = !updater.isChecking
        return checking
    }

    // MARK: Actions

    @objc private func openAccessibility() {
        snapping.requestPermission()
    }

    @objc private func openTilingSettings() {
        systemTiling.openSettings()
    }

    @objc private func toggleLoginItem() {
        do {
            try loginItem.setEnabled(!loginItem.isEnabled)
        } catch {
            alert("Couldn't change Open at Login", error.localizedDescription)
        }
    }

    @objc private func checkForUpdates() {
        Task {
            await updater.check()
            if let release = updater.available {
                offer(release)
            } else if let failure = updater.failure {
                alert("Couldn't check for updates", failure)
            } else {
                alert("You're up to date", "\(BuildInfo.name) \(BuildInfo.version) is the newest version.")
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
        alert.messageText = "\(BuildInfo.name) \(release.version) is available"
        alert.informativeText = "You have \(BuildInfo.version). Download the new version, quit this one and drag the "
            + "new one into Applications."
        alert.addButton(withTitle: "Download")
        alert.addButton(withTitle: "Release Notes")
        alert.addButton(withTitle: "Later")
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
