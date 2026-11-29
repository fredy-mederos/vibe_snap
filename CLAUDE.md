# Vibe Window Magnet: notes for agents

This app is written and maintained only by agents; Fredy doesn't review the code. Keep it the way it is now:
clean architecture, SOLID, small focused types, tests for every rule. Work in a git worktree off `origin/main`
(`.claude/worktrees/<branch>`), and when the work is done and verified, merge it into `main` and push. No pull requests.

## Layers (Package.swift)

Dependencies only point inwards: App → Platform → Application → Domain.

- `MagnetDomain`: entities and rules, pure geometry with no AppKit. `ZoneDetector` (which edge/corner the pointer
  is at, only outer edges count), `SnapLayout` (zone + width in grid columns → frame), `SnapSession` (the state
  machine for one drag: lock a column at an edge, widen/narrow with sideways movement, release when far away),
  `ScreenCoordinates` (Cocoa ↔ Accessibility flip). Coordinates are Cocoa's global ones everywhere.
- `MagnetApplication`: use cases and the ports (protocols) they need. `DragSnapController` turns pointer events into
  previews and the final move; `SnappingService` turns snapping on/off with the permission and the preference.
  `Ports.swift` lists every port. No AppKit here either.
- `MagnetPlatform`: adapters for the ports: Accessibility windows, NSEvent global monitors, NSScreen, the preview
  panel, the Accessibility permission, the login item, UserDefaults.
- `UpdateCheck`: the GitHub release check shared with the other Vibe apps (same file; keep them in sync).
- `VibeWindowMagnet`: the composition root (`AppDelegate`), the menu bar menu, the updater, build info.
- `magnet-lab`: the developer tool (below).

New behaviour goes in the domain or application layer with tests first; platform code stays thin.

## How snapping works

Drag a window by its title bar to an outer display edge:

- left / right edge → left / right column (top or bottom half near the corners);
- top edge → center column (top half of the left / right column near the corners);
- bottom edge near a corner → bottom half of that side's column.

The preview starts at a third (4 of 12 grid columns). While it shows, sideways movement changes the width by one
column every 70 pt: pulling away from the edge widens, pushing into it narrows (the mouse still reports movement when
the pointer is pinned). For the center column, right widens (up to full width) and left narrows. Moving 420 pt away
from a side edge, or 160 pt down from the top, drops the preview; Escape drops it until the button is released.
The numbers live in `SnapRules`.

## Tools

```bash
swift test                                   # every rule and use case, with fakes; no permissions needed
swift run magnet-lab help                    # the developer tool
swift run magnet-lab simulate edge:left push:-140 move:140,0 at:70,1400 drop   # replay a drag, print previews
swift run magnet-lab zones --display 3440x1440   # every zone's frame at every width
swift run magnet-lab preview center 6 --out /tmp/p.png --dark   # draw the preview to a PNG and look at it
swift run magnet-lab show left 5             # show the real preview panel for a few seconds
swift run magnet-lab trust                   # can this process use Accessibility / post events?
swift run magnet-lab test-window             # a window to drag that prints its frame as it moves
swift run magnet-lab drag --from 1300,988 --to 0,700 --push -140   # a real drag with synthetic events
swift scripts/make-icon.swift                # redraw Resources/AppIcon.icns and AppIcon-1024.png
CONFIG=debug scripts/build-app.sh --install  # build, sign, install to ~/Applications and launch
```

`window-at` and `drag` need the process running them (the terminal or Claude) to be allowed in System Settings →
Privacy & Security → Accessibility; the app itself needs the same permission to move windows. `build-app.sh` signs
with the Developer ID in the keychain so the permission survives rebuilds (an ad-hoc build loses it every time).
Debug builds accept `-ShowPreview left|center|right-top…` (and `-PreviewSpan N`) to show a preview at launch, and
`-UpdateRepository owner/name` / `-CheckForUpdates YES` to try the updater.

## Releases

`skills/release-vibe-window-magnet/SKILL.md` runs a whole release (version, signed + notarized DMG, tag, GitHub
release). Installed copies find a new release within a day (Check for Updates… in the menu).
