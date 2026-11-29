---
name: release-vibe-window-magnet
description: "Publish a Vibe Window Magnet release end-to-end: check the repository, resolve the version, build a signed and notarized VibeWindowMagnet.dmg, tag it and publish a GitHub release with the DMG. Use when asked to release or publish Vibe Window Magnet, cut a new version, or upload a DMG to GitHub. Not for `scripts/build-app.sh --install`, which only installs a local build."
---

# Release Vibe Window Magnet

Installed copies ask GitHub for the newest release (`Sources/VibeWindowMagnet/AppUpdater.swift`) at launch and once a
day. They compare the tag (`vX.Y.Z`) with their own version and offer the attached `VibeWindowMagnet.dmg`.

## Workflow

1. Check pending changes: `git status`. Releases are made from `main` with everything committed and pushed; run
   `swift test` first.
2. Resolve the version: `scripts/version.sh` prints the app's version; `git tag --list 'v*' --sort=-v:refname | head -1`
   is the latest tag. No tag yet, or the app's version is newer: use it. Same as the latest tag: bump the minor
   version (`X.Y.Z` → `X.(Y+1).0`), `scripts/version.sh X.Y.Z`, commit `Resources/Info.plist` as
   `Bump version to X.Y.Z`.
3. Build, sign, notarize, staple (credentials: the App Store Connect key in `~/.appstoreconnect`, see
   `scripts/notarize_dmg.sh`):
```bash
APP_SIGN_IDENTITY="Developer ID Application: Fredy Mederos Leon (R72WZKM2MR)" scripts/release.sh
```
   If it fails, stop and report the error.
4. `git push`, then `git tag vX.Y.Z && git push origin vX.Y.Z`.
5. Publish:
```bash
gh release create vX.Y.Z dist/VibeWindowMagnet.dmg --repo fredy-mederos/vibe_window_magnet \
  --title "Vibe Window Magnet vX.Y.Z" --notes-file <(scripts/release-notes.sh vX.Y.Z)
```
6. Check: `curl -s https://api.github.com/repos/fredy-mederos/vibe_window_magnet/releases/latest | grep -E '"(tag_name|browser_download_url)"'`
   shows `vX.Y.Z` and `VibeWindowMagnet.dmg`.

## Guardrails

- Never tag or publish when tests, the build, signing or notarization failed.
- Never publish a build made from uncommitted changes (`scripts/create_dmg.sh` refuses them unless `ALLOW_DIRTY=1`,
  which is only for test builds).
