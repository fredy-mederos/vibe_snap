import AppKit
import MagnetDomain
import MagnetPlatform

/// Launch arguments for checking the app by hand or from scripts, in debug builds only:
///
/// - `-ShowPreview left|center|right|left-top|…` shows the snap preview for that zone on the main display, and
///   `-PreviewSpan 6` sets its width in grid columns (default 4 of 12). It hides after 5 seconds.
enum DebugLaunchOptions {
    @MainActor
    static func apply() {
        #if DEBUG
        let defaults = UserDefaults.standard
        guard let name = defaults.string(forKey: "ShowPreview"), let zone = Zone(name: name),
              let display = Screens().displays.first else { return }
        let span = defaults.object(forKey: "PreviewSpan") as? Int ?? SnapRules().startSpan
        let overlay = SnapPreviewOverlay()
        overlay.show(SnapLayout().target(zone: zone, span: span, displayIndex: 0, display: display))
        Task {
            try? await Task.sleep(for: .seconds(5))
            overlay.hide()
        }
        #endif
    }
}
