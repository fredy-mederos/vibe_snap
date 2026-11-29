// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "VibeSnap",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "VibeSnap", targets: ["VibeSnap"]),
        .executable(name: "snap-lab", targets: ["snap-lab"]),
    ],
    targets: [
        // Entities and rules: zones, widths, where a dragged window snaps. Pure geometry, no AppKit.
        .target(name: "SnapDomain"),
        // Use cases and the ports they need: noticing window drags, previewing, snapping, turning it on and off.
        .target(name: "SnapApplication", dependencies: ["SnapDomain"]),
        // Views: the snap preview and the menu's custom rows, and the app's words in every language (L10n). AppKit
        // drawing only, no system access.
        .target(name: "SnapUI", dependencies: ["SnapDomain", "SnapApplication"]),
        // Adapters for the ports: Accessibility, the window list, NSEvent monitors, NSScreen, the preview panel,
        // login items, macOS's tiling settings and the words System Settings uses for them.
        .target(name: "SnapPlatform", dependencies: ["SnapApplication", "SnapDomain", "SnapUI"]),
        // Asking GitHub for the newest release (the same code as the other Vibe apps).
        .target(name: "UpdateCheck"),
        // The menu bar app: the composition root and the menu.
        .executableTarget(name: "VibeSnap",
                          dependencies: ["SnapDomain", "SnapApplication", "SnapPlatform", "SnapUI", "UpdateCheck"]),
        // Developer tool: simulate drags, render previews, list windows, drag real windows with synthetic events.
        .executableTarget(name: "snap-lab",
                          dependencies: ["SnapDomain", "SnapApplication", "SnapPlatform", "SnapUI"]),
        .testTarget(name: "SnapDomainTests", dependencies: ["SnapDomain"]),
        .testTarget(name: "SnapApplicationTests", dependencies: ["SnapApplication", "SnapDomain"]),
        .testTarget(name: "UpdateCheckTests", dependencies: ["UpdateCheck"]),
        // Every language has every key, with the same placeholders; System Settings' labels are found.
        .testTarget(name: "LocalizationTests", dependencies: ["SnapUI", "SnapPlatform", "SnapApplication"]),
        // How a press finds its window in the window server's list (no system access needed).
        .testTarget(name: "SnapPlatformTests", dependencies: ["SnapPlatform"]),
    ]
)
