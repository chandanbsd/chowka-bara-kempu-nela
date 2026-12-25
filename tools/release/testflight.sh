#!/bin/sh
# Builds the iPhone and iPad app on this Mac, signs it and sends it to App Store
# Connect, where it appears under TestFlight. Xcode has to be installed, but not
# opened or signed in.
#   tools/release/testflight.sh          build and send
#   tools/release/testflight.sh --check  only see that Apple knows the key and the app
# Reads APPLE_TEAM_ID, APPLE_API_KEY_ID and APPLE_API_ISSUER from
# ~/.appstoreconnect/release.env. See docs/RELEASING.md.
set -eu
cd "$(dirname "$0")/../.."
app=com.chandanbsd.kempunela home="$HOME/.appstoreconnect"
stop() { echo "$1" >&2; exit 1; }

case ${1:-} in ''|--check) ;; *) stop "Unknown option $1. Use --check or nothing." ;; esac
[ -f "$home/release.env" ] || stop "$home/release.env is missing. See docs/RELEASING.md."
# shellcheck disable=SC1091
. "$home/release.env"
for name in APPLE_TEAM_ID APPLE_API_KEY_ID APPLE_API_ISSUER; do
  eval "[ -n \"\${$name:-}\" ]" || stop "$name is not set in $home/release.env."
done
APPLE_API_KEY_FILE="$home/private_keys/AuthKey_$APPLE_API_KEY_ID.p8"
[ -f "$APPLE_API_KEY_FILE" ] || stop "$APPLE_API_KEY_FILE is missing."

# The command line tools alone cannot build for iPhone.
if ! xcodebuild -version >/dev/null 2>&1; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
  xcodebuild -version >/dev/null || stop "Xcode is not in /Applications."
fi

# Before the long build, not after it.
apps=$(xcrun altool --list-apps --filter-bundle-id "$app" --api-key "$APPLE_API_KEY_ID" --api-issuer "$APPLE_API_ISSUER" --output-format json 2>&1) \
  || stop "Apple did not accept the key: $apps"
case $apps in
  *"\"$app\""*) echo "Apple knows the key and the app" ;;
  *) stop "The key works, but App Store Connect has no app with the bundle ID $app. Create it there first." ;;
esac
[ "${1:-}" != --check ] || exit 0

godot=${GODOT:-$(tools/release/get_godot.sh "$HOME/godot" templates)}
mkdir -p build/ios && touch build/.gdignore
"$godot" --headless --path . --import
# With a window: without one Godot cannot prepare the graphics code.
"$godot" --rendering-method mobile --path . --export-release "iOS" build/ios/ChowkaBara.ipa
export APPLE_TEAM_ID APPLE_API_KEY_ID APPLE_API_ISSUER APPLE_API_KEY_FILE
tools/release/ios.sh build/ios unused.ipa
