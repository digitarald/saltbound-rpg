#!/bin/bash
# Forge every architectural asset, a few Blender processes at a time, then pack.
cd "$(dirname "$0")/../.."; B=${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}; G=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}
names=("$@"); [ ${#names[@]} -eq 0 ] && names=($($B -b --factory-startup -P tools/forge/architecture.py -- list 2>/dev/null | sed -n 's/^NAMES //p'))
printf '%s\n' "${names[@]}" | xargs -n 1 -P 6 -I{} sh -c "$B -b --factory-startup -P tools/forge/architecture.py -- {} 2>&1 | grep -E 'FORGED|Error|line [0-9]'"
$G --headless --path . --script res://tools/forge/pack.gd -- meshes "${names[@]}" | tail -1
