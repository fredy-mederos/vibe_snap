import AppKit

// A menu bar app (LSUIElement): no Dock icon, no windows of its own besides the snap preview.
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
