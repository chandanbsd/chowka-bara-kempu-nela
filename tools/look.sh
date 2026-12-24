#!/bin/sh
# tools/look.sh <scene> <out.png> [WxH] [frames] [key=value ...]
G="${GODOT:-$HOME/Applications/Godot.app/Contents/MacOS/Godot}"
scene=$1; out=$2; size=${3:-1400x900}; frames=${4:-30}
[ $# -gt 4 ] && shift 4 || shift $#
"$G" --path "$(dirname "$0")/.." --resolution "$size" --script tools/shot.gd -- "$scene" "$out" "$frames" "$@" 2>&1 | grep -vE '^$|Godot Engine|^Metal' | head -30
