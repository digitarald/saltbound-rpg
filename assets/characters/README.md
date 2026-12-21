# Authored Saltbound characters

Saltbound uses the free Standard editions of Quaternius's Universal Base Characters, Modular Character Outfits — Fantasy, and Universal Animation Library. The original packages each include a CC0 1.0 public-domain dedication, copied verbatim in `licenses/`. Both bodies and every hairstyle can be selected independently of pronouns.

Official sources:
- https://quaternius.com/packs/universalbasecharacters.html
- https://quaternius.itch.io/universal-base-characters
- https://quaternius.itch.io/modular-character-outfits-fantasy
- https://quaternius.itch.io/universal-animation-library

The runtime scenes `hero_0.scn` (Broad) and `hero_1.scn` (Slender) use the actual 65-bone Ranger skeleton and skinned outfit. Base-character face/neck, eyes, eyebrows, and four authored hairstyles are bound to that skeleton. The hood is hidden. Saltbound's original celestial-bronze sword is attached to `hand_r`. No paid Source edition was used. Original archive hashes and the actual CC0 license notices are recorded alongside the runtime scenes.

Each scene includes 11 authored clips: Sword_Idle, Idle_Loop, Walk_Loop, Jog_Fwd_Loop, Sprint_Loop, Sword_Attack, Roll, Hit_Chest, Death01, Spell_Simple_Shoot, and Interact. Sword_Attack is cropped to source seconds 0.10–1.25 and Roll to 0.00–1.20, retaining the actual anticipation, contact, and recovery poses. Gameplay movement owns world translation. Horizontal net root travel is removed during preparation; authored vertical body motion remains. The adapter uses an AnimationTree with cyclic locomotion, filtered upper-body actions and captured-pose transitions. Each repeated action is explicitly rewound, while the gait continues underneath it. No procedural joint oscillation drives these characters.

Version 1.3 adds bounded directional foot-path adaptation in `scripts/directional_footwork.gd`. The shipped bank does not include backward or strafe clips. Instead, the existing authored gait supplies cadence and vertical foot lift, and a two-bone leg solve redirects horizontal steps for retreat and lateral movement while retaining the authored pelvis, torso and foot orientation. It is a procedural adaptation of licensed animation, not newly recorded motion or terrain-contact foot IK. Captured-pose entry blends remain active; rolls and death bypass the directional correction. Use the animation gallery keys 6–9 to inspect forward, retreat, left and right movement on both bodies.

Painted albedo, normal, roughness and ORM maps are shared external PNGs. Ranger and face atlases are capped at 2048px; hair, eyes and hands at 1024px. Mipmaps are enabled. Runtime dye shaders preserve painted skin detail and recolor the green clothing while retaining leather and metal. Material instances share the texture resources. Each compressed scene is approximately 2.1MiB and the shared source textures total 30.8MiB.

Preparation is implemented in `tools/assets/prepare_characters.gd`; direct glTF inspection is available in `tools/assets/inspect_characters.gd`. The adapter lives in `scripts/character_visual.gd`. The original sword is stored as `bronze_sword.scn` for the preparation tool. Prepared character bundles are required; there is no second fallback character implementation. All surfaces use per-character shaders so near-camera fading works in WebGL, including the eyes and weapon. Original materials remain owned by their mesh until destruction to keep deferred renderer updates valid.

The 32 character/environment texture imports use GPU compression for the web build. Source PNG/JPEG files and their dimensions remain unchanged.
