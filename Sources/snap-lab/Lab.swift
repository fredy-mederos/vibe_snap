import AppKit
import ApplicationServices
import SnapApplication
import SnapDomain
import SnapPlatform
import SnapUI

@MainActor
enum Lab {
    // MARK: Geometry

    static func displays() -> Int32 {
        for (index, screen) in NSScreen.screens.enumerated() {
            print("\(index): \(screen.localizedName)  frame \(screen.frame.text)  visible \(screen.visibleFrame.text)  "
                + "scale \(screen.backingScaleFactor)")
        }
        return 0
    }

    static func zones(display: Display) -> Int32 {
        let rules = SnapRules()
        let layout = SnapLayout(rules: rules)
        print("Display \(display.frame.text), visible \(display.visibleFrame.text)")
        for column in Column.allCases {
            for band in column == .center ? [Band.full] : Band.allCases {
                let zone = Zone(column, band)
                print("\n\(zone)")
                for span in rules.minSpan...rules.maxSpan(for: column) {
                    let target = layout.target(zone: zone, span: span, displayIndex: 0, display: display)
                    let mark = span == rules.startSpan ? "  ← start" : ""
                    print("  \(target.width.description.padding(toLength: 10, withPad: " ", startingAt: 0)) \(target.frame.text)\(mark)")
                }
            }
        }
        return 0
    }

    static func neighbors() -> Int32 {
        let frames = OnScreenWindows().allFrames()
        guard let display = Screens().displays.first else { return 1 }
        print("\(frames.count) windows on screen:")
        for frame in frames { print("  \(frame.text)") }
        let finder = NeighborFinder()
        for column in Column.allCases {
            let neighbors = finder.neighbors(for: column, on: display, among: frames)
            let plan = ColumnPlan(column: column, display: display, displayIndex: 0, neighbors: neighbors)
            let start = plan.target(widthIndex: plan.startIndex, band: .full)
            print("\(column): attaches to left edge \(neighbors.leftEdge.map { "\(Int($0))" } ?? "–"), right edge "
                + "\(neighbors.rightEdge.map { "\(Int($0))" } ?? "–"); starts at \(start.width)"
                + "\(start.isAttached ? " attached" : "") \(start.frame.text)")
        }
        return 0
    }

    // MARK: Simulation

    /// A window that follows the pointer, like one being dragged by its title bar.
    final class FollowingWindow: MovableWindow {
        var current: CGRect
        init(_ frame: CGRect) { current = frame }
        var frame: CGRect? { current }
        func setFrame(_ frame: CGRect) { current = frame }
    }

    struct OneWindow: WindowLocating {
        let window: FollowingWindow
        func window(at point: CGPoint) -> MovableWindow? { window }
    }

    /// Windows already placed, from `--window X,Y,W,H` options.
    struct PlacedWindows: WindowListing {
        let frames: [CGRect]
        func frames(excluding window: MovableWindow) -> [CGRect] { frames }
    }

    struct OneDisplay: DisplayProviding {
        let display: Display
        var displays: [Display] { [display] }
    }

    final class PrintingPreview: SnapPreviewing {
        func show(_ target: SnapTarget) {
            print("    preview \(target.zone) \(target.width)\(target.isAttached ? " attached" : "") → \(target.frame.text)")
        }
        func hide() { print("    preview hidden") }
    }

    static func simulate(display: Display, steps: [String], placed: [CGRect]) -> Int32 {
        let frame = display.frame
        var pointer = CGPoint(x: frame.midX, y: frame.midY)
        let window = FollowingWindow(CGRect(x: pointer.x - 450, y: pointer.y - 670, width: 900, height: 700))
        let controller = DragSnapController(windows: OneWindow(window: window), otherWindows: PlacedWindows(frames: placed),
                                            displays: OneDisplay(display: display), preview: PrintingPreview())
        for frame in placed { print("placed window \(frame.text)") }
        print("press at \(pointer.text), window \(window.current.text)")
        controller.handle(.down(pointer))

        func clamp(_ point: CGPoint) -> CGPoint {
            CGPoint(x: min(max(point.x, frame.minX), frame.maxX - 1), y: min(max(point.y, frame.minY), frame.maxY - 1))
        }
        /// Moves in 10 pt steps so the controller sees a drag as the system reports it.
        func move(to destination: CGPoint, deltaX extra: CGFloat = 0) {
            let target = clamp(destination)
            let distance = hypot(target.x - pointer.x, target.y - pointer.y)
            let count = max(1, Int(distance / 10))
            let start = pointer
            for index in 1...count {
                let t = CGFloat(index) / CGFloat(count)
                let next = CGPoint(x: start.x + (target.x - start.x) * t, y: start.y + (target.y - start.y) * t)
                window.current = window.current.offsetBy(dx: next.x - pointer.x, dy: next.y - pointer.y)
                controller.handle(.dragged(next, deltaX: next.x - pointer.x))
                pointer = next
            }
            if extra != 0 { push(extra) }
        }
        func push(_ deltaX: CGFloat) {
            let count = max(1, Int(abs(deltaX) / 10))
            for _ in 0..<count { controller.handle(.dragged(pointer, deltaX: deltaX / CGFloat(count))) }
        }

        for step in steps {
            let parts = step.split(separator: ":", maxSplits: 1).map(String.init)
            let argument = parts.count > 1 ? parts[1] : ""
            print("\(step)")
            switch parts[0] {
            case "at":
                guard let point = Options.point(argument) else { return fail("at:X,Y") }
                move(to: point)
            case "move":
                guard let delta = Options.point(argument) else { return fail("move:DX,DY") }
                move(to: CGPoint(x: pointer.x + delta.x, y: pointer.y + delta.y))
            case "push":
                guard let delta = Double(argument) else { return fail("push:DX") }
                push(delta)
            case "edge":
                switch argument {
                case "left": move(to: CGPoint(x: frame.minX, y: pointer.y))
                case "right": move(to: CGPoint(x: frame.maxX, y: pointer.y))
                case "top": move(to: CGPoint(x: pointer.x, y: frame.maxY))
                default: return fail("edge:left|right|top")
                }
            case "esc":
                controller.handle(.cancel)
            case "drop":
                controller.handle(.up(pointer))
                print("dropped: window \(window.current.text)")
                return 0
            default:
                return fail("one of at:, move:, push:, edge:, esc, drop")
            }
            print("  pointer \(pointer.text)  \(controller.target.map { "\($0.zone) \($0.width)" } ?? "no preview")")
        }
        controller.handle(.up(pointer))
        print("released: window \(window.current.text)")
        return 0
    }

    private static func fail(_ expected: String) -> Int32 {
        print("Expected \(expected)")
        return 2
    }

    // MARK: Preview

    static func preview(_ options: Options) -> Int32 {
        guard let (zone, span) = zoneAndSpan(options) else { return 2 }
        let display = options.display()
        let target = SnapLayout().target(zone: zone, span: span, displayIndex: 0, display: display)
        let scale = options.double("scale") ?? 0.5
        let size = CGSize(width: (target.frame.width - 2 * 6) * scale, height: (target.frame.height - 2 * 6) * scale)
        let view = SnapPreviewView()
        let appearance = NSAppearance(named: options.flag("dark") ? .darkAqua : .aqua)
        guard let data = view.pngData(size: size, for: target, appearance: appearance) else {
            print("Couldn't draw the preview")
            return 1
        }
        let path = options.string("out") ?? "preview-\(zone)-\(span).png"
        do {
            try data.write(to: URL(fileURLWithPath: path))
        } catch {
            print("Couldn't write \(path): \(error.localizedDescription)")
            return 1
        }
        print("\(zone) \(target.width) \(target.frame.text) → \(path)")
        return 0
    }

    static func show(_ options: Options) -> Int32 {
        guard let (zone, span) = zoneAndSpan(options) else { return 2 }
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let display = Screens().displays.first!
        let target = SnapLayout().target(zone: zone, span: span, displayIndex: 0, display: display)
        let overlay = SnapPreviewOverlay()
        overlay.show(target)
        print("Showing \(zone) \(target.width) at \(target.frame.text)")
        RunLoop.main.run(until: Date(timeIntervalSinceNow: options.double("seconds") ?? 4))
        overlay.hide()
        return 0
    }

    private static func zoneAndSpan(_ options: Options) -> (Zone, Int)? {
        guard let name = options.rest.first, let zone = Zone(name: name) else {
            print("Name a zone: left, center, right, left-top, left-bottom, right-top, right-bottom")
            return nil
        }
        let span = options.rest.dropFirst().first.flatMap { Int($0) } ?? SnapRules().startSpan
        return (zone, span)
    }

    static func menu(_ options: Options) -> Int32 {
        let icon = NSImage(contentsOfFile: "Resources/AppIcon-1024.png")
        let status: SnappingStatus = switch options.string("status") {
        case "off": .off
        case "permission": .needsPermission
        default: .on
        }
        let header = MenuHeaderView(title: "Vibe Snap", icon: icon) { _ in }
        header.update(status: status, isEnabled: status != .off)
        let states: [MacTilingState] = switch options.string("tiling") {
        case "on": MacTilingOption.allCases.map { MacTilingState(option: $0, isOn: true) }
        case "off": []
        default: MacTilingSettings().states
        }
        var rows: [NSView] = [header]
        if states.contains(where: \.isOn) {
            rows.append(sectionTitle(L10n.text(.tilingHeader)))
            let words = wording(options)
            rows += TilingGuideRows.make(TilingGuide.make(states: states, wording: words),
                                         settingsApp: words.settingsAppName) { _ in }
        }
        rows += [sectionTitle(L10n.text(.howItWorks)), MenuHelpView()]
        let appearance = NSAppearance(named: options.flag("dark") ? .darkAqua : .aqua)
        guard let data = MenuSnapshot.png(of: rows, appearance: appearance) else {
            print("Couldn't draw the menu rows")
            return 1
        }
        let path = options.string("out") ?? "menu.png"
        do { try data.write(to: URL(fileURLWithPath: path)) } catch {
            print("Couldn't write \(path): \(error.localizedDescription)")
            return 1
        }
        print("Menu rows → \(path)")
        return 0
    }

    static func tiling(_ options: Options) -> Int32 {
        if let name = options.string("open") {
            guard let option = MacTilingOption(rawValue: name) else {
                print("Name a switch: \(MacTilingOption.allCases.map(\.rawValue).joined(separator: ", "))")
                return 2
            }
            MacTilingSettings().openSettings(at: option)
            print("Opened System Settings at \(MacTilingSettings.anchor(of: option))")
            return 0
        }
        let states = MacTilingSettings().states
        guard !states.isEmpty else {
            print("This macOS has no window tiling (it came in macOS 15), so nothing clashes.")
            return 0
        }
        let guide = TilingGuide.make(states: states, wording: wording(options))
        for group in guide.groups {
            print(group.path.joined(separator: " › "))
            for item in group.items { print("  [\(item.isOn ? "on " : "off")] \(item.name)") }
        }
        print(states.contains(where: \.isOn) ? "Something clashes: the menu shows these." : "Nothing clashes.")
        return 0
    }

    /// System Settings' words in --lang's language, or this Mac's.
    private static func wording(_ options: Options) -> SystemSettingsTexts {
        options.string("lang").map { SystemSettingsTexts(preferredLanguages: [$0]) } ?? SystemSettingsTexts()
    }

    /// A menu section title, as NSMenuItem.sectionHeader draws it.
    private static func sectionTitle(_ text: String) -> NSView {
        let label = NSTextField(labelWithString: text)
        label.font = .systemFont(ofSize: 11, weight: .semibold)
        label.textColor = .secondaryLabelColor
        label.sizeToFit()
        // With the room a separator and the header's own padding take in the real menu.
        let view = NSView(frame: NSRect(x: 0, y: 0, width: MenuMetrics.width, height: label.frame.height + 16))
        label.frame.origin = CGPoint(x: MenuMetrics.inset, y: 3)
        view.addSubview(label)
        return view
    }

    // MARK: Live

    static func live(_ options: Options) -> Int32 {
        guard AXIsProcessTrusted() else {
            print("This process isn't allowed to use Accessibility (snap-lab trust).")
            return 1
        }
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let controller = DragSnapController(windows: AccessibilityWindowLocator(), otherWindows: OnScreenWindows(),
                                            displays: Screens(), preview: SnapPreviewOverlay(),
                                            strip: StageManagerStripReader(), pointerFence: EventTapPointerFence())
        let started = Date()
        func say(_ text: String) {
            print(String(format: "%6.2f  ", Date().timeIntervalSince(started)) + text)
            fflush(stdout)
        }
        controller.trace = say
        var drags = 0
        let events = GlobalPointerEvents()
        events.start { event in
            switch event {
            case .down(let point): drags = 0; say("down \(point.text)")
            case .dragged(let point, let deltaX):
                drags += 1
                if drags == 1 || drags % 15 == 0 { say("dragged #\(drags) \(point.text) dx \(Int(deltaX))") }
            case .up(let point): say("up \(point.text) after \(drags) drag events")
            case .cancel: say("escape")
            }
            controller.handle(event)
        }
        let seconds = options.double("seconds") ?? 30
        say("Listening for \(Int(seconds)) s: drag a window by its title bar.")
        // Global monitors are fed by the app's event loop, so run NSApp rather than just the run loop.
        Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { _ in
            MainActor.assumeIsolated {
                events.stop()
                app.stop(nil)
                // stop takes effect after the next event; post one.
                app.postEvent(NSEvent.otherEvent(with: .applicationDefined, location: .zero, modifierFlags: [],
                                                 timestamp: 0, windowNumber: 0, context: nil, subtype: 0,
                                                 data1: 0, data2: 0)!, atStart: false)
            }
        }
        app.run()
        return 0
    }

    // MARK: Accessibility

    static func trust() -> Int32 {
        print("Accessibility (move windows): \(AXIsProcessTrusted() ? "yes" : "no")")
        print("Post events (drag):           \(CGPreflightPostEventAccess() ? "yes" : "no")")
        print("Process: \(ProcessInfo.processInfo.processName); the app that started it needs the permission.")
        return AXIsProcessTrusted() ? 0 : 1
    }

    static func windowAt(_ point: CGPoint?) -> Int32 {
        let point = point ?? NSEvent.mouseLocation
        guard AXIsProcessTrusted() else {
            print("This process isn't allowed to use Accessibility (snap-lab trust).")
            return 1
        }
        guard let window = AccessibilityWindowLocator().accessibilityWindow(at: point) else {
            print("No movable window at \(point.text)")
            return 1
        }
        let app = NSRunningApplication(processIdentifier: window.pid)?.localizedName ?? "pid \(window.pid)"
        print("\(app): “\(window.title ?? "")” \(window.frame?.text ?? "no frame")")
        return 0
    }

    // MARK: Real windows and events

    static func testWindow(_ options: Options) -> Int32 {
        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        let frame = options.string("frame").flatMap(Options.rect) ?? CGRect(x: 900, y: 400, width: 800, height: 600)
        let window = NSWindow(contentRect: frame, styleMask: [.titled, .closable, .resizable, .miniaturizable],
                              backing: .buffered, defer: false)
        window.title = "Snap Lab"
        window.setFrame(frame, display: true)
        let label = NSTextField(labelWithString: "Drag me by the title bar")
        label.font = .systemFont(ofSize: 24, weight: .medium)
        label.alignment = .center
        label.frame = window.contentView!.bounds
        label.autoresizingMask = [.width, .height]
        window.contentView!.addSubview(label)
        // Floating, so it's on top even when macOS won't let a command-line tool come to the front.
        window.level = .floating
        window.makeKeyAndOrderFront(nil)
        app.activate()
        print("window \(window.frame.text)")
        var last = window.frame
        let timer = Timer(timeInterval: 0.1, repeats: true) { _ in
            MainActor.assumeIsolated {
                if window.frame != last {
                    last = window.frame
                    print("window \(last.text)")
                    fflush(stdout)
                }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        fflush(stdout)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: options.double("seconds") ?? 60))
        print("final \(window.frame.text)")
        return 0
    }

    static func drag(_ options: Options) -> Int32 {
        guard let from = options.point("from"), let to = options.point("to") else {
            print("drag --from X,Y --to X,Y [--push DX] [--steps N]")
            return 2
        }
        guard CGPreflightPostEventAccess() else {
            print("This process isn't allowed to post events (snap-lab trust).")
            return 1
        }
        let coordinates = Screens.coordinates
        let steps = Int(options.double("steps") ?? 40)
        let push = options.double("push") ?? 0
        func post(_ type: CGEventType, _ cocoa: CGPoint, deltaX: CGFloat = 0, deltaY: CGFloat = 0) {
            let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: coordinates.flipped(cocoa),
                                mouseButton: .left)
            event?.setIntegerValueField(.mouseEventDeltaX, value: Int64(deltaX.rounded()))
            event?.setIntegerValueField(.mouseEventDeltaY, value: Int64(deltaY.rounded()))
            event?.post(tap: .cghidEventTap)
            usleep(12_000)
        }
        post(.leftMouseDown, from)
        usleep(100_000)
        var last = from
        for index in 1...steps {
            let t = CGFloat(index) / CGFloat(steps)
            let point = CGPoint(x: from.x + (to.x - from.x) * t, y: from.y + (to.y - from.y) * t)
            post(.leftMouseDragged, point, deltaX: point.x - last.x, deltaY: last.y - point.y)
            last = point
        }
        let pushes = max(1, Int(abs(push) / 10))
        if push != 0 { for _ in 0..<pushes { post(.leftMouseDragged, to, deltaX: push / Double(pushes)) } }
        // --hold: keep the button down at the end, the pointer jiggling in place, as a person deciding would.
        let hold = options.double("hold") ?? 0.15
        let holdEnd = Date().addingTimeInterval(hold)
        while Date() < holdEnd { post(.leftMouseDragged, to); usleep(40_000) }
        post(.leftMouseUp, to)
        print("dragged \(from.text) → \(to.text)\(push != 0 ? ", pushed \(Int(push))" : "")")
        return 0
    }
}
