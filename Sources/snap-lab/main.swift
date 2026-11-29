import AppKit
import SnapApplication
import SnapDomain
import SnapPlatform
import SnapUI

// snap-lab: tools for working on Vibe Snap without clicking around by hand. See `snap-lab help`.

let usage = """
snap-lab: tools for developing Vibe Snap

  snap-lab displays
      The connected displays (Cocoa coordinates: origin bottom-left, y up).
  snap-lab zones [--display WxH]
      Every zone's frame at every width, on the main display or a made-up one.
  snap-lab neighbors
      The windows on screen now, and what a window snapped to each column would attach to (main display).
  snap-lab simulate [--display WxH] [--window X,Y,W,H]... STEP...
      Replays a window drag through the real controller with a fake window and prints each preview and the
      final frame. Steps: at:X,Y (pointer jumps there), move:DX,DY (pointer moves, kept on the display),
      push:DX (the mouse moves sideways but the pointer is pinned, as at an edge), edge:left|right|top,
      esc, drop. A drag starts with a press in the middle of the display. --window places a window that's
      already there, for the dragged one to attach to (repeat it for several).
      e.g. snap-lab simulate edge:left push:-140 drop
  snap-lab preview ZONE [SPAN] [--out FILE.png] [--scale S] [--dark]
      Draws the snap preview for a zone (left, center, right, left-top…) and width (grid columns, default 4)
      into a PNG, without showing anything on screen.
  snap-lab show ZONE [SPAN] [--seconds N]
      Shows the real preview panel on the main display for a few seconds.
  snap-lab menu [--status on|off|permission] [--tiling now|on|off] [--dark] [--out FILE.png]
      Draws the menu's custom rows (the header with the switch, what to turn off in macOS, How It Works) into a
      PNG. --tiling: this Mac's tiling settings (default), or all on or all off. Run from the repo root.
  snap-lab tiling [--open edgeTiling|menuBarFill|missionControlTopDrag]
      macOS's tiling settings that clash with snapping, whether each is on, and where System Settings has them,
      in its own words. --open opens System Settings at that switch, as clicking it in the menu does.
  snap-lab live [--seconds N]
      Runs the app's real snapping (global mouse monitors, Accessibility, the preview panel) in this process and
      prints every press, release and decision as you (or snap-lab drag) drag windows. Needs Accessibility (trust).
  snap-lab trust
      Whether this process may use Accessibility and post events (the windows and drag commands need it).
  snap-lab window-at X,Y
      The window Accessibility finds at a point, as the app sees it at a press.
  snap-lab test-window [--frame X,Y,W,H] [--seconds N]
      Opens a plain window to drag, and prints its frame whenever it moves or resizes.
  snap-lab drag --from X,Y --to X,Y [--push DX] [--steps N] [--hold SECONDS]
      Drags with synthetic mouse events (press, move, push sideways at the end, release), as a person would.

  Every command takes --lang LANGUAGE (es, de, ja, pt-BR…): the app's words and System Settings' labels in that
  language instead of this Mac's, from Resources/Localization (run from the repo root).
"""

@MainActor
func run(_ arguments: [String]) -> Int32 {
    guard let command = arguments.first else { print(usage); return 0 }
    let options = Options(Array(arguments.dropFirst()))
    if let language = options.string("lang"),
       !L10n.use(language: language, from: URL(fileURLWithPath: "Resources/Localization")) {
        print("No Resources/Localization/\(language).lproj (run from the repo root).")
        return 2
    }
    switch command {
    case "displays": return Lab.displays()
    case "zones": return Lab.zones(display: options.display())
    case "neighbors": return Lab.neighbors()
    case "simulate": return Lab.simulate(display: options.display(), steps: options.rest, placed: options.rects("window"))
    case "preview": return Lab.preview(options)
    case "show": return Lab.show(options)
    case "menu": return Lab.menu(options)
    case "tiling": return Lab.tiling(options)
    case "trust": return Lab.trust()
    case "live": return Lab.live(options)
    case "window-at": return Lab.windowAt(options.rest.first.flatMap(Options.point))
    case "test-window": return Lab.testWindow(options)
    case "drag": return Lab.drag(options)
    case "help", "-h", "--help": print(usage); return 0
    default:
        print("Unknown command \(command).\n\n\(usage)")
        return 2
    }
}

exit(MainActor.assumeIsolated { run(Array(CommandLine.arguments.dropFirst())) })
