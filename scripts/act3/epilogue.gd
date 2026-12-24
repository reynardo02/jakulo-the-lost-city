extends "res://scripts/act1/landscape.gd"
## Das Ende des Spiels (scenes/level_9_end.tscn), je nach Wahl am goldenen Auge:
##
## - eye_choice_taken     „Der Schatzjäger“: Jakulo ist vereist, Leo reich und allein.
## - eye_choice_returned  „Der Hüter“: Sonnenaufgang, die Stadt bleibt verborgen und warm.
## - eye_choice_given     „Die Heimkehr“: Amarus Volk zieht zurück, Rauch und Boote.
##
## Immer: James' Bogen mit den roten Federn in den Trümmern. Baro als Mensch, wenn ihm geholfen
## wurde, Amaru, wenn er frei ist. Danach der Abspann und zurück ins Hauptmenü.
## Die Schauplätze: der Pass über dem Tal (city_vista.gd wie in Level 6), die Trümmer (RUBBLE)
## und das Dorf am Kanal (SHORE), weit auseinander.

const Vista := preload("res://scripts/city_vista.gd")
const MENU := "res://scenes/main_menu.tscn"
const LEO := preload("res://assets/character/Meshy_AI_Adventure_Scout_All_Animations(1).glb")
const BOW := preload("res://assets/village/tribal_bow.glb")
const ARROW := preload("res://scenes/props/red_arrow.tscn")
const WATER := preload("res://assets/level8/water.gdshader")

const BOAT_TURN := 0.0
const RIDGE := Vector3(0, 24.6, -176.0)
const RUBBLE := Vector3(900, 0, 0)
const SHORE := Vector3(900, 0, 300)

const ENDINGS := {
	"taken": {"title": "Der Schatzjäger", "lines": [
		"Das goldene Auge liegt neben mir im Schnee. Hinter mir ist es still geworden.",
		"Erst fror der Kanal. Dann die Gärten. Am Abend war Jakulo nur noch ein weißer Fleck im Tal.",
		"Ich bin reich, reicher als jeder König. Und jede Nacht träume ich vom Eis."]},
	"returned": {"title": "Der Hüter", "lines": [
		"Meine Hände sind leer. Meine Taschen auch.",
		"Aber unten im Tal liegt Jakulo in der Morgensonne, warm und grün. Niemand wird je erfahren, wo es steht.",
		"Manche Schätze findet man, um sie liegen zu lassen."]},
	"given": {"title": "Die Heimkehr", "lines": [
		"Im Dorf von Amarus Volk wartete eine alte Fassung aus Stein. Das Auge passte, als wäre es nie fort gewesen.",
		"Von dort wärmt es das ganze Tal. Und eines Morgens stieg wieder Rauch über Jakulo auf.",
		"Boote auf dem Kanal, Kinder auf den Treppen. Eine Stadt ist kein Schatz. Sie ist ein Zuhause."]},
}

var ending := "returned"
var part := ""              ## für Tests: welcher Abschnitt läuft
var skipping := false
var finished := false
var _cam := Camera3D.new()
var _env: Environment
var _sun := DirectionalLight3D.new()
var _black: ColorRect
var _text: Label
var _ui := CanvasLayer.new()
var _skip: Node
var _snow_mat: StandardMaterial3D


func _ready() -> void:
	rng.seed = 990
	for id: String in ENDINGS:
		if GameState.has_flag(Decisions.EYE_CHOICE + id):
			ending = id
	_build_ui()
	_build_air()
	_build_valley()
	_build_rubble()
	_build_shore()
	_play.call_deferred()


# ---------- Ablauf ----------

func _play() -> void:
	await _wait(0.4)
	part = "truemmer"
	_shot(RUBBLE + Vector3(1.5, 1.5, 3.2), RUBBLE + Vector3(0, 0.55, 0))
	_drift(RUBBLE + Vector3(0.7, 1.05, 2.1), 9.0)
	_fade(0.0, 1.4)
	await _say("Unter den Steinen der Pyramide liegt ein Bogen. Die roten Federn sind grau vom Staub.", 5.0)
	await _say("James war mein ältester Freund. Am Ende war er es wieder." if GameState.has_flag(Decisions.JAMES_FREED) else "James war einmal mein Freund. Ich hätte zu ihm gehen sollen.", 4.4)
	await _cut()
	part = "pass"
	_shot(RIDGE + Vector3(2.8, 2.3, 6.4), RIDGE + Vector3(-1.5, 0.2, -10))
	_drift(RIDGE + Vector3(1.6, 3.4, 4.4), 16.0)
	_fade(0.0, 1.2)
	var lines: Array = ENDINGS[ending].lines
	for i in lines.size():
		if ending == "given" and i == 1:
			await _cut()
			part = "ufer"
			_shot(SHORE + Vector3(-7.0, 3.2, 12.5), SHORE + Vector3(1.0, 1.2, -3.0))
			_drift(SHORE + Vector3(3.0, 2.6, 11.0), 14.0)
			_fade(0.0, 1.0)
		await _say(lines[i], 5.4)
	if GameState.has_flag(Decisions.BARO_HELPED):
		await _cut()
		part = "baro"
		_shot(SHORE + Vector3(24.6, 1.7, 4.2), SHORE + Vector3(22.0, 1.05, 0.0))
		_drift(SHORE + Vector3(23.4, 1.6, 3.6), 9.0)
		_fade(0.0, 1.0)
		await _say("Baro hat das Wasser aus dem Schrein getrunken. Er geht wieder auf zwei Beinen.", 4.4)
		await _say("Er stolpert noch genauso oft.", 3.0)
	if Decisions.villager_freed():
		await _cut()
		part = "amaru"
		_shot(SHORE + Vector3(-19.4, 1.7, 4.4), SHORE + Vector3(-22.0, 1.05, 0.0))
		_drift(SHORE + Vector3(-20.6, 1.6, 3.8), 9.0)
		_fade(0.0, 1.0)
		await _say({
			"taken": "Amaru fragt mich, warum der Winter so früh kommt. Ich sage nichts.",
			"returned": "Amaru weiß als Einziger, was ich getan habe. „Unser Feuer ist immer auch deins, Leo Hunter.“",
			"given": "Amaru steht vor seinem neuen alten Haus. „Willkommen daheim, Leo Hunter.“"}[ending], 5.4)
	await _cut()
	if is_instance_valid(_skip):
		_skip.queue_free()
	_credits()


func _cut() -> void:
	await _wait(0.3)
	_fade(1.0, 0.7)
	await _wait(0.8)


func _shot(from: Vector3, to: Vector3) -> void:
	_cam.global_position = from
	_cam.look_at(to)
	_cam.set_meta("look", to)


func _drift(to: Vector3, seconds: float) -> void:
	var look: Vector3 = _cam.get_meta("look")
	var from := _cam.global_position
	var tween := _cam.create_tween()
	_cam.set_meta("drift", tween)
	tween.tween_method(func(k: float) -> void:
		if _cam.get_meta("look") == look:
			_cam.global_position = from.lerp(to, k)
			_cam.look_at(look), 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _wait(seconds: float) -> void:
	var left := seconds
	while left > 0.0 and not skipping:
		await get_tree().process_frame
		left -= get_process_delta_time()


func _say(text: String, seconds: float) -> void:
	_text.text = text
	await _wait(maxf(seconds, 0.0 if skipping else VoiceOver.play(text) + 0.4))
	if skipping:
		VoiceOver.stop()
	_text.text = ""


func _fade(alpha: float, seconds: float) -> void:
	create_tween().tween_property(_black, "color:a", alpha, 0.0 if skipping else seconds)


# ---------- Abspann ----------

func _credits() -> void:
	part = "abspann"
	_shot(RIDGE + Vector3(0, 7.0, 6.0), RIDGE + Vector3(0, 1.0, -60))
	_fade(0.45, 1.6)
	var roll := VBoxContainer.new()
	roll.set_anchors_preset(Control.PRESET_TOP_WIDE)
	roll.add_theme_constant_override("separation", 10)
	_ui.add_child(roll)
	var gold := Color(1.0, 0.82, 0.42)
	for row: Array in [
			["JAKULO", 64, gold], ["The Lost City", 30, Color.WHITE], ["", 30, gold],
			["Ende: %s" % ENDINGS[ending].title, 40, gold], ["", 20, gold],
			["%d Punkte   ·   %d Münzen   ·   %d Juwelen" % [GameState.score, GameState.coins, GameState.jewel_count()], 24, Color.WHITE], ["", 50, gold],
			["Es waren dabei", 24, gold], ["Leo Hunter", 28, Color.WHITE], ["James", 28, Color.WHITE], ["Baro", 28, Color.WHITE], ["Amaru und sein Volk", 28, Color.WHITE], ["der Kapitän, der Schamane und die Prinzessin", 28, Color.WHITE], ["der Steinjaguar", 28, Color.WHITE], ["", 50, gold],
			["Gemacht mit", 24, gold], ["Godot Engine, Blender und Meshy", 28, Color.WHITE], ["", 50, gold],
			["Das goldene Auge kennt drei Wege.", 26, Color.WHITE], ["Über die Levelwahl kannst du dich noch einmal entscheiden.", 24, Color.WHITE], ["", 60, gold],
			["Danke fürs Spielen!", 44, gold]]:
		roll.add_child(_label(row[0], row[1], row[2]))
	await get_tree().process_frame
	var height := roll.size.y
	var screen := get_viewport().get_visible_rect().size.y
	roll.position.y = screen
	var tween := create_tween()
	tween.tween_property(roll, "position:y", screen * 0.62 - height, 26.0)
	await get_tree().create_timer(1.5).timeout
	finished = true
	var hint := _label("%s: Zum Hauptmenü" % GameState.action_label("interact"), 20, Color(1, 1, 1, 0.75))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -50
	hint.offset_right = -30
	_ui.add_child(hint)


func _unhandled_input(event: InputEvent) -> void:
	if finished and (event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")):
		finished = false
		get_viewport().set_input_as_handled()
		get_tree().change_scene_to_file(MENU)


# ---------- Bau ----------

func _build_ui() -> void:
	_ui.layer = 20
	add_child(_ui)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_black)
	for top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		bar.custom_minimum_size.y = 80
		if not top:
			bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_ui.add_child(bar)
	_text = _label("", 30, Color.WHITE)
	_text.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_text.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_text.offset_bottom = -100
	_text.offset_left = 80
	_text.offset_right = -80
	_ui.add_child(_text)
	_skip = preload("res://scripts/cutscene_skip.gd").new()
	_skip.requested.connect(func() -> void: skipping = true)
	_ui.add_child(_skip)


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02))
	label.add_theme_constant_override("outline_size", 10)
	return label


func _icy() -> bool:
	return ending == "taken"


## Morgenlicht; beim Schatzjäger blaugrauer Winterhimmel und Schneefall.
func _build_air() -> void:
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.42, 0.52, 0.64) if _icy() else Color(0.24, 0.4, 0.68)
	sky.sky_horizon_color = Color(0.6, 0.67, 0.75) if _icy() else Color(1.0, 0.7, 0.45)
	sky.sky_curve = 0.2
	sky.ground_horizon_color = sky.sky_horizon_color
	sky.ground_bottom_color = Color(0.6, 0.66, 0.72) if _icy() else Color(0.45, 0.4, 0.32)
	sky.sun_angle_max = 24.0
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = Sky.new()
	_env.sky.sky_material = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.7, 0.8, 0.95) if _icy() else Color(0.85, 0.78, 0.76)
	_env.ambient_light_energy = 0.42 if _icy() else 0.75
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.glow_enabled = true
	_env.glow_intensity = 0.5
	_env.fog_enabled = true
	_env.fog_light_color = Color(0.6, 0.67, 0.75) if _icy() else Color(1.0, 0.78, 0.58)
	_env.fog_density = 0.0035 if _icy() else 0.0012
	var world := WorldEnvironment.new()
	world.environment = _env
	add_child(world)
	_sun.rotation_degrees = Vector3(-24, 205, 0) if not _icy() else Vector3(-34, 150, 0)
	_sun.light_color = Color(0.86, 0.92, 1.0) if _icy() else Color(1.0, 0.8, 0.56)
	_sun.light_energy = 0.55 if _icy() else 1.6
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 80.0
	add_child(_sun)
	_cam.fov = 55
	_cam.far = 1500
	add_child(_cam)
	_cam.make_current()
	_snow_mat = StandardMaterial3D.new()
	_snow_mat.albedo_color = Color(0.74, 0.8, 0.88)
	_snow_mat.roughness = 0.85
	if not _icy():
		return
	var flakes := CPUParticles3D.new()
	flakes.amount = 500
	flakes.lifetime = 6.0
	flakes.preprocess = 6.0
	flakes.local_coords = false
	flakes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	flakes.emission_box_extents = Vector3(12, 0.5, 12)
	flakes.direction = Vector3(0.3, -1, 0)
	flakes.initial_velocity_min = 1.0
	flakes.initial_velocity_max = 1.8
	flakes.gravity = Vector3(0.1, -0.3, 0)
	var flake := SphereMesh.new()
	flake.radius = 0.025
	flake.height = 0.05
	flake.radial_segments = 6
	flake.rings = 3
	flake.material = _snow_mat
	flakes.mesh = flake
	flakes.position = Vector3(0, 6, -4)
	flakes.top_level = false
	_cam.add_child(flakes)


## Blick vom Pass ins Tal. Beim Schatzjäger liegt alles unter Schnee.
func _build_valley() -> void:
	var city := Node3D.new()
	city.name = "Jakulo"
	city.position = Vector3(0, -45, -300)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "Tal"
	var plane := PlaneMesh.new()
	plane.size = Vector2(900, 900)
	floor_mesh.mesh = plane
	floor_mesh.position = Vector3(0, -0.3, -150)
	city.add_child(floor_mesh)
	city.set_script(Vista)
	city.tree_count = 220
	if _icy():
		city.stone_tint = Color(0.9, 1.0, 1.15)
	add_child(city)
	for i in 34:
		var side := -1.0 if i % 2 else 1.0
		var kind: String = ["city_house", "round_house", "palace_house", "city_house"][i % 4]
		var house := prop("props/level8/" + kind, Vector3.ZERO, rng.randf_range(8, 12), rng.randf() * TAU)
		house.reparent(city, false)
		house.position = Vector3(side * rng.randf_range(24, 80), -0.3, rng.randf_range(-70, 34))
	if _icy():
		floor_mesh.material_override = _snow_mat
		(city.get_node("Berghang") as MeshInstance3D).material_override = _snow_mat
		_frost(city)
	elif ending == "given":
		for i in 9:
			_smoke(city.position + Vector3(rng.randf_range(-80, 80), 14, rng.randf_range(-60, 4)), 3.0)
	# Felsvorsprung, auf dem Leo steht
	var rock := StandardMaterial3D.new()
	rock.albedo_texture = preload("res://assets/cave/textures/rocky_terrain_diffuse_1k.jpg")
	rock.uv1_triplanar = true
	rock.uv1_scale = Vector3.ONE * 0.4
	rock.albedo_color = Color(0.85, 0.78, 0.7)
	var slab := BoxMesh.new()
	slab.size = Vector3(26, 6, 14)
	_mesh(slab, RIDGE + Vector3(0, -3.0, 4.5), _snow_mat if _icy() else rock)
	for i in 12:
		prop("props/cave_boulders", RIDGE + Vector3((i - 5.5) * 2.1 + rng.randf_range(-0.6, 0.6), -0.5, -2.4 + rng.randf_range(-0.5, 0.4)), rng.randf_range(0.5, 1.0), rng.randf() * TAU)
	var leo := _person(LEO, RIDGE + Vector3(-1.1, 0, -0.4), PI + 0.2, "Idle_9")
	leo.name = "Leo"
	if _icy():
		_golden_eye(RIDGE + Vector3(-0.1, 0.32, -0.3), 0.6)


## Alles Grüne und Steinerne wird blass und blau.
func _frost(node: Node) -> void:
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if mesh.name in ["Tal", "Berghang"] or mesh.mesh == null:
			continue
		for i in mesh.mesh.get_surface_count():
			var mat := mesh.get_active_material(i)
			if mat is BaseMaterial3D:
				var cold := mat.duplicate() as BaseMaterial3D
				cold.emission_enabled = true
				cold.emission = Color(0.6, 0.72, 0.85)
				cold.emission_energy_multiplier = 0.3
				mesh.set_surface_override_material(i, cold)


func _mesh(mesh: Mesh, at: Vector3, mat: Material, turn := Vector3.ZERO, size := Vector3.ONE) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = at
	node.rotation = turn
	node.scale = size
	add_child(node)
	return node


func _golden_eye(at: Vector3, size: float) -> void:
	var eye := prop("props/level9/golden_eye", at, size, 0.5)
	eye.position = at
	preload("res://scripts/act3/guardian_hall.gd").dress_eye(eye)
	light(at + Vector3(0, 0.3, 0.4), Color(1.0, 0.72, 0.3), 5.0, 2.0)


func _person(scene: PackedScene, at: Vector3, yaw: float, clip: String) -> Node3D:
	var model := scene.instantiate() as Node3D
	for body in model.find_children("*", "CollisionObject3D", true, false):
		body.free()
	add_child(model)
	model.position = at
	model.rotation.y = yaw
	for animator: AnimationPlayer in model.find_children("*", "AnimationPlayer", true, false):
		if animator.has_animation(clip):
			animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
			animator.play(clip)
			animator.seek(rng.randf() * 2.0)
	return model


func _villager(kind: String, at: Vector3, yaw: float, clip := "Idle") -> Node3D:
	return _person(load("res://assets/village/%s.glb" % kind) as PackedScene, at, yaw, clip)


## Trümmer der Pyramide: James' Bogen, der Köcher ist verschüttet, nur die Federn schauen heraus.
func _build_rubble() -> void:
	var stone := StandardMaterial3D.new()
	stone.albedo_texture = preload("res://assets/cave/factory_stone/wall_albedo.jpg")
	stone.uv1_triplanar = true
	stone.uv1_scale = Vector3.ONE * 0.22
	stone.albedo_color = Color(0.72, 0.8, 0.95) if _icy() else Color(0.85, 0.72, 0.6)
	var ground := PlaneMesh.new()
	ground.size = Vector2(70, 70)
	var dust := StandardMaterial3D.new()
	dust.albedo_texture = preload("res://assets/cave/textures/rocky_terrain_diffuse_1k.jpg")
	dust.uv1_triplanar = true
	dust.uv1_scale = Vector3.ONE * 0.4
	dust.albedo_color = Color(0.9, 0.76, 0.62)
	_mesh(ground, RUBBLE, _snow_mat if _icy() else dust)
	var cube := BoxMesh.new()
	for i in 150:
		var a := rng.randf() * TAU
		var far := rng.randf_range(1.0, 17.0)
		var size := rng.randf_range(0.25, 0.7) + far * 0.07
		var at := RUBBLE + Vector3(cos(a) * far, size * 0.15, sin(a) * far)
		if at.z > RUBBLE.z + 0.6 and absf(at.x - RUBBLE.x) < 3.0:
			continue
		if i % 3 == 0:
			prop("props/cave_boulders", at - Vector3.UP * size * 0.3, size * 1.3, a * 3.0)
		else:
			_mesh(cube, at, stone, Vector3(rng.randf(), rng.randf() * TAU, rng.randf()) * 0.7, Vector3(size * rng.randf_range(0.7, 1.6), size * 0.6, size * rng.randf_range(0.6, 1.1)))
	# Umgestürzte Säulen der Halle und dahinter der Stumpf der Pyramide
	for data: Array in [[-3.4, 0.7, -3.2, 0.9], [4.2, 0.8, -5.0, -0.7], [0.4, 1.4, -8.5, 1.5]]:
		var column := prop("props/level9/hall_pillar", RUBBLE, 7.0, 0.0)
		column.position = RUBBLE + Vector3(data[0], data[1], data[2])
		column.basis = Basis.from_euler(Vector3(0.12, data[3], PI / 2 - 0.08)).scaled(column.scale)
	prop("temple/temple_pyramid", RUBBLE + Vector3(-6, -9, -52), 26.0, 0.3)
	prop("props/cave_boulders", RUBBLE + Vector3(0.1, -0.12, 0.0), 0.75, 0.6)
	prop("props/cave_boulders", RUBBLE + Vector3(-0.85, -0.05, -0.35), 1.0, 2.0)
	_mesh(cube, RUBBLE + Vector3(0.85, 0.25, 0.1), stone, Vector3(0.1, 0.6, 0.28), Vector3(1.0, 0.4, 0.7))
	var bow := BOW.instantiate() as Node3D
	add_child(bow)
	bow.position = RUBBLE + Vector3(0.05, 0.66, 0.15)
	bow.rotation = Vector3(-1.05, 0.5, 1.15)
	bow.scale = Vector3.ONE * 0.8
	for i in 4:
		var arrow := ARROW.instantiate() as Node3D
		add_child(arrow)
		arrow.scale = Vector3.ONE * 1.5
		arrow.position = RUBBLE + Vector3(-0.35 + i * 0.13, 0.2, 0.42 + (i % 2) * 0.12)
		arrow.rotation = Vector3(-0.75 - i * 0.12, 0.3 - i * 0.35, 0)
	var glow := light(RUBBLE + Vector3(1.2, 1.8, 1.6), Color(0.8, 0.9, 1.0) if _icy() else Color(1.0, 0.78, 0.5), 5.0, 1.0)
	glow.shadow_enabled = true


## Dorf am Kanal: Hütten, Feuer, Boote. In der Heimkehr voller Menschen.
func _build_shore() -> void:
	var grass := StandardMaterial3D.new()
	grass.albedo_texture = preload("res://assets/cave/textures/rocky_terrain_diffuse_1k.jpg")
	grass.uv1_triplanar = true
	grass.uv1_scale = Vector3.ONE * 0.25
	grass.albedo_color = Color(0.62, 0.72, 0.36)
	var ground := BoxMesh.new()
	ground.size = Vector3(120, 1, 40)
	_mesh(ground, SHORE + Vector3(0, -0.5, 12.0), _snow_mat if _icy() else grass)
	var far_bank := BoxMesh.new()
	far_bank.size = Vector3(160, 2, 40)
	_mesh(far_bank, SHORE + Vector3(0, -0.8, -42.0), _snow_mat if _icy() else grass)
	var canal := PlaneMesh.new()
	canal.size = Vector2(160, 30)
	var water := ShaderMaterial.new()
	water.shader = preload("res://assets/level6/ice.gdshader") if _icy() else WATER
	if not _icy():
		water.set_shader_parameter("flow", Vector2(0.3, 0.0))
		water.set_shader_parameter("foam_amount", 0.05)
		water.set_shader_parameter("deep", Color(0.05, 0.17, 0.2))
		water.set_shader_parameter("shallow", Color(0.13, 0.3, 0.3))
	_mesh(canal, SHORE + Vector3(0, -0.35, -15.0), water)
	for data: Array in [[-26.0, 5.5, 2.6], [-15.0, 6.5, -2.9], [9.0, 7.5, 3.0], [18.0, 5.0, 2.7], [28.0, 6.5, -2.8]]:
		# In der Heimkehr stehen sie in Jakulos Steinhäusern, sonst im Dorf im Dschungel
		var home: String = ["props/level8/city_house", "props/level8/round_house"][absi(int(data[0])) % 2] if ending == "given" else "village/hut"
		prop(home, SHORE + Vector3(data[0], -0.05, data[1] - 9.0 if absf(data[0]) > 12.0 else -1.5), 4.4, data[2])
	for i in 26:
		var x := rng.randf_range(-60, 60)
		prop(["nature/palm", "nature/tree_medium"][i % 2], SHORE + Vector3(x, 0, -26.0 - rng.randf() * 14.0), rng.randf_range(7, 12), rng.randf() * TAU)
	var pyramid := prop("temple/temple_pyramid", SHORE + Vector3(10, -1, -100), 46.0, 0.0)
	pyramid.name = "PyramideFern"
	if _icy():
		for child in get_children():
			if child is Node3D and child.position.z > 150.0 and not child is MeshInstance3D:
				_frost(child)
	_fire(SHORE + Vector3(22.9, 0, 1.0))
	_fire(SHORE + Vector3(2.0, 0, 3.0))
	if GameState.has_flag(Decisions.BARO_HELPED):
		_villager("villager_c", SHORE + Vector3(22.0, 0, 0.0), 0.5).name = "Baro"
	if Decisions.villager_freed():
		_villager("villager_amaru", SHORE + Vector3(-22.0, 0, 0.0), 0.5).name = "Amaru"
	if ending != "given":
		return
	for data: Array in [["villager_a", 0.4, 2.2, 1.0], ["villager_b", 3.6, 2.4, -1.2], ["village_child", 2.6, 4.6, 3.0], ["villager_c", -3.6, 1.0, 0.4], ["villager", 7.4, 3.4, -0.7], ["village_child", -1.6, 3.4, 1.2], ["chief", 5.6, 0.6, -0.2]]:
		_villager(data[0], SHORE + Vector3(data[1], 0, data[2]), data[3])
	for data: Array in [["villager_b", -9.0, 4.4, PI / 2], ["village_child", -11.0, 5.4, PI / 2]]:
		var walker := _villager(data[0], SHORE + Vector3(data[1], 0, data[2]), data[3], "Walk")
		walker.create_tween().tween_property(walker, "position:x", SHORE.x + data[1] + 18.0, 17.0)
	for i in 3:
		_boat(SHORE + Vector3(-14.0 + i * 11.0, -0.3, -8.5 - i * 5.0), 0.5 - i * 0.12)
	for i in 5:
		_smoke(SHORE + Vector3(-40 + i * 22, 4.0, -48.0), 1.0)


func _fire(at: Vector3) -> void:
	prop("props/stone_brazier", at, 0.7, rng.randf() * TAU)
	var glow := light(at + Vector3.UP * 1.2, Color("ff9a48"), 7.0, 1.8)
	glow.set_script(preload("res://scripts/flicker_light.gd"))
	_smoke(at + Vector3.UP * 0.7, 0.35)


## Schmale Rauchsäule.
func _smoke(at: Vector3, size: float) -> void:
	var cloud := CPUParticles3D.new()
	cloud.amount = 26
	cloud.lifetime = 7.0
	cloud.preprocess = 7.0
	cloud.direction = Vector3.UP
	cloud.spread = 8.0
	cloud.initial_velocity_min = 1.2 * size
	cloud.initial_velocity_max = 2.0 * size
	cloud.gravity = Vector3(0.15, 0.1, 0) * size
	cloud.scale_amount_min = 0.7
	cloud.scale_amount_max = 1.5
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.3))
	grow.add_point(Vector2(1, 1.0))
	cloud.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.4), Color(1, 1, 1, 0.0)])
	fade.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	cloud.color_ramp = fade
	var puff := QuadMesh.new()
	puff.size = Vector2.ONE * 2.0 * size
	var spot := GradientTexture2D.new()
	spot.gradient = Gradient.new()
	spot.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	spot.fill = GradientTexture2D.FILL_RADIAL
	spot.fill_from = Vector2(0.5, 0.5)
	spot.fill_to = Vector2(0.5, 0.0)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.8, 0.76, 0.72, 0.7)
	mat.albedo_texture = spot
	puff.material = mat
	cloud.mesh = puff
	cloud.position = at
	add_child(cloud)


## Schilfboot aus Level 8 mit einem Menschen darin, treibt den Kanal hinunter.
func _boat(at: Vector3, speed: float) -> void:
	var holder := Node3D.new()
	add_child(holder)
	holder.position = at
	var boat := prop("props/level8/reed_boat", Vector3.ZERO, 1.5, BOAT_TURN)
	boat.reparent(holder, false)
	var kinds := ["villager_a", "villager_c", "villager"]
	var person := _villager(kinds[rng.randi() % 3], Vector3(0.2, 0.28, 0), PI / 2)
	person.reparent(holder, false)
	holder.create_tween().tween_property(holder, "position:x", at.x + speed * 60.0, 60.0)
