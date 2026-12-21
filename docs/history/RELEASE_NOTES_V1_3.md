# Saltbound 1.3 — grounded movement and complete controls

Controller menus now have explicit accept/cancel bindings, predictable focus, and readable scrollable panels. Larger text applies to choices and form controls as well as prose. Prompts follow the active input device, and starting a replacement adventure makes the one-save consequence clear.

Sprint exhaustion recovers in a stable state; the left stick button sprints, V toggles deliberate walking, and look sensitivity affects both mouse and right stick. Close camera collision fades the hero to keep the view readable. Finishers require their actual stamina cost. Shared contact validation prevents ordinary melee from passing through solid scenery; enemies steer around nearby obstacles.

Trunks, pillars, the Moonwell and mural now have simple collision. The landing deck meets its physical floor and ends at a visible rail within the playable shoreline. Foliage pigment uses world-space orientation. Existing Moonwell checkpoints migrate to a clear approach position.

Moving attacks now adapt their footwork to retreat and side steps while preserving the authored upper-body action. Enemy posing runs at render rate, and directional warning shapes reflect the actual attack area. This uses the existing animation assets; it does not add newly authored combo cuts.

Continue restarts an unfinished guardian encounter with both sides restored. A defeated guardian awaiting the ending decision is reconstructed without replaying victory rewards. Missing truth points back to Ione, and the Iris Message journal reflects the conversation the player actually saw. Version-1 saves remain compatible.

See [the improvement verification](IMPROVEMENT_VERIFICATION.md) for exact checks, directional animation changes and rendering limits.

---

# Saltbound 1.2 — animation and action continuity

Repeated attacks now restart visibly, including fast double-clicks. One follow-up is buffered through the current swing. A layered AnimationTree blends walk/jog/sprint cycles, keeps the feet moving during attacks and blends interruptions from the pose already on screen. Skeleton animation runs at render rate; gameplay remains fixed-step physics.

Hit reactions cancel pending sword damage and interrupted roll travel. Powers and ambrosia cannot spend resources while their animation is blocked. Menus and focus loss cancel animation and gameplay together. Characters no longer blink out when hurt. Enemy windups progress into visible contact, follow-through and eased recoil.

See [the animation review](ANIMATION_REVIEW.md) for root causes, action rules, test coverage and remaining limits. The original licensed character clips, save format, camera controls, narrative and graphics remain compatible.

---

# Saltbound 1.1 — the third-person revision

The player now explores from a close shoulder camera with free mouse/right-stick orbit, camera-relative movement, wall avoidance, camera-distance adjustment, sensitivity and inverted-look settings. Camera orientation remains stable through combat shake and dialogue. Menus release the mouse and reject stale combat inputs.

## Characters and action

The assembled prototype hero and Ione are replaced by authored Quaternius skinned characters: two body shapes, four hairstyles and independent skin, hair and clothing colors. Both use a 65-bone skeleton and eleven authored clips. Locomotion blends without restarting each footfall. Attacks, impact timing and rolls match their animation; dodge recovery is vulnerable. The creator and unarmed NPC use a relaxed idle. Existing identities and version-1 saves remain compatible.

## Landscape and rendering

Native macOS now uses Forward+ with Metal, ACES, soft cascaded shadows, restrained SSAO/SSIL, haze and glow. Terrain, limestone and bark use nine verified 2K Poly Haven PBR maps. Curved trunks, individual foliage, wind, 19,000 grass tufts and low ground cover replace the sparse primitive scenery. Spatial batches and distance fading control vegetation cost. A lighter vegetation setting is available. Buildings have curved roof tiles, recessed windows, shutters, door hardware and warm thresholds. The web fallback has its own lighting tuning.

## Story and usability

Opening the journal during a conversation returns to that exact conversation. Accepting Ione's keepsake does not imply friendship or romance. The final choice explains its consequences and Ione prepares evacuation. Optional oil preparation has clearer objectives; gifts and terminology share one source. Malformed saves are rejected before changing the adventure. Settings panels scroll at smaller sizes while their return controls remain visible.

## Verification

293 assertions pass:118 integration checks,55 controller/physics checks and40 checks for each divine-gift route. Final integration and route consoles are clean. Both authored bodies and old-save migration are covered. Route tests use real movement/combat inputs on normal difficulty; they are automated policies, not a human assessment of difficulty.

Graphical review in the official Godot4.7.2 Web Editor covered character customization, authored models, the third-person harbor view, textured scenery and menus. It caught and resolved washed-out dyes, dark paving and a material-lifetime error. The visual gallery uses controlled fixtures and is separate from route evidence.

Native desktop Metal appearance/performance, physical controller hardware, Intel execution and subjective audio remain unverified here. The Mac archive is checked through native headless launch and strict ad-hoc signature verification after extraction; it is not Developer ID notarized. No account or network connection is required to play.
