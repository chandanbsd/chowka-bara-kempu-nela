#!/bin/sh
# Gets Godot, and its export templates if asked, on a build machine. Files are
# checked against the fingerprints published with the release.
#   tools/release/get_godot.sh <folder> [templates]
set -eu
VERSION=4.8 KEEP="version.txt icudt_godot.dat android_release.apk android_source.zip ios.zip macos.zip
linux_release.x86_64 linux_release.arm64 windows_release_x86_64.exe windows_release_arm64.exe"
to=$1; mkdir -p "$to"; to=$(cd "$to" && pwd)
from=https://github.com/godotengine/godot/releases/download/$VERSION-stable
get() { [ -f "$to/$1" ] || curl -fsSL --retry 5 --retry-all-errors -o "$to/$1" "$from/$1"; }
check() { (cd "$to" && grep "  $1\$" SHA512-SUMS.txt | shasum -a 512 -c - >&2); }
get SHA512-SUMS.txt
case $(uname -s)-$(uname -m) in
  Darwin-*) zip=Godot_v$VERSION-stable_macos.$(uname -m).zip run="$to/Godot.app/Contents/MacOS/Godot" templates="$HOME/Library/Application Support/Godot/export_templates" ;;
  *) zip=Godot_v$VERSION-stable_linux.$(uname -m).zip run="$to/Godot_v$VERSION-stable_linux.$(uname -m)" templates="$HOME/.local/share/godot/export_templates" ;;
esac
if [ ! -x "$run" ]; then get "$zip"; check "$zip"; unzip -qo "$to/$zip" -d "$to"; rm "$to/$zip"; fi
if [ "${2:-}" = templates ] && [ ! -d "$templates/$VERSION.stable" ]; then
  tpz=Godot_v$VERSION-stable_export_templates.tpz
  get $tpz; check $tpz; mkdir -p "$templates"
  # shellcheck disable=SC2046
  unzip -qo "$to/$tpz" $(for f in $KEEP; do echo "templates/$f"; done) -d "$to/x"
  mv "$to/x/templates" "$templates/$VERSION.stable"; rm -r "$to/x" "$to/$tpz"
fi
echo "$run"
