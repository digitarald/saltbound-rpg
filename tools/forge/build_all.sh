#!/bin/bash
# Rebuild forged assets. No arguments: everything (needs Blender for sky, rocks,
# kit, people, regalia and villagers). Or name stages:  tools/forge/build_all.sh surfaces water
set -e
cd "$(dirname "$0")/../.."
B=${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}; G=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}; P=${PYTHON:-python3}
pack() { "$G" --headless --path . --script res://tools/forge/pack.gd -- "$@" | grep -E "packed|ERROR"; }
stages=("$@"); [ $# -eq 0 ] && stages=(terrain surfaces water foliage flora sky rocks kit people regalia villagers)
for stage in "${stages[@]}"; do
	echo "== $stage"
	case $stage in
		terrain)  $P tools/forge/terrain.py; pack height ;;
		surfaces) $P tools/forge/surfaces.py; pack a; pack b ;;
		water)    $P tools/forge/water_maps.py ;;
		foliage)  $P tools/forge/foliage_atlas.py ;;
		flora)    $P tools/forge/flora.py; pack meshes ;;
		sky)      "$B" -b --factory-startup -P tools/forge/sky.py -- > /dev/null; pack sky ;;
		rocks)    "$B" -b --factory-startup -P tools/forge/rocks.py -- > /dev/null; pack meshes ;;
		kit)      tools/forge/build_kit.sh ;;
		people)   tools/forge/build_people.sh ;;
		regalia)  "$G" --headless --path . --script res://tools/forge/dump_rig.gd | grep dumped; tools/forge/build_regalia.sh ;;
		villagers) tools/forge/build_villagers.sh ;;
		*) echo "unknown stage: $stage"; exit 1 ;;
	esac
done
echo "Done. Open the project once so Godot reimports changed images."
