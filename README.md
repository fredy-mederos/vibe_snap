<img src="Resources/AppIcon-1024.png" width="80" alt="Vibe Snap icon" align="left" style="margin-right:16px" />

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)<br>[![Latest release](https://img.shields.io/github/v/release/fredy-mederos/vibe_snap)](https://github.com/fredy-mederos/vibe_snap/releases/latest)

<br clear="left"/>

# Vibe Snap

A small menu bar app that snaps windows into place while you drag them, made for wide displays.

Drag a window by its title bar to an edge of the screen and a preview shows where it will go:

| Drag to | The window takes |
| --- | --- |
| The left or right edge | The left or right column, the whole height |
| The top edge | The center column, the whole height |
| A corner (along any edge) | The top or bottom half of that side's column |

Windows attach to the ones you already placed: with a window on the right, a window dragged to the top edge lands
right next to it; between two windows, it fills the gap; a side column fills up to its neighbor. With nothing
there, the column starts at a third of the screen. **While the preview shows, move sideways to change its width**, in
twelfths of the screen (a sixth, a quarter, a third, five twelfths, a half, two thirds, three quarters): pull away
from the edge to make it wider, push into the edge to make it narrower. At the top edge, right is wider (all the way
to the full width) and left narrower. The preview shows the width as a fraction. Let go to snap; move well away from
the edge, or press Escape, to drop the preview.

The menu bar icon (a wide screen with its middle column filled) turns snapping on and off, opens the app at login and checks for updates.
It speaks 21 languages and follows your Mac's. Space Between Windows, in the menu, leaves a gap of 4 to 16 points
between snapped windows and around them.

macOS has window tiling of its own that fights with snapping: it also moves windows dragged to an edge. While any of
it is on, the menu lists each switch to turn off, one by one, in the exact words System Settings uses in your
language, and whether it's still on; click one and System Settings opens right at it. In English they are, in System Settings → Desktop & Dock:

- Desktop & Stage Manager: "Stage Manager" (its strip on the left takes in windows dropped at the left edge)
- Windows: "Drag windows to left or right edge of screen to tile"
- Windows: "Drag windows to menu bar to fill screen"
- Mission Control: "Drag windows to top of screen to enter Mission Control"

## Download

**[Download VibeSnap.dmg](https://github.com/fredy-mederos/vibe_snap/releases/latest/download/VibeSnap.dmg)**
(for macOS 14 or later on Apple silicon and Intel), open it and drag Vibe Snap into Applications.

Vibe Snap was called Vibe Window Magnet in version 1.0.0. If you had it, quit it and move it to the Trash after
installing Vibe Snap, then allow Vibe Snap in Accessibility (it's a new app to macOS).

The first time it starts, macOS asks to allow it in System Settings → Privacy & Security → Accessibility: moving
other apps' windows needs that. Snapping starts as soon as it's allowed.

It tells you when there's a new version: Check for Updates… in its menu turns into Update Available.

## Build and run

```bash
swift test                                   # unit tests
CONFIG=debug scripts/build-app.sh --install  # builds "dist/Vibe Snap.app", installs it to ~/Applications, launches it
swift run snap-lab help                    # developer tool: simulate drags, draw previews, drive real windows
```

[CLAUDE.md](CLAUDE.md) explains the architecture (domain, application, platform and app layers) and the tools.

## Releasing

`scripts/release.sh` builds the app for Apple silicon and Intel, signs it with a Developer ID (with the hardened
runtime), packs it into `dist/VibeSnap.dmg`, has Apple notarize it and staples the ticket. The
`release-vibe-snap` skill (`skills/`) runs a whole release and publishes it on GitHub.
