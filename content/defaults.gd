extends RefCounted
## One set of defaults for the game, creator, and editor preview.
## Keep profile IDs stable: version-1 saves store the numeric choices.
const PROFILE := {
	"name":"Rowan", "pronouns":"they/them", "affinity":0,
	"skin":2, "hair":0, "cloak":0, "style":0, "body":0
}
const SETTINGS := {
	"story_mode":false, "muted":false, "voice_enabled":true, "voice_volume":0.85,
	"music_volume":0.8, "ambience_volume":0.8, "effects_volume":0.8,
	"subtitles":true, "reduced_motion":false, "large_text":false, "showcase_environment":true,
	"vibration":true,
	"look_sensitivity":1.0, "invert_y":false
}
