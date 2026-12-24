#!/bin/sh
# Turns the exported Linux game into an AppImage, one file that runs anywhere,
# and a plain archive.
#   tools/release/linux.sh <x86_64|arm64> <exported file> <out folder> <version>
set -eu
arch=$1 game=$2 out=$3 version=$4 here=$(cd "$(dirname "$0")" && pwd)
# The part that starts an AppImage: github.com/AppImage/type2-runtime, 20251108.
case $arch in
  x86_64) runtime=x86_64 sum=2fca8b443c92510f1483a883f60061ad09b46b978b2631c807cd873a47ec260d ;;
  arm64) runtime=aarch64 sum=00cbdfcf917cc6c0ff6d3347d59e0ca1f7f45a6df1a428a0d6d8a78664d87444 ;;
  *) echo "unknown kind of computer: $arch" >&2; exit 1 ;;
esac
id=com.chandanbsd.kempunela name="ChowkaBara-$version-linux-$arch"
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
mkdir -p "$out" "$work/$name" "$work/AppDir/usr/bin" "$work/AppDir/usr/share/metainfo"

install -m 755 "$game" "$work/$name/ChowkaBara"
cp "$here/$id.desktop" "$work/$name/"
cp "$here/../../icons/linux.png" "$work/$name/$id.png"
tar -czf "$out/$name.tar.gz" -C "$work" "$name"

install -m 755 "$game" "$work/AppDir/usr/bin/ChowkaBara"
cp "$here/$id.desktop" "$work/AppDir/"
cp "$here/$id.metainfo.xml" "$work/AppDir/usr/share/metainfo/"
cp "$here/../../icons/linux.png" "$work/AppDir/$id.png"
ln -s "$id.png" "$work/AppDir/.DirIcon"
ln -s usr/bin/ChowkaBara "$work/AppDir/AppRun"
curl -fsSL --retry 5 -o "$work/runtime" "https://github.com/AppImage/type2-runtime/releases/download/20251108/runtime-$runtime"
echo "$sum  $work/runtime" | sha256sum -c - >/dev/null
mksquashfs "$work/AppDir" "$work/files" -root-owned -noappend -comp zstd -quiet >/dev/null
cat "$work/runtime" "$work/files" > "$out/$name.AppImage"
chmod +x "$out/$name.AppImage"
echo "made $out/$name.AppImage and $name.tar.gz"
