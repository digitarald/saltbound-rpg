# Saltbound animation review

Version 1.3 adds directional lower-body adaptation, contact obstruction and native close-camera transparency; see [combat polish](COMBAT_POLISH_V1_3.md) and [current verification](IMPROVEMENT_VERIFICATION.md). The following records the foundational 1.2 replay/blending fix.

## Version 1.2 root cause

The missing second strike was reproduced against the exact 1.1 release archive. At 0.60 seconds into the first action, the AnimationPlayer was at 1.0147 seconds of the 1.15-second source clip. Requesting the second attack left the playback position at 1.0147 instead of restarting. Gameplay reset its damage clock independently, allowing a second hit with no corresponding swing. The old input policy also rejected fast follow-up clicks until the last 0.18 seconds of recovery.

## Final animation architecture

`action_timing.gd` defines durations and blade contacts shared by gameplay and presentation. `hero.gd` remains authoritative for action admission, costs, damage, interruption and displacement. `character_visual.gd` owns the skinned model and customization. `character_motion.gd` owns a manually advanced, engine-native AnimationTree.

The tree combines an independently running idle with a continuously blended walk/jog/sprint space. Cyclic synchronization, measured left-foot offsets and speed-based cadence keep footfall phase through speed changes. Locomotion continues underneath actions. A spine-and-descendants filter applies the action to the upper body while moving; a smoothly weighted full-body layer supplies the planted stance when stationary. Rolls and death use the whole body. Footstep particles follow the gait cycle rather than an unrelated timer.

Every accepted action explicitly seeks both action tracks to zero. A per-instance static pose resource captures the entire displayed skeleton at the interruption, including unfinished blends. A short smoothstep transition blends from that pose into the new action. Recovery fades into the current locomotion before a one-shot freezes. Repeated attacks therefore restart without snapping to the first pose. Skeletal playback advances on render frames; movement and hit timing remain fixed-step physics. Snap turning on attack acquisition and roll direction is replaced by eased facing.

## Action and cancellation contract

| Trigger | Visible behavior | Gameplay behavior |
| --- | --- | --- |
| Fast second attack edge | A second complete authored swing | One buffered follow-up, consumed during recovery; no indefinite queue |
| Ordinary/finisher attack | 0.68 / 0.82 second action | Contact at 0.19 / 0.23 seconds; third-hit damage unchanged |
| Moving attack | Animated upper-body strike over continuing gait | Existing camera-relative movement and reduced attack speed retained |
| Dodge | 0.66 second roll, blended entry/recovery | 3.2 m uninterrupted travel, 0.34 second protection; cancels attack |
| Hurt | Short chest reaction; character remains visible | Cancels pending blade contact, queued actions and vulnerable roll travel |
| Gift or heal during another action | Waits for an admissible action window | Rejected actions consume no focus or ambrosia |
| Pause, dialogue or focus loss | Settles out of the cancelled action | Clears pending damage and input; no stale swing on resume |
| Death / revive | Fall holds its last pose; revive blends to idle | Dead actors reject attacks; retry clears all action locks |
| Enemy strike / stagger | Windup progresses into contact and follow-through; recoil eases out | Existing telegraph timing, damage and AI behavior retained |

The three combo steps still reuse the licensed authored Sword_Attack clip, with the third given a longer duration. This update fixes retriggering and blending; it does not claim three newly authored attack animations, motion matching, or foot IK.

## Evidence

The focused skeletal suite measures actual bone poses for both bodies at 30, 60 and 144 Hz, including six consecutive strikes, moving attacks, interruption chains, death and revive. The largest immediate retrigger change is approximately 0.001 radians (quaternion measurement precision), rather than a jump to the start pose. Controller checks route raw mouse press/release events, including a double-click, and count accepted actions and real damage contacts. Gameplay checks cover hit cancellation, resource gating, roll recovery, modal input and old saves.

Rendered review used the official Godot 4.7.2 Web Editor (Compatibility). The first and second strikes were stepped to matching contact poses on both models; locomotion blends, moving attacks and the hit-to-roll transition were inspected. The updated full adventure also opened through character creation and arrival, and was exercised with movement, repeated strikes, sprint, dodge and pause. These are fixture and smoke checks, not a complete human playthrough.

Native desktop rendering still cannot launch in this execution environment (process exits at WindowServer initialization). Native headless gameplay and bundle verification are distinct from the browser visual review. Physical mouse capture, gamepad hardware, native Metal frame pacing and subjective audio remain unverified. The browser's editor networking warnings are not gameplay animation errors.

Run the focused suite:

```sh
/Applications/Godot.app/Contents/MacOS/Godot --headless --path saltbound --script res://tests/animation_regression.gd --log-file /tmp/saltbound-animation-tests.log
```

Run `tests/animation_gallery.tscn` in Godot for a repeatable visual sequence. Space pauses, N advances one frame, L selects quarter speed, and 1–5 select motion groups. The fixture uses scripted actions and does not replace the actual-input combat route tests.
