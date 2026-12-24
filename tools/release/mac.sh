#!/bin/sh
# Turns the exported Mac app into a disk image.
#   tools/release/mac.sh <exported.zip> <out.dmg>
# With MACOS_IDENTITY set ("Developer ID Application: ..."), signs it properly.
# With APPLE_API_KEY_FILE, APPLE_API_KEY_ID and APPLE_API_ISSUER as well, has
# Apple check it, so that it opens without a warning.
set -eu
zip=$1 out=$2 here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
mkdir "$work/disk"
ditto -x -k "$zip" "$work/app"
mv "$work/app/"*.app "$work/disk/Chowka Bara.app"
app="$work/disk/Chowka Bara.app"
if [ -n "${MACOS_IDENTITY:-}" ]; then
  codesign --force --options runtime --timestamp --entitlements "$here/mac.entitlements" --sign "$MACOS_IDENTITY" "$app"
fi
codesign --verify --deep --strict "$app"
ln -s /Applications "$work/disk/Applications"
hdiutil create -quiet -volname "Chowka Bara" -srcfolder "$work/disk" -format UDZO -ov "$out"
if [ -n "${MACOS_IDENTITY:-}" ]; then
  codesign --timestamp --sign "$MACOS_IDENTITY" "$out"
  if [ -n "${APPLE_API_KEY_FILE:-}" ]; then
    xcrun notarytool submit "$out" --wait --key "$APPLE_API_KEY_FILE" --key-id "$APPLE_API_KEY_ID" --issuer "$APPLE_API_ISSUER"
    xcrun stapler staple "$out"
  fi
fi
echo "made $out"
