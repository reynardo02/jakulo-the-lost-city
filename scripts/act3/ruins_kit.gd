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
const FlickerLight := preload("res://scripts/flicker_light.gd")
const IceWall := preload("res://scripts/ice_wall.gd")
const ICE_SHADER := preload("res://assets/level6/ice.gdshader")
const RUMBLE := preload("res://assets/music/sounds/rumble.wav")

## Über die Gruppe, damit auch die Stadtviertel von Level 8 (eigene Knoten) das Kit nutzen können.
@onready var player: CharacterBody3D = get_tree().get_first_node_in_group("player")
@onready var chase: Camera3D = player.get_node("CameraPivot/SpringArm3D/Camera3D")

var view := Camera3D.new()
var prompt: Label3D
var in_scene := false
var skipping := false
var scene_ui: CanvasLayer
var speaker_label: Label
var text_label: Label
var black: ColorRect
var _wall_mat: ShaderMaterial
var _floor_mat: ShaderMaterial
var _rock_mat: ShaderMaterial
var _iron_mat: ShaderMaterial
var _gold_mat: StandardMaterial3D
var _jade_mat: StandardMaterial3D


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
	await _wait(maxf(seconds, 0.0 if skipping else VoiceOver.play(text) + 0.25))
	if skipping:
		VoiceOver.stop()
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


# ---------- Bau: Materialien und kleine Teile ----------


func _build_materials() -> void:
	_wall_mat = _stone("wall", 6.0, Vector3(1.0, 0.92, 0.78))
	_floor_mat = _stone("floor", 6.0, Vector3(0.95, 0.88, 0.76))
	_rock_mat = _stone("rock", 9.0, Vector3(0.72, 0.7, 0.62))
	_iron_mat = _stone("iron", 4.0, Vector3(0.5, 0.44, 0.38), 0.5, true)
	_gold_mat = StandardMaterial3D.new()
	_gold_mat.albedo_color = Color(1.0, 0.72, 0.24)
	_gold_mat.metallic = 0.75
	_gold_mat.roughness = 0.32
	_gold_mat.emission_enabled = true
	_gold_mat.emission = Color(0.8, 0.45, 0.08)
	_gold_mat.emission_energy_multiplier = 0.45
	_jade_mat = StandardMaterial3D.new()
	_jade_mat.albedo_color = Color(0.2, 0.75, 0.62)
	_jade_mat.emission_enabled = true
	_jade_mat.emission = Color(0.12, 0.8, 0.62)
	_jade_mat.emission_energy_multiplier = 0.9
	_jade_mat.roughness = 0.4


func _mesh_part(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, turn := Vector3.ZERO, size := Vector3.ONE) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	node.rotation = turn
	node.scale = size
	node.material_override = mat
	parent.add_child(node)
	return node


## Zeichen (Auge, Sonne, Wasser) flach in der xy-Ebene, etwa `size` m breit.
func _symbol(kind: String, parent: Node3D, pos: Vector3, size: float, mat: Material, turn := Vector3.ZERO) -> Node3D:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation = turn
	holder.scale = Vector3.ONE * size
	parent.add_child(holder)
	var bar := BoxMesh.new()
	bar.size = Vector3.ONE
	match kind:
		"auge":
			# Mandel aus zwei Bögen, in der Mitte die Pupille
			for side in [-1, 1]:
				for i in 8:
					var next := Vector2(lerpf(-0.5, 0.5, (i + 1) / 8.0), sin((i + 1) / 8.0 * PI) * 0.27 * side)
					var from := Vector2(lerpf(-0.5, 0.5, i / 8.0), sin(i / 8.0 * PI) * 0.27 * side)
					var mid := (from + next) / 2
					_mesh_part(holder, bar, Vector3(mid.x, mid.y, 0), mat, Vector3(0, 0, (next - from).angle()), Vector3(from.distance_to(next) + 0.03, 0.06, 0.05))
			var ball_mesh := SphereMesh.new()
			_mesh_part(holder, ball_mesh, Vector3.ZERO, mat, Vector3.ZERO, Vector3(0.26, 0.26, 0.1))
		"sonne":
			var disc := CylinderMesh.new()
			disc.top_radius = 0.2
			disc.bottom_radius = 0.2
			disc.height = 0.05
			_mesh_part(holder, disc, Vector3.ZERO, mat, Vector3(PI / 2, 0, 0))
			for i in 8:
				var a := TAU * i / 8
				_mesh_part(holder, bar, Vector3(cos(a), sin(a), 0) * 0.37, mat, Vector3(0, 0, a), Vector3(0.19, 0.06, 0.05))
		"wasser":
			for row in 3:
				for i in 6:
					var up := 1 if i % 2 else -1
					_mesh_part(holder, bar, Vector3(-0.42 + i * 0.168, 0.24 - row * 0.24, 0), mat, Vector3(0, 0, up * 0.6), Vector3(0.21, 0.055, 0.05))
	return holder


## Boden mit eigener Steinfläche, `depth` dick.
func _slab(x0: float, x1: float, z0: float, z1: float, y := 0.0, depth := 0.6) -> void:
	_block(Vector3(x0, y - depth, z0), Vector3(x1, y, z1), _floor_mat)


## Schräge Steinfläche von (z0, y0) nach hinten bis (z1, y1).
func _ramp(x0: float, x1: float, z0: float, z1: float, y0: float, y1: float) -> void:
	var way := Vector2(z0 - z1, y1 - y0)
	var holder := Node3D.new()
	holder.position = Vector3((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
	holder.rotation.x = way.angle()
	add_child(holder)
	var half := (x1 - x0) / 2
	_block(Vector3(-half, -0.4, -way.length() / 2), Vector3(half, 0, way.length() / 2), _floor_mat, true, holder)


## Feuerschale. Im Tempel sind fast alle längst erloschen (`lit` = false).
func _brazier(pos: Vector3, lit := true) -> void:
	prop("props/stone_brazier", pos, 1.2, rng.randf() * TAU)
	_solid(pos + Vector3.UP * 0.6, Vector3(0.9, 1.2, 0.9))
	if not lit:
		return
	var glow := OmniLight3D.new()
	glow.set_script(FlickerLight)
	glow.position = pos + Vector3.UP * 1.7
	glow.light_color = Color("ff9a48")
	glow.omni_range = 8.0
	glow.light_energy = 1.9
	add_child(glow)
	var ember := StandardMaterial3D.new()
	ember.albedo_color = Color(1.0, 0.45, 0.1)
	ember.emission_enabled = true
	ember.emission = Color(1.0, 0.4, 0.08)
	ember.emission_energy_multiplier = 3.0
	for i in 5:
		var coal := SphereMesh.new()
		coal.radius = 0.11
		coal.height = 0.18
		coal.radial_segments = 8
		coal.rings = 4
		var a := TAU * i / 5
		_mesh_part(self, coal, pos + Vector3(cos(a) * 0.16, 1.16, sin(a) * 0.16), ember)


func _feather(pos: Vector3, yaw: float) -> void:
	var arrow := _red_arrow(pos, yaw)
	arrow.scale = Vector3.ONE * 1.3
	add_child(arrow)


func _rope(from: Vector3, to: Vector3, mat: Material) -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = 0.035
	tube.bottom_radius = 0.035
	tube.height = from.distance_to(to)
	tube.radial_segments = 8
	var node := _mesh_part(self, tube, (from + to) / 2, mat)
	node.basis = Basis(Quaternion(Vector3.UP, (to - from).normalized()))


func _shake(seconds: float) -> void:
	var tween := create_tween()
	for i in int(seconds / 0.05):
		tween.tween_property(chase, "h_offset", rng.randf_range(-0.07, 0.07), 0.05)
	tween.tween_property(chase, "h_offset", 0.0, 0.05)


var snow_color := Color(0.93, 0.95, 1.0)   ## Schneekappen der Eiswände


## Gefrorener Wasserfall als Kletterwand (scripts/ice_wall.gd), Vorderseite nach lokal +z.
func _ice_wall(foot: Vector3, high: float, wide := 7.0, yaw := 0.0) -> Node3D:
	var size := Vector3(wide, high, 2.4)
	var mat := ShaderMaterial.new()
	mat.shader = ICE_SHADER
	var ice_wall := Node3D.new()
	ice_wall.name = "Eiswand"
	ice_wall.position = foot
	ice_wall.rotation.y = yaw
	ice_wall.set_script(IceWall)
	var area := Area3D.new()
	area.name = "Area"
	area.collision_layer = 0
	area.collision_mask = 2
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, 2.2, 2.2)
	shape.shape = box
	shape.position = Vector3(0, 1.0, 1.2)
	area.add_child(shape)
	ice_wall.add_child(area)
	_block(Vector3(-size.x / 2, -1.0, 0.225 - size.z), Vector3(size.x / 2, size.y, 0.225), mat, true, ice_wall)
	# Gefrorene Wasserzungen vor dem Block, oben eine Schneekappe
	var tongue := CylinderMesh.new()
	tongue.radial_segments = 14
	for i in int(wide / 0.54):
		var thick := rng.randf_range(0.42, 0.75)
		var tall := high * rng.randf_range(0.86, 1.0)
		_mesh_part(ice_wall, tongue, Vector3(0.1 - wide / 2 + i * 0.57, tall / 2 - 0.1, 0.3 - thick * 0.8), mat, Vector3(0, rng.randf() * TAU, 0), Vector3(thick * 2, tall / 2, thick * 1.8))
	var snow := StandardMaterial3D.new()
	snow.albedo_color = snow_color
	snow.roughness = 0.9
	var lump := SphereMesh.new()
	for i in int(wide / 0.58):
		_mesh_part(ice_wall, lump, Vector3(0.2 - wide / 2 + i * 0.6, high - 0.12, rng.randf_range(-0.5, -0.1)), snow, Vector3.ZERO, Vector3(1.3, rng.randf_range(0.4, 0.62), rng.randf_range(1.2, 1.8)))
	var paths: Array[NodePath] = []
	for i in 3:
		var mark := Marker3D.new()
		mark.name = "Griff%d" % (i + 1)
		mark.position = Vector3(0, high + 0.05, -0.75) if i == 2 else Vector3(0, high * (i + 1) / 3.0, 0.35)
		ice_wall.add_child(mark)
		paths.append(NodePath(String(mark.name)))
	ice_wall.set("holds", paths)
	add_child(ice_wall)
	return ice_wall
