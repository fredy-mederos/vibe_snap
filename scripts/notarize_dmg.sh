#!/usr/bin/env bash
# Has Apple notarize dist/VibeWindowMagnet.dmg and staples the ticket to it, so it opens without a warning.
#
# Credentials, the first that's set:
#   an App Store Connect API key: NOTARY_KEY (the .p8 file), NOTARY_KEY_ID, NOTARY_ISSUER; by default read from
#     ~/.appstoreconnect/config (ASC_KEY_ID, ASC_ISSUER_ID) and ~/.appstoreconnect/private_keys/AuthKey_<id>.p8
#   a keychain profile: NOTARY_KEYCHAIN_PROFILE=<profile>
#   an Apple ID with an app-specific password: NOTARY_APPLE_ID, NOTARY_TEAM_ID, NOTARY_PASSWORD
set -euo pipefail
cd "$(dirname "$0")/.."

dmg="dist/VibeWindowMagnet.dmg"

asc_config="$HOME/.appstoreconnect/config"
if [[ -z "${NOTARY_KEY_ID:-}" && -z "${NOTARY_KEYCHAIN_PROFILE:-}" && -z "${NOTARY_APPLE_ID:-}" && -f "$asc_config" ]]; then
  NOTARY_KEY_ID="$(sed -n 's/^ASC_KEY_ID=//p' "$asc_config" | tr -d '"'"'"' ')"
  NOTARY_ISSUER="$(sed -n 's/^ASC_ISSUER_ID=//p' "$asc_config" | tr -d '"'"'"' ')"
  NOTARY_KEY="${NOTARY_KEY:-$HOME/.appstoreconnect/private_keys/AuthKey_$NOTARY_KEY_ID.p8}"
fi

if [[ -n "${NOTARY_KEY_ID:-}" ]]; then
  : "${NOTARY_ISSUER:?Set NOTARY_ISSUER}"
  : "${NOTARY_KEY:?Set NOTARY_KEY to the .p8 file}"
  auth=(--key "$NOTARY_KEY" --key-id "$NOTARY_KEY_ID" --issuer "$NOTARY_ISSUER")
elif [[ -n "${NOTARY_KEYCHAIN_PROFILE:-}" ]]; then
  auth=(--keychain-profile "$NOTARY_KEYCHAIN_PROFILE")
else
  : "${NOTARY_APPLE_ID:?Set NOTARY_KEY_ID, NOTARY_KEYCHAIN_PROFILE, or NOTARY_APPLE_ID, NOTARY_TEAM_ID and NOTARY_PASSWORD}"
  : "${NOTARY_TEAM_ID:?Set NOTARY_TEAM_ID}"
  : "${NOTARY_PASSWORD:?Set NOTARY_PASSWORD}"
  auth=(--apple-id "$NOTARY_APPLE_ID" --team-id "$NOTARY_TEAM_ID" --password "$NOTARY_PASSWORD")
fi

echo "Sending $dmg to Apple's notary service and waiting for the result (usually a few minutes)…"
result=$(xcrun notarytool submit "$dmg" "${auth[@]}" --wait --output-format json)
status=$(/usr/bin/plutil -extract status raw -o - - <<< "$result" 2>/dev/null || echo "unknown")
if [[ "$status" != "Accepted" ]]; then
  echo "Notarization: $status" >&2
  id=$(/usr/bin/plutil -extract id raw -o - - <<< "$result" 2>/dev/null || true)
  if [[ -n "$id" ]]; then xcrun notarytool log "$id" "${auth[@]}" >&2; fi
  exit 1
fi

xcrun stapler staple "$dmg"
xcrun stapler validate "$dmg"
spctl --assess --type open --context context:primary-signature --verbose "$dmg"
echo "Notarized and stapled: $dmg"
