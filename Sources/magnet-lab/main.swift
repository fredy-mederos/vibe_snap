import AppKit
import MagnetApplication
import MagnetDomain
import MagnetPlatform

// magnet-lab: tools for working on Vibe Window Magnet without clicking around by hand. See `magnet-lab help`.

let usage = """
magnet-lab: tools for developing Vibe Window Magnet

  magnet-lab displays
      The connected displays (Cocoa coordinates: origin bottom-left, y up).
  magnet-lab zones [--display WxH]
      Every zone's frame at every width, on the main display or a made-up one.
  magnet-lab neighbors
      The windows on screen now, and what a window snapped to each column would attach to (main display).
  magnet-lab simulate [--display WxH] [--window X,Y,W,H]... STEP...
      Replays a window drag through the real controller with a fake window and prints each preview and the
      final frame. Steps: at:X,Y (pointer jumps there), move:DX,DY (pointer moves, kept on the display),
      push:DX (the mouse moves sideways but the pointer is pinned, as at an edge), edge:left|right|top,
      esc, drop. A drag starts with a press in the middle of the display. --window places a window that's
      already there, for the dragged one to attach to (repeat it for several).
      e.g. magnet-lab simulate edge:left push:-140 drop
  magnet-lab preview ZONE [SPAN] [--out FILE.png] [--scale S] [--dark]
      Draws the snap preview for a zone (left, center, right, left-top…) and width (grid columns, default 4)
      into a PNG, without showing anything on screen.
  magnet-lab show ZONE [SPAN] [--seconds N]
      Shows the real preview panel on the main display for a few seconds.
  magnet-lab menu [--status on|off|permission] [--dark] [--out FILE.png]
      Draws the menu's custom rows (the header with the switch, How It Works) into a PNG. Run from the repo root.
  magnet-lab trust
      Whether this process may use Accessibility and post events (the windows and drag commands need it).
  magnet-lab window-at X,Y
      The window Accessibility finds at a point, as the app sees it at a press.
  magnet-lab test-window [--frame X,Y,W,H] [--seconds N]
      Opens a plain window to drag, and prints its frame whenever it moves or resizes.
  magnet-lab drag --from X,Y --to X,Y [--push DX] [--steps N]
      Drags with synthetic mouse events (press, move, push sideways at the end, release), as a person would.
"""

@MainActor
func run(_ arguments: [String]) -> Int32 {
    guard let command = arguments.first else { print(usage); return 0 }
    let options = Options(Array(arguments.dropFirst()))
    switch command {
    case "displays": return Lab.displays()
    case "zones": return Lab.zones(display: options.display())
    case "neighbors": return Lab.neighbors()
    case "simulate": return Lab.simulate(display: options.display(), steps: options.rest, placed: options.rects("window"))
    case "preview": return Lab.preview(options)
    case "show": return Lab.show(options)
    case "menu": return Lab.menu(options)
    case "trust": return Lab.trust()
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
