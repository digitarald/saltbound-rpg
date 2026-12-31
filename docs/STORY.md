# Saltbound — narrative and sound notes

Saltbound is an unofficial fan adventure set in the Percy Jackson universe. Its playable hero, Nacre, Ione, Thessa, Mara, local mystery, dialogue, prophecy, and ending events are original to this game. Camp Half-Blood, Chiron, the Mist, celestial bronze, Iris Messages, and other setting references connect the adventure to Rick Riordan's world. No prose or prophecy is copied from the novels. The playable hero and all named relationship characters are adults.

## Dramatic spine

The player is an adult Camp Half-Blood alumnus returning to quest work by choice. Chiron's letter and an original Oracle prophecy lead them to Nacre, a Greek sanctuary hidden from most mortal eyes by the Mist. Ione asks them to investigate a supposedly monstrous guardian who has been saving people.

Three physical clues separate two promises. Thessa, a daughter of Poseidon, offered nine safe tides and fulfilled her promise. Nacre's elders swore on the Styx to release her, then broke that oath. They separately forged a magical bronze binding to keep exploiting her. The final fight breaks the guardian's shell and weakens that binding. The player is never said to overpower the Styx or cancel its consequences.

Learning Thessa's name and the truth from Ione enables release from the local binding. Freeing her allows the tide to flood the lower harbor; Ione evacuates the residents, but rebuilding remains their responsibility. Ending her life releases her stored strength as a sheltering reef. In either ending, the elders still answer for their broken oath. The branching decision concerns Thessa's life and the village's future, not divine absolution.

## The three nights

Each trace can be lived through as well as read. Take hold of the net, the bell or the memorial and the island becomes the night it remembers. The words are in `content/nights.gd`.

| Night | What the player does | What it gives back |
| --- | --- | --- |
| **I lose an argument with a net** | Stands in Ione's boots. Sends three neighbors uphill through the surges, cuts a child out of a net and runs, while a stranger holds up the sea | The sea catches the hero once in the final fight |
| **Everybody swears at the meeting** | Rings the bell to call the village, talks with the guest of honor, witnesses the Styx oath, and sees the bell lose its clapper | Her name can be called once in the final fight, and she stops to listen |
| **The worst going-away party ever** | Follows the elders to the court and tries to hold four chains that cannot be held | Ripostes cut deeper against her |

In the first two nights the hero stands where Ione stood. In the third nobody stood there, which is the point. Thessa stays unnamed until the memorial has been found. The nights are optional: skipping them costs their favors, never an ending. What the hero tells her at the bell comes back on the last morning if she lives.

Evening turns to night as the traces add up, one step for each.

## The harbor floor

`content/low_road.gd` and `scripts/nights/low_road.gd`. Thessa joked that the thunder was her receipt. There was a real one, and the elders sank it. Psamathe, a Nereid who keeps the records, talks from inside the standing sea. The Stygian receipt reads PAID IN FULL over the elders' names, so "we did it for Nacre" is no longer an answer.

## Answering for it

`content/council.gd` holds the elders, the six neighbors and the epilogue. Three rules: evidence is offered only if the hero gathered it, no wrong answer is final, and none of it decides the last choice. `elders_confess`, `elders_help` and `elders_exile` exclude each other. The recorded endings are untouched; consequences appear on their own page and in what people say the next morning.

## Tone

The hero narrates in the first person and undercuts the grand moments; the grand moments then land anyway. Jokes belong to the hero, the neighbors, Thessa and the drowned. Nobody jokes about what was done to her, except her. `content/wit.gd` holds chapter titles, banter and death screens. All of it is original: nothing is quoted or adapted from the novels.

## Belonging and identity

The three gifts have explicit divine parentage: Poseidon/Tide, Apollo/Ember, and Hecate/Veil. Their particular combat manifestations are this game's interpretations, not a claim that every child of those gods has identical powers.

A parent's identity does not restrict the hero's name, pronouns, appearance, or relationships. Ione's friendship and optional romance are equally available to every profile. Camp beads, Chiron's letter, and a familiar voice reached through an Iris Message make the hero's belonging tangible: help can be freely given without becoming the price of being welcome.

Ione is an adult, clear-sighted lighthouse keeper who recognizes the world beyond the Mist. Mara is an adult former camper helping at the camp infirmary. Their voices are original; neither is a replacement for a canonical character.

## Optional discoveries

Three optional interactions deepen the story without gating combat or crafting:

| Interaction ID | Story purpose | Journal flag |
| --- | --- | --- |
| camp_letter | Chiron treats the hero as a person who can choose, not as a weapon assigned to a divine parent. | camp_letter or lore_camp_letter |
| iris_message | A drachma and rainbow reconnect the hero with camp; after the truth, the message emphasizes evacuation and the distinction between chains and oath. | iris_message or lore_iris_message |
| prophecy | The Oracle's original four lines frame responsibility and cost without commanding a sacrifice. | prophecy or lore_prophecy |

Each discovery adds an 80–140 word journal entry. Initial Ione dialogue, the truth revelation, optional interactions, and road observations vary with divine parentage. A Poseidon hero explicitly recognizes Thessa as a half-sister. North-gate banter also reflects friendship or romance.

## API and routing

All existing dialogue IDs, choices, quest flags, and static function signatures remain intact.

- lore(id, profile, flags) returns the usual speaker/body/choices dictionary. Optional interactions use only the existing leave choice.
- road_banter(stage, profile, flags) returns a short string for first_combat, third_clue, northgate, or north_gate.
- PROPHECY stores four original lines.
- LORE_ENTRIES stores the three extended journal entries.
- AFFINITIES retains Tide/Ember/Veil names and adds parentage fields.

Required quest routing:

- arrival / leave → exploration; ask_keeper → the director's keeper conversation.
- keeper / accept_contract → contract and investigation encounters.
- all three clues → clues_complete; prepare → journal.
- keeper_truth / keeper_truth → truth flag, then companion.
- keeper_truth / take_charm → truth flag, then companion.
- companion / vow_friendship → friendship; vow_flirt → friendship and romance; take_charm → keepsake without romance.
- altar / begin_hunt → guardian introduction, then battle.
- guardian_choice / spare → available only with truth; sever → alternate ending.
- guardian_choice / leave → return for missing evidence while the defeated guardian waits.

The director owns all state changes and persistence. Custom pronouns are never parsed into grammatical guesses.

## Sound

The lighthouse flashes three times to a phrase from *Beacon*. The bell with the missing clapper only rings in the echo of the investigation. When the binding breaks, the score gives way to open water so the player hears what Thessa hears. The final choice brings back either the three notes or the sound of chains. See [sound direction](SOUND.md) and [voice performances](VOICE_ACTING.md).

See LORE.md for research references and the boundary between established setting elements and this game's inventions.
