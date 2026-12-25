#!/bin/sh
# Turns the exported Mac app into a package for the Mac App Store.
#   tools/release/mac_store.sh <exported.zip> <folder>
# Puts the app into an Xcode archive, which Xcode then signs. With APPLE_TEAM_ID,
# APPLE_API_KEY_FILE, APPLE_API_KEY_ID and APPLE_API_ISSUER set, signs it and
# sends it to App Store Connect. The first time, that makes a distribution and an
# installer certificate in the Apple account. Without them, only makes the archive.
set -eu
zip=$1 out=$2 here=$(cd "$(dirname "$0")" && pwd)
rm -rf "$out/ChowkaBara.xcarchive"
mkdir -p "$out/ChowkaBara.xcarchive/Products/Applications" "$out/unpacked"
rm -rf "$out/unpacked/"*.app
ditto -x -k "$zip" "$out/unpacked"
app="$out/ChowkaBara.xcarchive/Products/Applications/Chowka Bara.app"
mv "$out/unpacked/"*.app "$app"
read_plist() { plutil -extract "$1" raw "$app/Contents/Info.plist"; }

# Xcode copies the permissions from this signature into the real one.
codesign --force --options runtime --entitlements "$here/mac.entitlements" --sign - "$app"
codesign --verify --deep --strict "$app"
cat > "$out/ChowkaBara.xcarchive/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>ApplicationProperties</key><dict>
<key>ApplicationPath</key><string>Applications/Chowka Bara.app</string>
<key>Architectures</key><array><string>x86_64</string><string>arm64</string></array>
<key>CFBundleIdentifier</key><string>$(read_plist CFBundleIdentifier)</string>
<key>CFBundleShortVersionString</key><string>$(read_plist CFBundleShortVersionString)</string>
<key>CFBundleVersion</key><string>$(read_plist CFBundleVersion)</string>
<key>SigningIdentity</key><string>-</string>
<key>Team</key><string>${APPLE_TEAM_ID:-}</string>
</dict>
<key>ArchiveVersion</key><integer>2</integer>
<key>CreationDate</key><date>$(date -u +%Y-%m-%dT%H:%M:%SZ)</date>
<key>Name</key><string>ChowkaBara</string>
<key>SchemeName</key><string>ChowkaBara</string>
</dict></plist>
PLIST
echo "made $out/ChowkaBara.xcarchive"
[ -n "${APPLE_API_KEY_FILE:-}" ] || exit 0

cat > "$out/options.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>method</key><string>app-store-connect</string>
<key>destination</key><string>upload</string>
<key>teamID</key><string>$APPLE_TEAM_ID</string>
</dict></plist>
PLIST
xcodebuild -exportArchive -archivePath "$out/ChowkaBara.xcarchive" -exportOptionsPlist "$out/options.plist" -exportPath "$out/sent" \
  -allowProvisioningUpdates -authenticationKeyPath "$APPLE_API_KEY_FILE" -authenticationKeyID "$APPLE_API_KEY_ID" -authenticationKeyIssuerID "$APPLE_API_ISSUER"
echo "sent to App Store Connect"
