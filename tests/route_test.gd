extends Node
## Traverses the shipped world with actual movement/combat inputs.
## No position, health, stamina, focus, damage, or invulnerability overrides.
## Main must select workspace fixture save paths for --routetest.

var game
var started_ms: int
var checks: Array[Dictionary] = []
var telemetry: Dictionary = {
	"physics_frames":0,"distance_walked":0.0,"attack_inputs":0,
	"dodge_inputs":0,"gift_inputs":0,"heal_inputs":0,
	"damage_received":0.0,"death":false,"enemies_defeated":0
}
var output_dir: String
var finished: bool = false
var recovering_stamina: bool = false
var route_affinity: int = 0
var _backups: Dictionary = {}
var _previous_health: float = 100.0
var _last_position: Vector3
var _restore_needed: bool = false

var _stalled := 0
var _detour := 0
var _detour_side := 1.0

func run(adventure: Node) -> void:
	game = adventure
	started_ms = Time.get_ticks_msec()
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--route-affinity="):
			route_affinity=clampi(int(arg.substr(17)),0,2)
	output_dir = ProjectSettings.globalize_path("res://.build/test-results")
	DirAccess.make_dir_recursive_absolute(output_dir)
	if str(game.save_path).begins_with("user://") or str(game.save_path).find("route-test") == -1:
		_record("route test save isolation",false,str(game.save_path))
		_finish()
		return
	_backup(str(game.save_path))
	_backup(str(game.settings_path))
	_restore_needed = true
	game._on_settings({"story_mode":false,"muted":true,"reduced_motion":true})
	game.start_new({"name":"Route walker","pronouns":"they/them","affinity":route_affinity,"skin":2,"hair":0,"cloak":0,"style":0,"body":route_affinity%2})
	game.skip_scene()
	game.ui.choice_selected.emit("leave")
	await get_tree().physics_frame
	_last_position = game.hero.position
	_previous_health = game.hero.health
	_record("normal difficulty / no invulnerability",not game.settings.story_mode and not game.hero.invulnerable,"")

	if not await _travel("walk from ferry to Ione",Vector3(-5,0,10)): return
	if not _interact("keeper"): return
	game.ui.choice_selected.emit("accept_contract")
	_record("contract accepted",game.flags.get("contract",false),"")
	_connect_enemies()

	for point: Vector3 in [Vector3(-6,0,5),Vector3(-11,0,2),Vector3(-15,0,1)]:
		if not await _travel("western fishing path",point): return
	if not _interact("clue_net"): return
	_record("net clue via walked route",game.flags.get("clue_net",false),"")
	game.ui.choice_selected.emit("leave")

	# The inhabited village has a solid gateway at z=4. Cross through the
	# harbor plaza south of its piers instead of cutting diagonally through one.
	for point: Vector3 in [Vector3(0,0,8),Vector3(7,0,5)]:
		if not await _travel("cross harbor to moonwort",point): return
	if not _interact("herb_a"): return
	_record("harbor moonwort collected",game.flags.get("herb_a",false),"")
	for point: Vector3 in [Vector3(7,0,-5),Vector3(14,0,-7)]:
		if not await _travel("eastern bell path",point): return
	if not _interact("clue_bell"): return
	_record("bell clue via walked route",game.flags.get("clue_bell",false),"")
	game.ui.choice_selected.emit("leave")

	for point: Vector3 in [Vector3(17,0,-15),Vector3(17,0,-20)]:
		if not await _travel("eastern grove path",point): return
	if not _interact("herb_c"): return
	_record("grove moonwort collected",game.flags.get("herb_c",false),"")
	for point: Vector3 in [Vector3(5,0,-18),Vector3(-4,0,-19),Vector3(-9,0,-20.8)]:
		if not await _travel("memorial approach",point): return
	if not _interact("clue_memorial"): return
	_record("memorial clue via walked route",game.flags.get("clue_memorial",false),"")
	game.ui.choice_selected.emit("clues_reveal")
	game.ui.choice_selected.emit("leave")

	if not await _travel("western grove moonwort",Vector3(-18,0,-12)): return
	if not _interact("herb_b"): return
	_record("all three herbs collected",game.herbs==3,"count="+str(game.herbs))
	for point: Vector3 in [Vector3(-12,0,0),Vector3(-5,0,10)]:
		if not await _travel("return to lighthouse keeper",point): return
	if not _interact("keeper"): return
	_record("truth unlocked by evidence",game.current_dialogue=="keeper_truth",str(game.current_dialogue))
	game.ui.choice_selected.emit("keeper_truth")
	game.ui.choice_selected.emit("vow_friendship")
	game.open_journal()
	game.ui.craft_requested.emit()
	_record("oil crafted from gathered herbs",game.hero.oil_active and game.herbs==1,"remaining="+str(game.herbs))
	game.resume_game()
	# Approach the gate opening from the plaza, then follow the uphill road.
	for point: Vector3 in [Vector3(0,0,8),Vector3(-2,0,-13),Vector3(-2,0,-23),Vector3(2,0,-27.5)]:
		if not await _travel("walk to the Moonwell",point): return
	if not _interact("altar"): return
	_record("legitimate Moonwell recovery",game.hero.health==100 and game.hero.potions==3,"")
	game.ui.choice_selected.emit("begin_hunt")
	game.ui.choice_selected.emit("begin_hunt")
	game.skip_scene()
	_connect_enemies()
	_last_position=game.hero.position
	_previous_health=game.hero.health
	while not game.flags.get("boss_defeated",false):
		if not await _tick(Vector3(0,0,-44)): return
	_record("guardian defeated with real combat inputs",game.boss.dead and game.hero.health>0,"health=%.1f ambrosia=%d" % [float(game.hero.health),int(game.hero.potions)])
	for i: int in range(125):
		await get_tree().physics_frame
	game.ui.choice_selected.emit("spare")
	game.skip_scene()
	_record("walked adventure reaches release ending",game.mode=="ending" and game.flags.get("spared",false),"")
	_finish()

func _connect_enemies() -> void:
	for enemy in game.enemies:
		if is_instance_valid(enemy) and not enemy.defeated.is_connected(_enemy_defeated):
			enemy.defeated.connect(_enemy_defeated)

func _enemy_defeated(_enemy: Node) -> void:
	telemetry.enemies_defeated=int(telemetry.enemies_defeated)+1

func _travel(label: String, goal: Vector3) -> bool:
	var initial: float = _horizontal_distance(game.hero.position,goal)
	while _horizontal_distance(game.hero.position,goal)>1.45 or _nearest_enemy(7.0)!=null:
		if not await _tick(goal): return false
	_stop_moving()
	_record(label,true,"%.1f m route displacement; arrived %.2f m from destination" % [initial,_horizontal_distance(game.hero.position,goal)])
	return true

func _interact(expected: String) -> bool:
	_release_combat()
	_stop_moving()
	game._update_interactions()
	var valid: bool = game.nearest_id==expected and game.nearest_distance<3.2
	_record("reachable interaction "+expected,valid,"nearest=%s distance=%.2f" % [str(game.nearest_id),float(game.nearest_distance)])
	if not valid:
		_finish()
		return false
	game.interact()
	return true

func _tick(goal: Vector3) -> bool:
	if finished: return false
	if Time.get_ticks_msec()-started_ms>(20000 if OS.has_environment("ROUTE_DEBUG") else 70000):
		_record("70-second real-time route budget",false,"Timed out at %s; nearest %s" % [game.hero.position,_describe(_nearest_enemy(11.5))])
		_finish()
		return false
	if game.hero.health<=0 or game.mode=="dead":
		telemetry.death=true
		_record("combat survival",false,"Player defeated at "+str(game.hero.position))
		_finish()
		return false
	if game.mode=="scene": game.skip_scene()
	if game.mode!="play":
		_record("route remained in gameplay",false,"Unexpected mode "+str(game.mode))
		_finish()
		return false
	_release_combat()
	var destination: Vector3=goal
	var enemy=_nearest_enemy(11.5)
	var threat=_imminent_threat()
	if game.hero.health<52.0 and game.hero.potions>0:
		Input.action_press("heal")
		telemetry.heal_inputs=int(telemetry.heal_inputs)+1
	if enemy!=null:
		var to_enemy: Vector3=enemy.global_position-game.hero.global_position
		to_enemy.y=0
		var distance: float=to_enemy.length()
		if game.hero.stamina<24: recovering_stamina=true
		if game.hero.stamina>65: recovering_stamina=false
		if recovering_stamina:
			destination=game.hero.position-to_enemy.normalized()*7.0
		elif distance>2.35:
			destination=enemy.position
		else:
			destination=game.hero.position
		# A lit warning ring is the policy's cue to evade; no damage bypass.
		if threat!=null:
			var away: Vector3=game.hero.position-threat.position
			away.y=0
			if away.length()<0.1: away=Vector3.BACK
			destination=game.hero.position+away.normalized()*7.0
			if game.hero.stamina>=24 and game.hero.dodge_timer<=0:
				Input.action_press("dodge")
				telemetry.dodge_inputs=int(telemetry.dodge_inputs)+1
		elif not recovering_stamina and distance<3.05 and game.hero.attack_timer<=0.08 and game.hero.dodge_timer<=0:
			Input.action_press("attack")
			telemetry.attack_inputs=int(telemetry.attack_inputs)+1
		# Divine tide interrupts a visible windup or releases clustered enemies.
		if distance<5.7 and game.hero.focus>=35 and game.hero.power_timer<=0 and (enemy.state=="windup" or distance<3.3):
			Input.action_press("power")
			telemetry.gift_inputs=int(telemetry.gift_inputs)+1
	else:
		recovering_stamina=false
		if game.hero.stamina>62:
			Input.action_press("sprint")
		else:
			Input.action_release("sprint")
	if enemy!=null: Input.action_release("sprint")
	# A wall between two fighters stops both; people walk round it.
	if _stalled>45:
		_stalled=0
		_detour=80
		_detour_side=-_detour_side
	if _detour>0:
		_detour-=1
		destination=game.hero.position+((goal-game.hero.position)*Vector3(1,0,1)).normalized().cross(Vector3.UP)*_detour_side*4.0
	_move_toward(destination)
	# physics_frame is emitted BEFORE actor processing; wait through the idle
	# boundary so the player has consumed each injected edge before release.
	await get_tree().physics_frame
	await get_tree().process_frame
	telemetry.physics_frames=int(telemetry.physics_frames)+1
	var displacement: float=_horizontal_distance(_last_position,game.hero.position)
	telemetry.distance_walked=float(telemetry.distance_walked)+displacement
	var pushing: bool=destination.distance_to(game.hero.position)>.2
	_stalled=_stalled+1 if pushing and displacement<.008 else 0
	_last_position=game.hero.position
	if game.hero.health<_previous_health:
		telemetry.damage_received=float(telemetry.damage_received)+(_previous_health-game.hero.health)
	_previous_health=game.hero.health
	return true

func _describe(enemy: Variant) -> String:
	if enemy==null: return "nobody"
	return "%s %s at %s, %s for %.1f s, stamina %.0f, stalled %d, detour %d" % [enemy.kind,enemy.name,enemy.position,enemy.state,enemy._state_time,game.hero.stamina,_stalled,_detour]

func _nearest_enemy(radius: float):
	var nearest=null
	var shortest: float=radius
	for enemy in game.enemies:
		if not is_instance_valid(enemy) or enemy.dead: continue
		var distance: float=_horizontal_distance(game.hero.position,enemy.position)
		if distance<shortest:
			shortest=distance
			nearest=enemy
	return nearest

func _imminent_threat():
	var imminent=null
	var soonest: float=0.25
	for enemy in game.enemies:
		if not is_instance_valid(enemy) or enemy.dead or enemy.state!="windup": continue
		if enemy._state_time<soonest and not enemy.attack.get("bolt",false) and enemy.attack.shape!="wave" and _horizontal_distance(game.hero.position,enemy.position)<enemy._attack_radius+0.6:
			soonest=enemy._state_time
			imminent=enemy
	# Water and song are dodged when they arrive, not when they are sent.
	for wave: Node3D in get_tree().get_nodes_in_group("waves"):
		var eta: float=wave.arrives_in(game.hero.position)
		if eta>=0.0 and eta<minf(soonest,0.16):
			soonest=eta
			imminent=wave
	for bolt: Node3D in get_tree().get_nodes_in_group("bolts"):
		if not bolt.returned and _horizontal_distance(game.hero.position,bolt.position)<2.0:
			imminent=bolt
	return imminent

func _move_toward(destination: Vector3) -> void:
	var direction: Vector3=destination-game.hero.position
	direction.y=0
	if direction.length()<0.15:
		_stop_moving()
		return
	direction=direction.normalized()
	# Match the player's yaw-only reference, independent of camera pitch,
	# collision correction, dialogue framing, and presentation impulses.
	var movement_reference: Basis=game.camera_rig.movement_basis()
	var right: Vector3=movement_reference.x
	var back: Vector3=movement_reference.z
	right.y=0
	back.y=0
	var axis: Vector2=Vector2(direction.dot(right.normalized()),direction.dot(back.normalized()))
	_axis("move_left","move_right",axis.x)
	_axis("move_forward","move_back",axis.y)

func _axis(negative: String,positive: String,value: float) -> void:
	Input.action_release(negative)
	Input.action_release(positive)
	if value>0.01: Input.action_press(positive,value)
	elif value< -0.01: Input.action_press(negative,-value)

func _horizontal_distance(a: Vector3,b: Vector3) -> float:
	return Vector2(a.x-b.x,a.z-b.z).length()

func _stop_moving() -> void:
	for action: String in ["move_left","move_right","move_forward","move_back","sprint"]:
		Input.action_release(action)

func _release_combat() -> void:
	for action: String in ["attack","dodge","power","heal"]:
		Input.action_release(action)

func _record(label: String,passed: bool,detail: String) -> void:
	checks.append({"name":label,"passed":passed,"detail":detail})
	print(("PASS " if passed else "FAIL ")+label+(" — "+detail if not detail.is_empty() else ""))

func _backup(path: String) -> void:
	_backups[path]=FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else null

func _restore() -> void:
	if not _restore_needed: return
	_restore_needed=false
	if is_instance_valid(game): game._set_mode("title")
	for path: String in _backups:
		var bytes=_backups[path]
		if bytes==null:
			if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
		else:
			var file: FileAccess=FileAccess.open(path,FileAccess.WRITE)
			if file:
				file.store_buffer(bytes)
				file.close()
		if FileAccess.file_exists(path+".tmp"): DirAccess.remove_absolute(path+".tmp")

func _finish() -> void:
	if finished: return
	finished=true
	_release_combat()
	_stop_moving()
	var final_health: float=game.hero.health if is_instance_valid(game) else -1
	var remaining_potions: int=game.hero.potions if is_instance_valid(game) else -1
	var boss_health: float=game.boss.health if is_instance_valid(game) and is_instance_valid(game.boss) else -1
	_restore()
	var failed: int=0
	for check: Dictionary in checks:
		if not check.passed: failed+=1
	var report: Dictionary={
		"engine":Engine.get_version_info(),
		"affinity":["Tide","Ember","Veil"][route_affinity],
		"body":"Slender" if route_affinity%2==1 else "Broad",
		"passed":checks.size()-failed,"failed":failed,
		"elapsed_ms":Time.get_ticks_msec()-started_ms,
		"simulated_seconds":float(telemetry.physics_frames)/float(Engine.physics_ticks_per_second),
		"checks":checks,"telemetry":telemetry,
		"final_health":final_health,"remaining_ambrosia":remaining_potions,"guardian_health":boss_health,
		"scope":"Actual camera-relative movement and combat input policy on normal difficulty. No health/stamina/focus overrides, direct enemy damage, invulnerability or test teleports. The game's own encounter entrance and Moonwell recovery are allowed. Combat policy reads visible telegraph state/timing; this is an automated playthrough, not a human fun assessment."
	}
	var report_name: String = "route-test-report.json" if route_affinity==0 else "route-"+["tide","ember","veil"][route_affinity]+"-test-report.json"
	var file: FileAccess=FileAccess.open(output_dir.path_join(report_name),FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(report,"\t"))
		file.close()
	print("SALTBOUND_ROUTE_RESULT "+JSON.stringify({"passed":checks.size()-failed,"failed":failed,"health":final_health,"telemetry":telemetry}))
	if is_instance_valid(game) and is_instance_valid(game.sound):
		game.sound.shutdown()
	# Audio playback stops on the mixer thread. Uncapped/fixed-step runs can
	# drain two game frames before that thread observes the release.
	var audio_drain_until: int=Time.get_ticks_msec()+120
	while Time.get_ticks_msec()<audio_drain_until:
		await get_tree().process_frame
	get_tree().quit(0 if failed==0 else 1)

func _exit_tree() -> void:
	_restore()
