// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "VibeWindowMagnet",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "VibeWindowMagnet", targets: ["VibeWindowMagnet"]),
        .executable(name: "magnet-lab", targets: ["magnet-lab"]),
    ],
    targets: [
        // Entities and rules: zones, widths, where a dragged window snaps. Pure geometry, no AppKit.
        .target(name: "MagnetDomain"),
        // Use cases and the ports they need: noticing window drags, previewing, snapping, turning it on and off.
        .target(name: "MagnetApplication", dependencies: ["MagnetDomain"]),
        // Views: the snap preview and the menu's custom rows. AppKit drawing only, no system access.
        .target(name: "MagnetUI", dependencies: ["MagnetDomain"]),
        // Adapters for the ports: Accessibility, the window list, NSEvent monitors, NSScreen, the preview panel,
        // login items.
        .target(name: "MagnetPlatform", dependencies: ["MagnetApplication", "MagnetDomain", "MagnetUI"]),
        // Asking GitHub for the newest release (the same code as the other Vibe apps).
        .target(name: "UpdateCheck"),
        // The menu bar app: the composition root and the menu.
        .executableTarget(name: "VibeWindowMagnet",
                          dependencies: ["MagnetDomain", "MagnetApplication", "MagnetPlatform", "MagnetUI", "UpdateCheck"]),
        // Developer tool: simulate drags, render previews, list windows, drag real windows with synthetic events.
        .executableTarget(name: "magnet-lab",
                          dependencies: ["MagnetDomain", "MagnetApplication", "MagnetPlatform", "MagnetUI"]),
        .testTarget(name: "MagnetDomainTests", dependencies: ["MagnetDomain"]),
        .testTarget(name: "MagnetApplicationTests", dependencies: ["MagnetApplication", "MagnetDomain"]),
        .testTarget(name: "UpdateCheckTests", dependencies: ["UpdateCheck"]),
    ]
)
