#!/bin/bash
# Forge villagers side by side, then pack them and bake their moves. Names rebuild
# single people:  tools/forge/build_villagers.sh lia dimos
cd "$(dirname "$0")/../.."; B=${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}; G=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}
names=("$@"); [ ${#names[@]} -eq 0 ] && names=($($B -b --factory-startup -P tools/forge/villagers.py -- list 2>/dev/null | sed -n 's/^NAMES //p'))
printf '%s\n' "${names[@]}" | xargs -P 6 -I{} sh -c "$B -b --factory-startup -P tools/forge/villagers.py -- {} 2>&1 | grep -E 'FORGED|Error|line [0-9]'"
"$G" --headless --path . --script res://tools/forge/villagers.gd 2>&1 | grep -E "packed|ERROR|at:"
