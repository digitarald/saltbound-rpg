extends Node3D
## Deterministic visual inspection fixture, separate from playable combat tests.
const Visual=preload("res://scripts/character_visual.gd")
var actors: Array[Node3D]=[]
var time: float=0.0
var cycle: int=-1
var event_index: int=0
var slow: bool=false
var paused: bool=false
var direction_mode: int=-1
var direction_clock: float=0.0
var direction_attack_clock: float=0.0
var caption: Label
var detail: Label
var events: Array=[
	[7.0,"attack",0],[7.58,"attack",1],[8.16,"attack",2],
	[8.88,"attack",0],[9.46,"attack",1],[10.04,"attack",2],
	[12.0,"attack",0],[12.58,"attack",1],[13.16,"attack",2],
	[15.0,"attack",0],[15.12,"hurt",0],[15.33,"dodge",0],
	[16.3,"power",0],[17.1,"heal",0],[18.2,"death",0],[20.4,"revive",0]
]
func _ready() -> void:
	var environment:=WorldEnvironment.new()
	var sky:=Environment.new()
	sky.background_mode=Environment.BG_COLOR
	sky.background_color=Color("#15242b")
	sky.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color=Color("#bfd9e7")
	sky.ambient_light_energy=0.75
	sky.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	environment.environment=sky
	add_child(environment)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-45,-35,0)
	sun.light_energy=1.8
	sun.shadow_enabled=true
	add_child(sun)
	var fill:=DirectionalLight3D.new()
	fill.rotation_degrees=Vector3(-30,145,0)
	fill.light_color=Color("#7ab6c7")
	fill.light_energy=0.6
	add_child(fill)
	var floor_mesh:=MeshInstance3D.new()
	var plane:=PlaneMesh.new()
	plane.size=Vector2(30,30)
	floor_mesh.mesh=plane
	var material:=StandardMaterial3D.new()
	material.albedo_color=Color("#637478")
	material.roughness=0.92
	floor_mesh.material_override=material
	add_child(floor_mesh)
	for i in range(-10,11):
		for side in range(2):
			var line:=MeshInstance3D.new()
			var box:=BoxMesh.new()
			box.size=Vector3(0.012,0.006,20) if side==0 else Vector3(20,0.006,0.012)
			line.mesh=box
			line.position=Vector3(i,0.004,0) if side==0 else Vector3(0,0.004,i)
			var mat:=StandardMaterial3D.new()
			mat.albedo_color=Color("#819292")
			line.material_override=mat
			add_child(line)
	for body in range(2):
		var actor=Visual.new()
		add_child(actor)
		actor.configure({"body":body,"skin":1,"hair":0,"style":body,"cloak":body*2})
		actor.position=Vector3(-1.4 if body==0 else 1.4,0,0)
		actor.rotation.y=0.25
		actors.append(actor)
	var camera:=Camera3D.new()
	camera.position=Vector3(4.5,2.8,-6.8)
	add_child(camera)
	camera.look_at(Vector3(0,1.05,0))
	camera.fov=38.0
	var layer:=CanvasLayer.new()
	add_child(layer)
	caption=Label.new()
	caption.position=Vector2(40,28)
	caption.add_theme_font_size_override("font_size",28)
	layer.add_child(caption)
	detail=Label.new()
	detail.position=Vector2(40,72)
	detail.add_theme_font_size_override("font_size",18)
	layer.add_child(detail)
	var help:=Label.new()
	help.position=Vector2(40,830)
	help.text="SPACE pause · N frame · L slow · 1–5 actions · 6 forward · 7 retreat · 8 left · 9 right · P capture"
	layer.add_child(help)
func _process(delta: float) -> void:
	if not paused: advance(delta*(0.25 if slow else 1.0))
func advance(delta: float) -> void:
	if direction_mode>=0:
		advance_direction(delta)
		return
	time+=delta
	var index:=int(time/24.0)
	var t:=fposmod(time,24.0)
	if index!=cycle:
		cycle=index
		event_index=0
		for actor in actors: actor.play_action("revive")
	while event_index<events.size() and t>=float(events[event_index][0]):
		for actor in actors: actor.play_action(events[event_index][1],events[event_index][2])
		event_index+=1
	var speed:=0.0
	var title:="Idle  /  walk  /  jog  /  sprint  /  stop"
	if t<2.0: speed=t*1.1
	elif t<4.5: speed=2.2+(t-2.0)*2.16
	elif t<6.0: speed=maxf(0.0,7.6-(t-4.5)*5.07)
	elif t<11.5: title="Six repeated strikes · each restarts and blends from the displayed pose"
	elif t<14.5:
		title="Moving attacks · continuous lower-body gait"
		speed=2.34
	elif t<16.0: title="Attack  /  hit reaction  /  dodge · interruption continuity"
	elif t<18.0: title="Divine gift  /  ambrosia  /  idle"
	elif t<21.0: title="Death holds · revive returns to idle"
	else: speed=minf((t-21.0)*1.8,5.2)
	for actor in actors:
		actor.set_movement(Vector3.FORWARD*speed)
		actor.animate(delta,speed)
	caption.text=title
	detail.text="ANIMATION REVIEW · %05.2fs · %.2f m/s · %s · %s · two authored rigs"%[t,speed,"¼ speed" if slow else "normal speed","paused" if paused else "playing"]

func advance_direction(delta: float) -> void:
	direction_clock+=delta
	direction_attack_clock-=delta
	var direction: Vector3=[Vector3.FORWARD,Vector3.BACK,Vector3.LEFT,Vector3.RIGHT][direction_mode]
	var labels: Array[String]=["Advance","Retreat","Left side-step","Right side-step"]
	var speed: float=2.34
	for index in range(actors.size()):
		var actor:=actors[index]
		actor.rotation.y=0.25
		actor.set_movement(direction*speed)
		# A short world-space travel loop exposes sliding against the floor grid.
		# Reset only the displayed lane position, never the animation phase.
		var lane: float=fposmod(direction_clock,1.4)-0.7
		actor.position=Vector3(-1.4 if index==0 else 1.4,0,0)+actor.basis*direction*lane*speed
		if direction_attack_clock<=0.0: actor.play_action("attack",int(direction_clock/0.68)%3)
		actor.animate(delta,speed)
	if direction_attack_clock<=0.0: direction_attack_clock=0.68
	caption.text=labels[direction_mode]+" during attacks · bounded directional foot-path adaptation"
	detail.text="Both rigs · 2.34 m/s · authored vertical lift, redirected lower-leg step · %s"%["paused" if paused else "playing"]
func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo(): return
	match event.keycode:
		KEY_SPACE: paused=not paused
		KEY_L: slow=not slow
		KEY_N: paused=true; advance(1.0/60.0)
		KEY_1,KEY_2,KEY_3,KEY_4,KEY_5:
			direction_mode=-1
			time=[0.0,6.9,11.9,14.9,18.1][event.keycode-KEY_1]
			cycle=-1
			for actor in actors: actor.play_action("revive")
			advance(0.001)
		KEY_6,KEY_7,KEY_8,KEY_9:
			direction_mode=event.keycode-KEY_6
			direction_clock=0.0
			direction_attack_clock=0.0
			for actor in actors: actor.play_action("revive")
			advance(0.001)
		KEY_P:
			if OS.has_feature("web"):
				JavaScriptBridge.download_buffer(get_viewport().get_texture().get_image().save_png_to_buffer(),"saltbound-motion-review.png","image/png")
