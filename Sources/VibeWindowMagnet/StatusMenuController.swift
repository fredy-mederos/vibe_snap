import AppKit
import MagnetApplication
import MagnetPlatform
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

        let toggle = item("Snap Windows While Dragging", #selector(toggleSnapping))
        toggle.state = snapping.isEnabled ? .on : .off
        menu.addItem(toggle)
        if snapping.isEnabled && !snapping.hasPermission {
            menu.addItem(item("Allow Accessibility Access…", #selector(openAccessibility)))
            menu.addItem(note("Needed to move other apps' windows"))
        }
        if snapping.isEnabled && systemTiling.isEdgeTilingOn {
            menu.addItem(item("Turn Off macOS Edge Tiling…", #selector(openTilingSettings)))
            menu.addItem(note("macOS tiles windows at the edges too, which fights with snapping"))
        }
        menu.addItem(note("Drag a window to the left, top or right edge. Move sideways to change its width."))

        menu.addItem(.separator())
        let login = item("Open at Login", #selector(toggleLoginItem))
        login.state = loginItem.isEnabled ? .on : .off
        login.isEnabled = loginItem.isAvailable
        menu.addItem(login)
        menu.addItem(updatesItem())

        menu.addItem(.separator())
        let version = item("Version \(BuildInfo.version) (\(BuildInfo.buildDescription))", #selector(copyVersion))
        version.toolTip = "Copy “\(BuildInfo.summary)”"
        menu.addItem(version)
        let quit = item("Quit \(BuildInfo.name)", #selector(NSApplication.terminate(_:)), key: "q")
        quit.target = NSApp
        menu.addItem(quit)
    }

    private func updatesItem() -> NSMenuItem {
        if let release = updater.available {
            return item("Update Available: \(release.version)…", #selector(downloadUpdate))
        }
        let checking = item(updater.isChecking ? "Checking for Updates…" : "Check for Updates…", #selector(checkForUpdates))
        checking.isEnabled = !updater.isChecking
        return checking
    }

    // MARK: Actions

    @objc private func toggleSnapping() {
        snapping.setEnabled(!snapping.isEnabled)
        refreshIcon()
    }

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

    private func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    private func note(_ text: String) -> NSMenuItem {
        let item = NSMenuItem(title: text, action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }
}
