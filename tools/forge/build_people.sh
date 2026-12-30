#!/bin/bash
# Forge faces, skin, eyes and hair for both bodies, then fit them to the runtime rigs.
cd "$(dirname "$0")/../.."; B=${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}; G=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}; P=${PYTHON:-python3}
mkdir -p .build/forge/people
godot() { "$G" --headless --path . --script "res://tools/forge/$1" "${@:2}" 2>&1 | grep -E "dumped|packed|fitted|ERROR"; }
blend() { "$B" -b --factory-startup -P tools/forge/people.py -- "$@" 2>&1 | grep -E "FORGED|Error|line [0-9]"; }
godot dump_people.gd
$P tools/forge/strands.py & $P tools/forge/outfit.py &
for body in 0 1; do
	(
		blend head $body   # writes the head shape that the skin bake and every hairstyle read
		$P tools/forge/skin.py $body &
		for style in 0 1 2 3; do blend hair $body $style & done
		wait
	) &
done
wait
godot pack.gd -- meshes hair_ skin_ eyes_ brows_
godot fit_people.gd
