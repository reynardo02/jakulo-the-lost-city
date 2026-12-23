extends "res://scripts/act1/temple_kit.gd"
## Gemeinsame Werkzeuge für die Levels von Akt 3 (Jakulo): Steinflächen, Blöcke, Benutzen-Punkte
## mit Beschriftung, kurze Szenen mit Untertiteln, Münzen, Juwelen, Notizen und rote Federn.
## Tempelwände, Boden und Dach kommen aus temple_kit.gd. Die Level-Skripte füllen `_spots()`.

const COIN := preload("res://scenes/coin.tscn")
const JEWEL := preload("res://scenes/pickups/jewel.tscn")
const LANTERN := preload("res://scenes/props/wall_lantern.tscn")
const NoteTrigger := preload("res://scripts/note_trigger.gd")
const STONE_DIR := "res://assets/cave/factory_stone/"
const STONE_SHADER := preload("res://assets/cave/factory_stone/factory_stone.gdshader")
const STONE := preload("res://assets/music/sounds/stone_hit.wav")
const CHIME := preload("res://assets/music/sounds/coin.wav")
const RUMBLE := preload("res://assets/music/sounds/rumble.wav")

@onready var player: CharacterBody3D = $Player
@onready var chase: Camera3D = $Player/CameraPivot/SpringArm3D/Camera3D

var view := Camera3D.new()
var prompt: Label3D
var in_scene := false
var skipping := false
var scene_ui: CanvasLayer
var speaker_label: Label
var text_label: Label
var black: ColorRect


class Spot:
	var pos: Vector3
	var radius: float
	var label: Callable
	var action: Callable


func _setup_tools() -> void:
	prompt = label_at(Vector3.ZERO, "")
	prompt.visibility_range_end = 0
	view.name = "SzenenKamera"
	add_child(view)


# ---------- Benutzen ----------

## Stellen, an denen gerade etwas benutzt werden kann. Das Level überschreibt das.
func _spots() -> Array[Spot]:
	return []



func _spot(pos: Vector3, radius: float, label: String, action: Callable) -> Spot:
	var spot := Spot.new()
	spot.pos = pos
	spot.radius = radius
	spot.label = func() -> String: return label
	spot.action = action
	return spot


func _nearest_spot() -> Spot:
	var best: Spot
	var best_dist := INF
	for spot in _spots():
		var flat := spot.pos - player.global_position
		if absf(flat.y) > 2.2:
			continue
		flat.y = 0.0
		var d := flat.length()
		if d < spot.radius and d < best_dist:
			best = spot
			best_dist = d
	return best


func _update_prompt() -> void:
	var spot := _nearest_spot() if player.is_physics_processing() and not in_scene else null
	if spot == null:
		prompt.text = ""
		return
	prompt.text = "%s  %s" % [_interact_label(), spot.label.call()]
	prompt.global_position = spot.pos + Vector3.UP * 2.1


func _unhandled_input(event: InputEvent) -> void:
	if in_scene or not event.is_action_pressed("interact") or GameState.ui_just_closed() or not player.is_physics_processing():
		return
	var spot := _nearest_spot()
	if spot:
		get_viewport().set_input_as_handled()
		spot.action.call()


func _interact_label() -> String:
	var key := GameState.action_label("interact")
	return key + " kurz" if GameState.using_gamepad else key


## Für Tests: Benutzen an der nächsten Stelle, als hätte man die Taste gedrückt.
func interact_here() -> bool:
	var spot := _nearest_spot()
	if spot == null:
		return false
	spot.action.call()
	return true


# ---------- Szenen ----------
# Überspringen (X halten) setzt `skipping`: Wartezeiten enden sofort, Bewegungen springen ans Ziel.


func _scene_begin() -> void:
	in_scene = true
	skipping = false
	prompt.text = ""
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO
	if player.has_method("reset_to_idle"):
		player.reset_to_idle()
	GameState.show_message("")
	view.make_current()
	scene_ui = CanvasLayer.new()
	scene_ui.layer = 15
	add_child(scene_ui)
	for top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		bar.custom_minimum_size = Vector2(0, 90)
		if not top:
			bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
		scene_ui.add_child(bar)
	black = ColorRect.new()
	black.color = Color(0, 0, 0, 0)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	scene_ui.add_child(black)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.offset_bottom = -108.0
	box.alignment = BoxContainer.ALIGNMENT_END
	scene_ui.add_child(box)
	speaker_label = _caption(26, Color(1.0, 0.85, 0.45))
	text_label = _caption(30, Color.WHITE)
	box.add_child(speaker_label)
	box.add_child(text_label)
	var skip := preload("res://scripts/cutscene_skip.gd").new()
	skip.requested.connect(func() -> void: skipping = true)
	scene_ui.add_child(skip)
	await get_tree().process_frame


func _scene_end() -> void:
	if scene_ui:
		scene_ui.queue_free()
		scene_ui = null
	chase.make_current()
	player.set_physics_process(true)
	in_scene = false
	skipping = false


func _caption(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 10)
	return label


func _say(who: String, text: String, seconds: float) -> void:
	if speaker_label:
		speaker_label.text = who
		text_label.text = text
	await _wait(seconds)
	if speaker_label:
		speaker_label.text = ""
		text_label.text = ""


func _wait(seconds: float) -> void:
	var left := seconds
	while left > 0.0 and not skipping:
		await get_tree().process_frame
		left -= get_process_delta_time()


## Bewegt eine Eigenschaft weich zum Ziel und wartet, bis sie da ist (beim Überspringen sofort).
func _move(node: Object, property: String, value: Variant, seconds: float) -> void:
	if skipping or seconds <= 0.0:
		node.set_indexed(property, value)
		return
	var tween := create_tween()
	tween.tween_property(node, property, value, seconds)
	while tween.is_running():
		if skipping:
			tween.kill()
			node.set_indexed(property, value)
			return
		await get_tree().process_frame


func _cam(pos: Vector3, look: Vector3) -> void:
	view.global_position = pos
	view.look_at(look)
	view.fov = 50.0


func _fade(alpha: float, seconds: float) -> void:
	if black:
		create_tween().tween_property(black, "color:a", alpha, 0.0 if skipping else seconds)


func _face_player(target: Vector3) -> void:
	var flat := target - player.global_position
	if "visuals" in player and Vector2(flat.x, flat.z).length() > 0.01:
		player.visuals.global_rotation.y = atan2(flat.x, flat.z)


# ---------- Bau ----------


func _stone(texture: String, tile: float, tint := Vector3.ONE, metal := 0.0, moving := false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = STONE_SHADER
	mat.set_shader_parameter("albedo_tex", load(STONE_DIR + texture + "_albedo.jpg"))
	mat.set_shader_parameter("normal_tex", load(STONE_DIR + texture + "_normal.jpg"))
	mat.set_shader_parameter("rough_tex", load(STONE_DIR + texture + "_rough.jpg"))
	mat.set_shader_parameter("tile_size", tile)
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("metallic", metal)
	mat.set_shader_parameter("local_space", moving)
	return mat


## Fester Kasten von `a` bis `b` (Ecken), sichtbar mit `mat`.
func _block(a: Vector3, b: Vector3, mat: Material = null, collide := true, parent: Node3D = self) -> Node3D:
	var lo := Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z))
	var hi := Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z))
	var size := hi - lo
	var holder: Node3D
	if collide:
		holder = StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		holder.add_child(shape)
	else:
		holder = Node3D.new()
	holder.position = (lo + hi) * 0.5
	if mat != null:
		var mesh := MeshInstance3D.new()
		var cube := BoxMesh.new()
		cube.size = size
		mesh.mesh = cube
		mesh.material_override = mat
		holder.add_child(mesh)
	parent.add_child(holder)
	return holder


func _lantern(pos: Vector3, yaw: float) -> void:
	var lamp := LANTERN.instantiate() as Node3D
	lamp.position = pos
	lamp.rotation.y = yaw
	add_child(lamp)


func _coin(pos: Vector3) -> void:
	var coin := COIN.instantiate() as Node3D
	coin.position = pos + Vector3.UP * 0.6
	add_child(coin)


func _jewel(pos: Vector3, flag: String, emerald := false) -> Node3D:
	var gem := JEWEL.instantiate() as Node3D
	gem.set("pickup_flag", flag)
	gem.position = pos
	if emerald:
		gem.set("message", "Ein Smaragd!")
		var glow := gem.get_node_or_null("Glow") as OmniLight3D
		if glow:
			glow.light_color = Color(0.2, 1.0, 0.45)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.08, 0.75, 0.32, 0.9)
		mat.metallic = 0.3
		mat.roughness = 0.12
		mat.emission_enabled = true
		mat.emission = Color(0.05, 0.5, 0.2)
		for mesh: MeshInstance3D in gem.find_children("*", "MeshInstance3D", true, false):
			mesh.material_override = mat
	add_child(gem)
	return gem


func _note_area(pos: Vector3, note_id: String, size := Vector3(3, 2.5, 3)) -> void:
	var area := Area3D.new()
	area.set_script(NoteTrigger)
	area.set("note_id", note_id)
	area.collision_layer = 0
	area.collision_mask = 2
	area.position = pos + Vector3.UP * size.y / 2
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	area.add_child(shape)
	add_child(area)


func _paper(pos: Vector3, yaw: float) -> void:
	var mesh := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.32, 0.42)
	quad.orientation = PlaneMesh.FACE_Y
	mesh.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.92, 0.86, 0.7)
	mat.emission_enabled = true
	mat.emission = Color(0.25, 0.22, 0.15)
	mesh.material_override = mat
	mesh.position = pos
	mesh.rotation.y = yaw
	add_child(mesh)


func _red_arrow(pos: Vector3, yaw: float) -> Node3D:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = yaw
	var shaft := MeshInstance3D.new()
	var stick := CylinderMesh.new()
	stick.top_radius = 0.012
	stick.bottom_radius = 0.012
	stick.height = 0.6
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.32, 0.2)
	stick.material = wood
	shaft.mesh = stick
	shaft.rotation.x = PI / 2
	shaft.position.z = 0.25
	holder.add_child(shaft)
	var fletch := MeshInstance3D.new()
	var vane := PrismMesh.new()
	vane.size = Vector3(0.09, 0.16, 0.01)
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.85, 0.08, 0.06)
	red.emission_enabled = true
	red.emission = Color(0.4, 0.02, 0.0)
	vane.material = red
	fletch.mesh = vane
	fletch.rotation.x = PI / 2
	fletch.position.z = 0.52
	holder.add_child(fletch)
	return holder
