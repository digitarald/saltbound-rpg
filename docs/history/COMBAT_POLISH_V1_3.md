# Combat and animation polish — version 1.3

Both combatants now use `melee_contact.gd` for solid-world obstruction, height overlap, reach and facing checks. The hero's nearest-enemy selection also excludes obstructed targets. Divine gifts retain their separate radial policy. The memorial fixture which previously allowed 18 hero damage and 12 enemy damage through solid stone now deals zero in both directions.

Enemy pursuit uses a bounded short-range ray fan, including capsule width, to steer around local obstacles. It keeps the direct approach when clear, remembers a detour side while blocked, and refuses to begin a normal windup through solid cover. In the shipped memorial geometry, the actual wraith moves from its original spawn around the obstacle and lands its first legal hit after 122 physics frames; the contact ray is clear. This is local steering, not a general navigation mesh/pathfinding system.

Ordinary attack telegraphs now show their directional area plus the existing one-metre close-contact disc. Guardian slams remain complete circles. The telegraph mesh uses the same angular threshold and radii as contact validation. Enemy visual posing now advances at render rate while AI and contact timing remain in physics.

Directional attack footwork now consumes local movement direction. Because the packaged animation bank has no backward/strafe clips, a bounded two-bone leg solve redirects the authored horizontal foot path while retaining cadence, incoming foot height, authored pelvis/torso and foot orientation. This is a procedural adaptation of existing licensed assets, not new motion capture. It bypasses rolls/death, blends direction changes, limits side steps, and shortens unreachable horizontal steps instead of lifting planted feet. Captured-pose transitions remain unchanged; the comparison against forward-only motion shows up to about 8.6 cm of foot-height difference during the pose entry blend, while the actual leg solve changes its incoming foot height by less than a micrometre in the focused fixture. A rendered Compatibility review inspected both rigs in all four travel directions, paused poses and recovery; upper-body facing remained stable and foot paths changed with travel. Native Metal frame pacing and subjective feel still need desktop assessment.

`CharacterVisual.set_camera_visibility(weight)` propagates native mesh transparency to skin, clothing, hair and the sword. It does not fight `hero.gd`'s node visibility. This property targets Forward+/Mobile; Compatibility rendering does not certify native fade appearance.

`Enemy.restore_defeated()` reconstructs a settled, nonhostile guardian without replaying damage, rewards, effects or the defeated signal. It disables collider/telegraphs and applies the existing defeat end pose directly.

## Verification

`tests/fixes_combat.gd` passes 81/81 native headless checks: actual-world AI pursuit, obstructed/open/vertical melee, telegraph bounds, settled guardian reconstruction, all three adapted movement directions on both rigs, finite skeletal poses, torso preservation, immediate action/interrupt continuity, height bounds, and camera fade propagation. The existing 220-check animation regression suite also passed after the directional implementation. Final evidence lives in `outputs/evidence/v1.3/combat` beside the project.

Run the focused suite from the project directory:

```sh
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tests/fixes_combat.gd --log-file /tmp/saltbound-combat-fixes.log
```

For visual inspection, open `tests/animation_gallery.tscn`: 6 advances, 7 retreats, 8 steps left, and 9 steps right; Space pauses, N advances a frame, and L uses quarter speed. The travel lanes loop to keep both bodies in view; their animation phases continue through lane resets.

The current three-step combo still reuses one authored attack clip; this update does not claim distinct newly authored combo cuts. Native Metal frame pacing, physical controller input and subjective audio are separate desktop checks.
