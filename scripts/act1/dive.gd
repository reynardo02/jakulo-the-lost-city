extends "res://scripts/act1/landscape.gd"
## Freiwilliger Tauchgang aus der Ich-Perspektive. Das Dorf bleibt im Baum,
## sodass Dialoge, gekaufte Gegenstände und der Checkpoint erhalten bleiben.
const GOLD := "village_dive_gold"
const LOOT := Vector3(0,1.3,-48)
const AIR := 10.0
const BUBBLES := [Vector3(-1.7,2,-10),Vector3(1.7,4.0,-23),Vector3(-1.3,1.6,-36)]
const POOL_GOLD := "gp_pool_gold"
var short_course := false
var target := LOOT
var breath := AIR
var time := 0.0
var tutorial := false
var immunity := 0.0
var camera := Camera3D.new()
var original: Camera3D
var meter := Label.new()
var pearls: Array[Node3D] = []
var eels: Array[Node3D] = []
var previous_mode: ProcessMode
@onready var player: CharacterBody3D = $"../../Player"

func _ready() -> void:
	tutorial = GameState.first_hint("dive_controls")
	rng.seed = 882
	if short_course:
		target = Vector3(0,1.3,-25)
	original = get_viewport().get_camera_3d()
	previous_mode = player.process_mode
	player.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(camera)
	camera.position = Vector3(0,2.4,0)
	camera.near = 0.08
	camera.far = 36
	var water := Environment.new()
	water.background_mode = Environment.BG_COLOR
	water.background_color = Color("073e54")
	water.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	water.ambient_light_color = Color("81cfd5")
	water.ambient_light_energy = 0.62
	water.fog_enabled = true
	water.fog_light_color = Color("0d6375")
	water.fog_density = 0.086
	camera.environment = water
	camera.make_current()
	_cavern()
	for at: Vector3 in BUBBLES:
		if at.z <= target.z + 3:
			continue
		var pearl := Node3D.new()
		pearl.position = at
		add_child(pearl)
		pearls.append(pearl)
		for i in 6:
			var bubble := _sphere(pearl,Color("7aefff"),0.85)
			bubble.scale *= 0.76 if not i else rng.randf_range(0.08,0.27)
			bubble.position = Vector3.ZERO if not i else Vector3(sin(i)*0.45,i*0.23,cos(i)*0.32)
		light(at,Color("56dfff"),3,2)
	for i in (1 if short_course else 3):
		var eel := preload("res://assets/animals/river_eel.glb").instantiate() as Node3D
		eel.set_script(preload("res://scripts/act1/river_eel.gd"))
		add_child(eel)
		eels.append(eel)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(meter)
	meter.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	meter.offset_top = -115
	meter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	meter.add_theme_font_size_override("font_size",22)
	meter.add_theme_constant_override("outline_size",6)
	sound(camera.position,preload("res://assets/music/sounds/land_water.wav"))

func _sphere(parent: Node3D, color: Color, glow: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radial_segments = 12
	mesh.rings = 6
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.18
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = glow
	if glow==0.85:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color.a = 0.55
		material.rim_enabled = true
	mesh.material = material
	node.mesh = mesh
	parent.add_child(node)
	return node

func _cavern() -> void:
	for side in [-1,1]:
		for i in (10 if short_course else 16):
			var at := Vector3(side*5.45,-1,-i*3.65+2)
			prop("schwefelklamm/sulfur_cliff",at,rng.randf_range(8.7,10.6),-side*PI/2)
			prop("nature/jungle_boulder",Vector3(side*3.8,-0.65,at.z),rng.randf_range(0.85,1.65),i)
			tuft(Vector3(side*3.35,-0.18,at.z),rng.randf_range(0.6,1.4))
	for i in (7 if short_course else 12):
		prop("nature/jungle_boulder",Vector3(0,5.9,-4.8*i),4.6,i)
		if i%2==0:
			prop("ruins/ruin_pillar_broken",Vector3(3 if i%4 else -3,0,-4.8*i),3.7,i)
			light(Vector3(0,5,-4.8*i),Color("49d9e3"),7,2.2)
	var bed := MeshInstance3D.new()
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(16,65)
	var rock := StandardMaterial3D.new()
	rock.albedo_texture = preload("res://assets/cave/textures/rock_face_diffuse_1k.jpg")
	rock.uv1_scale = Vector3(3,13,1)
	floor_mesh.material = rock
	bed.mesh = floor_mesh
	bed.position.z = -25
	add_child(bed)
	prop("ruins/ruin_pedestal",Vector3(0,0,target.z),0.88)
	prop("props/field_chest",Vector3(0,0.88,target.z),1.0)
	prop("schwefelklamm/jaguar_tablet",Vector3(0,0,target.z-3),4.6)
	prop("schwefelklamm/sulfur_cliff",Vector3(0,-0.4,target.z-6),11.5).scale.x *= 2.2
	light(target+Vector3(0,1,1),Color("ffbc50"),6,6)

func _physics_process(delta: float) -> void:
	time += delta
	breath -= delta
	immunity -= delta
	var axis := Input.get_vector("move_left","move_right","move_forward","move_backward")
	var down := Input.is_action_pressed("crouch") or Input.is_physical_key_pressed(KEY_CTRL) or Input.is_physical_key_pressed(KEY_SHIFT)
	for pad in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(pad, JOY_BUTTON_LEFT_SHOULDER) and Input.is_joy_button_pressed(pad, JOY_BUTTON_RIGHT_SHOULDER):
			down = true
	var vertical := -1.0 if down else Input.get_action_strength("jump")
	var direction := Vector3(axis.x,vertical,axis.y).limit_length()
	camera.rotation.x = lerpf(camera.rotation.x, vertical*0.24, 1.0-exp(-7*delta))
	camera.position = (camera.position+direction*4.2*delta).clamp(Vector3(-2.45,0.8,target.z),Vector3(2.45,5,0))
	for pearl in pearls:
		pearl.rotation.y = time
		if pearl.visible and camera.position.distance_to(pearl.position)<1.17:
			pearl.hide()
			breath = minf(AIR,breath+4.0)
			sound(camera.position,preload("res://assets/music/sounds/sulfur_bubble.wav"))
	for i in eels.size():
		if eels[i].swim(time, i, camera.position) and immunity<=0:
			breath -= 3
			immunity = 1.65
			sound(camera.position,preload("res://assets/music/sounds/hurt.wav"))
	meter.modulate = Color("ff995f") if breath<3 or immunity>1 else Color.WHITE
	meter.text = "Luft %d %%   |   Schatz %d m" % [
		ceili(100*maxf(breath,0)/AIR), ceili(camera.position.distance_to(target))]
	if tutorial and time < 6.0:
		meter.text += "   |   Luftblasen sammeln, Aale meiden\n[%s] Aufsteigen   [%s] Abtauchen   [%s] Zurück zum Ufer" % [
			GameState.action_label("jump"), GameState.action_label("crouch") if GameState.using_gamepad else "STRG / SHIFT", GameState.action_label("interact")]
	if breath<=0:
		_finish("Keine Luft mehr! Du bist wieder am Wasserfall.")
	elif camera.position.distance_to(target)<2.05:
		var flag := POOL_GOLD if short_course else GOLD
		var coins := 5 if short_course else 10
		if not GameState.has_flag(flag):
			GameState.set_flag(flag)
			GameState.add_coin(coins)
		_finish("Schatz der versunkenen Kammer geborgen!  +%d Münzen" % coins)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_finish("Zurück am Wasserfall")

func _finish(message: String) -> void:
	set_physics_process(false)
	original.make_current()
	player.process_mode = previous_mode
	GameState.flash_message(message,3.0)
	queue_free()
