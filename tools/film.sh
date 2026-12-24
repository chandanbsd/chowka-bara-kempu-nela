#!/bin/sh
# Films the game playing itself.  tools/film.sh <WxH> <phone|tablet|desktop> <out.mp4>
set -eu
G="${GODOT:-$HOME/Applications/Godot.app/Contents/MacOS/Godot}"
here=$(cd "$(dirname "$0")/.." && pwd); work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
w=${1%x*} h=${1#*x}
[ "$2" = desktop ] && look=forward_plus || look=mobile
# Godot films at the project's own size, so give it a stand-in with another.
mkdir "$work/game"
for part in "$here"/* "$here/.godot"; do
  [ "$(basename "$part")" = project.godot ] || ln -s "$part" "$work/game/"
done
sed "s/^window\/size\/viewport_width=.*/window\/size\/viewport_width=$w/; s/^window\/size\/viewport_height=.*/window\/size\/viewport_height=$h\nwindow\/size\/borderless=true/" "$here/project.godot" > "$work/game/project.godot"
"$G" --path "$work/game" --rendering-method $look --write-movie "$work/f.png" --fixed-fps 30 --script tools/showcase.gd -- "$1" "$2" > "$work/log" 2>&1
if grep -E 'SCRIPT ERROR|^ERROR' "$work/log"; then exit 1; fi
first=$(sed -n 's/^START //p' "$work/log"); last=$(sed -n 's/^END //p' "$work/log")
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
swift -suppress-warnings "$here/tools/film.swift" "$work" "$first" "$last" "$work/film.mp4" | grep "$1"
mv "$work/film.mp4" "$3"
