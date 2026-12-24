#!/bin/sh
# Compiles the exported iPhone and iPad project.
#   tools/release/ios.sh <exported folder> <out.ipa>
# Without a team, makes an unsigned file that only shows that it compiles, or
# for people who sign apps themselves. With APPLE_TEAM_ID, APPLE_API_KEY_FILE,
# APPLE_API_KEY_ID and APPLE_API_ISSUER, signs it and sends it to App Store Connect.
set -eu
from=$1 out=$2
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
set -- -project "$from/ChowkaBara.xcodeproj" -scheme ChowkaBara -configuration Release -destination generic/platform=iOS -archivePath "$work/game.xcarchive" -quiet
if [ -z "${APPLE_API_KEY_FILE:-}" ]; then
  xcodebuild archive "$@" CODE_SIGNING_ALLOWED=NO
  mkdir "$work/Payload"
  cp -R "$work/game.xcarchive/Products/Applications/"*.app "$work/Payload/"
  (cd "$work" && zip -qry game.ipa Payload)
  mv "$work/game.ipa" "$out"
  echo "made $out, unsigned"
else
  login="-allowProvisioningUpdates -authenticationKeyPath $APPLE_API_KEY_FILE -authenticationKeyID $APPLE_API_KEY_ID -authenticationKeyIssuerID $APPLE_API_ISSUER"
  # shellcheck disable=SC2086
  xcodebuild archive "$@" $login CODE_SIGN_STYLE=Automatic DEVELOPMENT_TEAM="$APPLE_TEAM_ID" CODE_SIGN_IDENTITY="Apple Development"
  cat > "$work/options.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>method</key><string>app-store-connect</string>
<key>destination</key><string>upload</string>
<key>teamID</key><string>$APPLE_TEAM_ID</string>
</dict></plist>
PLIST
  # shellcheck disable=SC2086
  xcodebuild -exportArchive -archivePath "$work/game.xcarchive" -exportOptionsPlist "$work/options.plist" -exportPath "$work/sent" $login
  echo "sent to App Store Connect"
fi
