#!/usr/bin/env bash
# Builds "Vibe Window Magnet.app" into dist/. Pass --install to copy it to ~/Applications and launch it.
#
# The app is signed with the Developer ID in the keychain when there is one (SIGN_IDENTITY picks another, "-" signs
# ad hoc). A stable signature matters here: macOS ties the Accessibility permission to it, so a build signed the
# same way keeps the permission, while an ad-hoc build has to be allowed again after every rebuild.
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${CONFIG:-release}"
APP="dist/Vibe Window Magnet.app"
# ARCHS="arm64 x86_64" builds a universal app (scripts/create_dmg.sh does, for releases); by default, for this Mac.
BUILD_ARGS=(-c "$CONFIG")
for arch in ${ARCHS:-}; do BUILD_ARGS+=(--arch "$arch"); done

swift build "${BUILD_ARGS[@]}" --product VibeWindowMagnet
BIN_DIR="$(swift build "${BUILD_ARGS[@]}" --show-bin-path)"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/VibeWindowMagnet" "$APP/Contents/MacOS/VibeWindowMagnet"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"   # regenerate with: swift scripts/make-icon.swift

# Stamp the build: build number = commit count, plus the commit ("+" when built with uncommitted changes) and
# build date (shown in the menu's version line).
PLIST="$APP/Contents/Info.plist"
BUILD_NUMBER="$(git rev-list --count HEAD 2>/dev/null || echo 0)"
COMMIT="$(git rev-parse --short HEAD 2>/dev/null || echo unknown)"
if [[ -n "$(git status --porcelain 2>/dev/null)" ]]; then COMMIT="$COMMIT+"; fi
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD_NUMBER" "$PLIST"
/usr/libexec/PlistBuddy -c "Add :VWMGitCommit string $COMMIT" "$PLIST"
/usr/libexec/PlistBuddy -c "Add :VWMBuildDate string $(date -u +%Y-%m-%dT%H:%M:%SZ)" "$PLIST"

if [[ -z "${SIGN_IDENTITY:-}" ]]; then
  SIGN_IDENTITY="$(security find-identity -v -p codesigning 2>/dev/null \
    | sed -n 's/.*"\(Developer ID Application: [^"]*\)".*/\1/p' | head -1)"
  SIGN_IDENTITY="${SIGN_IDENTITY:--}"
fi
if [[ "$SIGN_IDENTITY" == "-" ]]; then
  codesign --force --sign - "$APP"
else
  codesign --force --options runtime --sign "$SIGN_IDENTITY" "$APP"
fi
echo "Built $APP (build $BUILD_NUMBER, $COMMIT), signed by ${SIGN_IDENTITY/#-/ad hoc}"

if [[ "${1:-}" == "--install" ]]; then
  pkill -x VibeWindowMagnet 2>/dev/null || true
  # Wait for it to quit (up to 5 s): reopening too soon fails with error -600.
  for _ in $(seq 25); do pgrep -x VibeWindowMagnet >/dev/null || break; sleep 0.2; done
  rm -rf "$HOME/Applications/Vibe Window Magnet.app"
  mkdir -p "$HOME/Applications"
  cp -R "$APP" "$HOME/Applications/"
  open "$HOME/Applications/Vibe Window Magnet.app"
  echo "Installed to ~/Applications and launched"
fi
