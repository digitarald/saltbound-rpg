extends SceneTree
## Renderer-independent regressions for behavior that previously relied on desktop APIs.
const Main = preload("res://scripts/main.gd")
const Defaults = preload("res://content/defaults.gd")
const Island = preload("res://content/island.gd")
const Visual = preload("res://scripts/character_visual.gd")
const FX = preload("res://scripts/fx.gd")
var checks: Array = []

func _initialize() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	checks.append({"passed":ok,"label":label})
	print("PASS " if ok else "FAIL ",label)
	if not ok: push_error(label)

func run() -> void:
	var folder := ProjectSettings.globalize_path("res://.build/test-results/web")
	DirAccess.make_dir_recursive_absolute(folder)
	var game := Main.new()
	game.save_path = folder.path_join("web-save.json")
	game.settings_path = folder.path_join("web-settings.json")
	root.add_child(game)
	await process_frame
	# Keep the title silent during WebGL compilation, then restore the mixer.
	for child in game.get_children():
		if child is Main.Warmup:
			check(not game.sound.is_processing(), "the loader holds the mix while compiling shaders")
			await child.tree_exited
	check(game.sound.is_processing(), "the title mix is active after loading")
	check(ProjectSettings.get_setting("rendering/renderer/rendering_method")=="gl_compatibility","editor uses the shipped browser renderer")
	check(ProjectSettings.get_setting("audio/general/default_playback_type")==0 and ProjectSettings.get_setting("audio/general/default_playback_type.web")==0,"generated audio and effects use Stream playback")
	check(game._default_profile()==Defaults.PROFILE and game.ui.current_profile==Defaults.PROFILE,"creator and adventure share one default profile")
	game.ui.settings.large_text=true
	check(not game.settings.large_text and not Defaults.SETTINGS.large_text,"UI preferences cannot mutate shared defaults or director state")
	game.ui.settings.large_text=false
	var ids: Array = []
	for encounter: Dictionary in Island.ENCOUNTERS: ids.append(encounter.id)
	check(ids==["wraith_0","wraith_1","wraith_2","wraith_3","echo_4","echo_5"],"encounter IDs preserve existing save keys")
	game.flags.wraith_1=true
	game._spawn_wraiths()
	# Counted from the data: every encounter but the defeated one, companions included.
	var expected := 0
	for encounter: Dictionary in Island.ENCOUNTERS:
		if encounter.id != "wraith_1": expected += 1 + encounter.get("with",[]).size()
	check(game.enemies.size()==expected and not game.enemies.any(func(e: Node) -> bool: return e.get_meta("quest_id")=="wraith_1"),"data-driven encounters respect a saved defeat")
	var correct := true
	for enemy in game.enemies:
		var found := false
		for encounter: Dictionary in Island.ENCOUNTERS:
			if enemy.get_meta("quest_id")==encounter.id:
				var places: Array = [encounter.position]
				for friend: Array in encounter.get("with",[]): places.append(encounter.position+friend[1])
				found = places.any(func(at: Vector3) -> bool: return Vector2(enemy.position.x-at.x,enemy.position.z-at.z).length()<.02)
		correct = correct and found
	check(correct,"encounter IDs and positions come from the content table")
	var peer := Visual.new()
	game.add_child(peer)
	peer.configure(Defaults.PROFILE)
	game.hero.visual.set_camera_visibility(0.25)
	var faded := true
	var isolated := true
	for record in game.hero.visual._materials:
		faded = faded and is_equal_approx(float(record.material.get_shader_parameter("camera_visibility")),0.25)
	for record in peer._materials:
		isolated = isolated and is_equal_approx(float(record.material.get_shader_parameter("camera_visibility")),1.0)
	check(faded,"camera fade reaches every character material without GeometryInstance transparency")
	check(isolated,"fading the hero does not fade another instance of the same asset")
	var blade_material: ShaderMaterial = game.hero.visual.sword.get_active_material(0)
	check(not game.hero.visual._materials.any(func(record: Dictionary) -> bool: return record.material==blade_material),"weapon stays outside the clothing dye set")
	check(is_equal_approx(float(blade_material.get_shader_parameter("camera_visibility")),0.25),"camera fade reaches the forged weapon")
	game.hero.visual.set_camera_visibility(1.0)
	check(is_equal_approx(float(game.hero.visual.sword.get_active_material(0).get_shader_parameter("camera_visibility")),1.0),"weapon opacity restores on camera release")
	var material := FX._material(Color(1,1,1,0.8))
	var effect_root := Node3D.new()
	game.add_child(effect_root)
	var fading := FX._mesh(effect_root,SphereMesh.new(),material)
	var still := FX._mesh(effect_root,SphereMesh.new(),material)
	FX._fade(fading,0.3)
	await create_timer(0.15).timeout
	check(fading.material_override.albedo_color.a<0.7 and fading.material_override.albedo_color.a>0.05,"effect alpha fades between frames on a web-supported material")
	check(is_equal_approx(still.material_override.albedo_color.a,0.8),"independent effect fades do not alter a shared source material")
	await create_timer(0.2).timeout
	check(is_zero_approx(fading.material_override.albedo_color.a),"effect fade reaches complete transparency")
	var failed := 0
	for item in checks:
		if not item.passed: failed+=1
	var report := {"passed":checks.size()-failed,"failed":failed,"checks":checks}
	var file := FileAccess.open(folder.path_join("report.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"  "))
	file.close()
	game.sound.shutdown()
	# This suite uses fixed simulation steps, but Vorbis releases on the
	# mixer thread. Allow the device to drain in wall time.
	var drained := Time.get_ticks_msec() + 250
	while Time.get_ticks_msec() < drained: await process_frame
	game.queue_free()
	await process_frame
	await process_frame
	print("SALTBOUND_WEB_CONTRACT ",JSON.stringify({"passed":checks.size()-failed,"failed":failed}))
	quit(0 if failed==0 else 1)
