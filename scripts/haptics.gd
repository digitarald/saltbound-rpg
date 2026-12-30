extends RefCounted
## Controller vibration for both builds. Browsers do not route Godot's own call,
## so the web export speaks to the Gamepad API directly.
const FEEL := {
	# kind: [weak motor, strong motor, seconds]
	"hit":[.35,.10,.07], "finisher":[.55,.55,.13], "hurt":[.45,.85,.22], "parry":[.95,.35,.12],
	"perfect":[.55,.0,.10], "power":[.40,.75,.28], "slam":[.25,.90,.34], "awaken":[.30,.80,.70]
}
static var enabled := true
static var active := false
static var _script_ready := false

static func play(kind: String, strength := 1.0) -> void:
	if not enabled or not active or not FEEL.has(kind): return
	var f: Array = FEEL[kind]
	var weak := clampf(f[0] * strength, 0.0, 1.0)
	var strong := clampf(f[1] * strength, 0.0, 1.0)
	if OS.has_feature("web"):
		if not _script_ready:
			_script_ready = true
			JavaScriptBridge.eval("window.saltboundRumble=function(w,s,ms){for(const p of navigator.getGamepads?navigator.getGamepads():[]){const v=p&&p.vibrationActuator;if(v&&v.playEffect)v.playEffect('dual-rumble',{duration:ms,weakMagnitude:w,strongMagnitude:s}).catch(()=>{})}}", true)
		JavaScriptBridge.eval("window.saltboundRumble(%.2f,%.2f,%d)" % [weak, strong, int(float(f[2]) * 1000.0)], true)
	else:
		for pad in Input.get_connected_joypads(): Input.start_joy_vibration(pad, weak, strong, f[2])

static func stop() -> void:
	if OS.has_feature("web"): return
	for pad in Input.get_connected_joypads(): Input.stop_joy_vibration(pad)
