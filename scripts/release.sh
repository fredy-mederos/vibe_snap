#!/usr/bin/env bash
# Builds, signs, notarizes and staples dist/VibeWindowMagnet.dmg, ready to attach to a GitHub release. The
# release-vibe-window-magnet skill (skills/release-vibe-window-magnet) runs this as one step of a whole release.
#
# Usage: APP_SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" scripts/release.sh
# (notarize_dmg.sh says where the notary credentials come from)
set -euo pipefail
scripts="$(cd "$(dirname "$0")" && pwd)"

"$scripts/create_dmg.sh"
"$scripts/notarize_dmg.sh"
