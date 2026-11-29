# Vibe Snap: notes for agents

This app is written and maintained only by agents; Fredy doesn't review the code. Keep it the way it is now:
clean architecture, SOLID, small focused types, tests for every rule. Work in a git worktree off `origin/main`
(`.claude/worktrees/<branch>`), and when the work is done and verified, merge it into `main` and push. No pull requests.

## Layers (Package.swift)

Dependencies only point inwards: App → Platform → UI → Application → Domain.

- `SnapDomain`: entities and rules, pure geometry with no AppKit. `ZoneDetector` (which edge/corner the pointer
  is at, only outer edges count), `SnapLayout` (zone + width in grid columns → frame), `SnapSession` (the state
  machine for one drag: lock a column at an edge, widen/narrow with sideways movement, release when far away),
  `ScreenCoordinates` (Cocoa ↔ Accessibility flip), `WidthName` (a width as a fraction / full / fit, no words).
  Coordinates are Cocoa's global ones everywhere.
- `SnapApplication`: use cases and the ports (protocols) they need. `DragSnapController` turns pointer events into
  previews and the final move; `SnappingService` turns snapping on/off with the permission and the preference.
  `Ports.swift` lists every port. `SystemTiling.swift` names the macOS settings that clash with snapping
  (`MacTilingOption`: edge tiling, fill at the menu bar, Mission Control at the top) and the ports to read them
  and to word them as System Settings does. No AppKit here either.
- `SnapUI`: views only (the snap preview, the menu's header with the switch, the How It Works rows, the
  `TilingGuideView` listing each clashing macOS switch, `MenuBackdrop`: a nearly opaque layer over the menu's glass so
  it reads on any wallpaper) and `L10n`, the app's words. AppKit drawing, no system
  access, so snap-lab can draw them into PNGs.
- `SnapPlatform`: adapters for the ports: windows found and followed through the window server and moved through
  Accessibility (`ServerWindow`; never hit-test or look inside other apps' windows: Chrome and Electron apps build a
  costly accessibility tree for whoever does, and stall, window drags included), the window server's on-screen list,
  NSEvent global monitors, NSScreen, the preview panel, the Accessibility permission, the login item, UserDefaults,
  `MacTilingSettings` (reads `com.apple.WindowManager` / `com.apple.dock`) and `SystemSettingsTexts` (System
  Settings' own labels, read from its `.loctable` string tables in the person's macOS language).
- `UpdateCheck`: the GitHub release check shared with the other Vibe apps (same file; keep them in sync).
- `VibeSnap`: the composition root (`AppDelegate`), the menu bar menu, the updater, build info.
- `snap-lab`: the developer tool (below).

New behaviour goes in the domain or application layer with tests first; platform code stays thin.

## Languages

The app speaks the same 21 languages as the other Vibe apps (ar, de, en, es, fr, hi, id, it, ja, ko, ms, nl, pl,
pt-BR, ru, th, tr, uk, vi, zh-Hans, zh-Hant). Its words are in `Resources/Localization/<language>.lproj/
Localizable.strings`, which `build-app.sh` copies into the app; `CFBundleLocalizations` in Info.plist lists them.
Code only asks for `L10n.Key` cases (`L10n.text(.quit, name)`), never raw strings. To add a text: a case in
`L10n.Key`, then the key in every language's file (`LocalizationTests` fails until every language has it, with the
same placeholders; use `%1$@ %2$@` when there are two). Labels of macOS's own settings are not ours to translate:
`SystemSettingsTexts` quotes them from System Settings, so the menu says exactly what the person sees there. Each
switch in the menu is its own row that opens Settings at it: `x-apple.systempreferences:com.apple.Desktop-Settings
.extension?<anchor>`, with the pane's anchors (`MacTilingSettings.anchor`; list them with `osascript -e 'tell
application "System Settings" to get name of anchors of pane id "com.apple.Desktop-Settings.extension"'`).

## How snapping works

Drag a window by its title bar to an outer display edge:

- left / right edge → left / right column (top or bottom half near the corners);
- top edge → center column (top half of the left / right column near the corners);
- bottom edge near a corner → bottom half of that side's column.

The preview starts attached to windows already placed in columns (`NeighborFinder`: tall windows against a display
side, or chained edge to edge to one): the center column touches the window on its right or left, or fills the gap
between two; a side column fills up to its neighbor. Without neighbors it starts at a third (4 of 12 grid columns).
`ColumnPlan` holds the widths a column can take: the grid widths plus the one that fits ("Fit" when it's off the grid). While it shows, sideways movement steps through those widths, one every
70 pt: pulling away from the edge widens, pushing into it narrows (the mouse still reports movement when
the pointer is pinned). For the center column the free edge follows the pointer: attached to a window on its right, left widens;
otherwise right widens (up to full width) and left narrows (`ColumnPlan.widerDirection`). Moving 420 pt away
from a side edge, or 160 pt down from the top, drops the preview; Escape drops it until the button is released.
The numbers live in `SnapRules`. `windowGap` (the menu's Space Between Windows, remembered in UserDefaults
`snapping.windowGap`) shrinks the visible frame by half a gap into cells and each window by half a gap inside its
cell, so windows sit a whole gap from each other and from the screen's edges; neighbors count as touching a gap apart.

## Tools

```bash
swift test                                   # every rule and use case, with fakes; no permissions needed
swift run snap-lab help                    # the developer tool
swift run snap-lab simulate edge:left push:-140 move:140,0 at:70,1400 drop   # replay a drag, print previews
swift run snap-lab simulate --window 2293,0,1147,1407 edge:top drop   # …with a window already on the right
swift run snap-lab neighbors               # the real windows on screen and what each column would attach to
swift run snap-lab zones --display 3440x1440   # every zone's frame at every width
swift run snap-lab preview center 6 --out /tmp/p.png --dark   # draw the preview to a PNG and look at it
swift run snap-lab show left 5             # show the real preview panel for a few seconds
swift run snap-lab menu --dark --status permission --out /tmp/m.png   # draw the menu's custom rows
swift run snap-lab menu --lang es --tiling on --out /tmp/m.png   # …in Spanish, with every macOS switch on
swift run snap-lab tiling                  # the clashing macOS settings, on or off, in System Settings' words
swift run snap-lab tiling --open edgeTiling   # open System Settings right at that switch, as the menu does
swift run snap-lab trust                   # can this process use Accessibility / post events?
swift run snap-lab live --seconds 20       # the real snapping in this process, printing every press and decision
log stream --level debug --predicate 'subsystem == "com.fredymederos.VibeSnap"'   # the same from the running app
swift run snap-lab test-window             # a window to drag that prints its frame as it moves
swift run snap-lab drag --from 1300,988 --to 0,700 --push -140   # a real drag with synthetic events
swift scripts/make-icon.swift                # redraw Resources/AppIcon.icns and AppIcon-1024.png
CONFIG=debug scripts/build-app.sh --install  # build, sign, install to ~/Applications and launch
```

`window-at` and `drag` need the process running them (the terminal or Claude) to be allowed in System Settings →
Privacy & Security → Accessibility; the app itself needs the same permission to move windows. `build-app.sh` signs
with the Developer ID in the keychain so the permission survives rebuilds (an ad-hoc build loses it every time).
Every snap-lab command takes `--lang de` (any of the 21) to draw and word things in that language.
Debug builds accept `-DumpMenu FILE` (writes the real menu's items as text and quits; add `-AppleLanguages '(ja)'`
for another language), `-ShowPreview left|center|right-top…` (and `-PreviewSpan N`) to show a preview at launch, and
`-UpdateRepository owner/name` / `-CheckForUpdates YES` to try the updater.

## Watching real drags

Unit tests use fake windows; real drags have surprises, so check them for real after touching the drag path:
`snap-lab live` in one shell, then `snap-lab drag --from <title bar> --to <edge>` on a real app's window (TextEdit:
`osascript -e 'tell application "TextEdit" to make new document'`; read its frame with System Events), or drag by
hand. Lessons so far: Accessibility reports a dragged window's old position until the drag ends, so a window's
`frame` comes from the window server (`WindowServer.bounds`), which follows it live; and macOS starts moving a
window only after the pointer has travelled a while, so there's no deadline for the window to start moving.

Stage Manager: a window held over its strip (down the left side) for about a second is taken into the strip when
it's let go. So while the left column's preview shows and Stage Manager is on, `EventTapPointerFence` (an active
session event tap) holds the pointer just right of the strip (`StageManagerStripReader`: the widest thumbnail +
24 pt, at least 260 pt). The width still follows the mouse: `deltaX` reports its movement either way. Synthetic
drags (snap-lab drag) never set off Stage Manager's strip, so that part can only be checked by hand. A press on the strip itself (a
thumbnail being dragged onto the desktop) finds no window (`WindowServerLocator.pick`): Stage Manager moves those
itself, and Vibe Snap stays out of it. The tap also drops the fence on any button release, in case the app never hears it.

## Releases

`skills/release-vibe-snap/SKILL.md` runs a whole release (version, signed + notarized DMG, tag, GitHub
release). Installed copies find a new release within a day (Check for Updates… in the menu).
