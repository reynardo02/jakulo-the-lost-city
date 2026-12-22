extends "res://scripts/act1/landscape.gd"

const ROCK := preload("res://assets/ruins/materials/portal_stone.tres")
# Wände, Säulen, Schlangenköpfe, Tor und Masken sind Meshy-Modelle (auf ±0,95 m normiert).
# _fitted() setzt sie in den Platz der alten Blender-Teile ein.
const WALL := preload("res://assets/temple/inside/meshy/wall_blocks.glb")
const WALL_MASK := preload("res://assets/temple/inside/meshy/wall_mask.glb")
const JADE_MASK := preload("res://assets/temple/inside/meshy/jade_mask.glb")
const TILE := preload("res://assets/temple/inside/paving.glb")
const GUARD := preload("res://assets/temple/inside/meshy/pillar.glb")
const LEVER_BASE := preload("res://assets/temple/inside/lever_base.glb")
const LEVER_ARM := preload("res://assets/temple/inside/lever_arm.glb")
const TILTS := [Vector3.LEFT, Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK]
const TILT := 0.62
const DIAL := preload("res://assets/temple/inside/dial.glb")
const SERPENT := preload("res://assets/temple/inside/meshy/serpent.glb")
const DISC := preload("res://assets/temple/inside/sun_disc.glb")
const KITE := preload("res://assets/temple/inside/kite.glb")
const ELBOW := preload("res://assets/temple/inside/elbow.glb")
const SPAN := preload("res://assets/temple/inside/span.glb")
const GATE := preload("res://assets/temple/inside/meshy/gate.glb")
const STONE := preload("res://assets/music/sounds/stone_hit.wav")
const CHIME := preload("res://assets/music/sounds/coin.wav")
const GOLD := Color("ffac51")
const JADE := Color("46efd5")
const ARROWS := ["↑", "→", "↓", "←"]
# Lösung Halle 3 (jeder Hebel nimmt den rechten Nachbarn mit): 2, 1, 3, 0, 1 Mal ziehen.
# Hebel 3 steht am Anfang schon richtig und wird beim Lösen erst verstellt.
const TARGETS := [[1, 2, 3], [3, 2, 1, 3], [2, 3, 0, 3, 1]]
const LANES := [
	[0, 0, 1, 1, 0, 0],
	[0, -1, -1, 0, 1, 1, 0, 0],
	[0, 1, 2, 2, 1, 0, -1, -1, 0, 0],
]
const TITLES := ["Der Sonnenpfad", "Die Schlange", "Das Sonnenrad"]

class Piece:
	var group: int
	var yaw: float
	var model: Node3D
	var deck := PackedVector3Array()

class Hall:
	var start: float
	var pit: float
	var end: float
	var target: Array
	var turns: Array[int] = []
	var levers: Array[Node3D] = []
	var pieces: Array[Piece] = []
	var signs: Array[Label3D] = []
	var roof: Node3D
	var gate: StaticBody3D
	var barrier: StaticBody3D
	var solved_at := -1.0
	var solved := false
	var moving := false

var active_hall: Hall
var overhead := Camera3D.new()
var ring := MeshInstance3D.new()
var action_hint := Label.new()
@onready var chase: Camera3D = $Player/CameraPivot/SpringArm3D/Camera3D
@onready var player: CharacterBody3D = $Player
var halls: Array[Hall] = []
var safe_spot := Vector3(0, 3.2, 1)
var secret_depth: float
var secret: StaticBody3D
var treasure: Node3D
var prompt: Label3D
var stone_finishes := {}
var meshy_bounds := {}
var barrier_hint_at := -10.0
var clock := 0.0


func _enter_tree() -> void:
	GameState.set_flag("inside_temple_open", false)


func _ready() -> void:
	_entrance()
	var start := 12.0
	for i in TARGETS.size():
		var hall := _hall(start, i)
		halls.append(hall)
		_corridor(hall.end, i)
		start = hall.end + 12
	$MagicPortal.position.z = -halls.back().end - 8
	secret_depth = halls[0].end + 6
	_secret_room()
	prompt = label_at(Vector3.ZERO, "")
	_setup_view()


func _set_view(room: Hall) -> void:
	if active_hall == room:
		return
	if active_hall:
		active_hall.roof.show()
		for sign_label in active_hall.signs:
			sign_label.hide()
	active_hall = room
	player.set("fixed_camera", room != null)
	if room == null:
		ring.hide()
		chase.make_current()
		return
	room.roof.hide()
	for sign_label in room.signs:
		sign_label.visible = not room.solved
	# Der Spieler und die Ausweichrolle lesen die Blickrichtung vom Pivot.
	$Player/CameraPivot.global_rotation = Vector3(0, PI, 0)
	overhead.make_current()
	_frame_hall(1.0)
	overhead.reset_physics_interpolation()


func _frame_hall(weight: float) -> void:
	var room := active_hall
	var pos := player.position
	var depth := -pos.z
	# Beim Herantreten an die Hebel rückt der Eingang aus dem Bild.
	var height := 11.0
	var eye_depth := room.start + 2.0
	var near_angle := atan2(height, minf(depth - eye_depth - 2.6, 2.45))
	var far_angle := atan2(height, room.end - 5.0 - eye_depth)
	var pitch := (near_angle + far_angle) / 2.0
	var angle := rad_to_deg(near_angle - far_angle)
	var center: float = (room.levers.front().position.x + room.levers.back().position.x) * 0.5
	var x := clampf(center, pos.x - 7.0, pos.x + 7.0)
	overhead.position = overhead.position.lerp(Vector3(x, height, -eye_depth), weight)
	overhead.rotation.x = lerpf(overhead.rotation.x, -pitch, weight)
	overhead.fov = lerpf(overhead.fov, angle, weight)
	ring.position = pos + Vector3.UP * 0.04
	ring.visible = pos.y >= -0.1


func _process(delta: float) -> void:
	if active_hall:
		_frame_hall(1.0 - exp(-delta * 7.0))


func _setup_view() -> void:
	overhead.name = "Vogelperspektive"
	add_child(overhead)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("fff0ac")
	var hoop := TorusMesh.new()
	hoop.outer_radius = 0.56
	hoop.inner_radius = 0.49
	hoop.material = mat
	ring.mesh = hoop
	ring.hide()
	add_child(ring)
	var hud := CanvasLayer.new()
	add_child(hud)
	hud.add_child(action_hint)
	action_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	action_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	action_hint.add_theme_font_size_override("font_size", 22)
	action_hint.add_theme_constant_override("outline_size", 7)
	action_hint.add_theme_color_override("font_outline_color", Color.BLACK)
	action_hint.add_theme_color_override("font_color", Color("fff0ac"))
	action_hint.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	action_hint.offset_left = 24
	action_hint.offset_right = 410
	action_hint.offset_top = 64
	action_hint.offset_bottom = 104


func _model(scene: PackedScene, pos: Vector3, yaw := 0.0, parent: Node3D = self) -> Node3D:
	var model := scene.instantiate() as Node3D
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(surface) as StandardMaterial3D
			if material == null:
				continue
			var key := material.resource_name
			if key == "Basalt":
				mesh.set_surface_override_material(surface, ROCK)
			elif key in ["Kalk", "Moos"]:
				if not stone_finishes.has(key):
					var stone := material.duplicate() as StandardMaterial3D
					stone.uv1_triplanar = true
					stone.uv1_scale = Vector3.ONE * 0.34
					stone.albedo_texture = preload("res://assets/cave/textures/rock_face_diffuse_1k.jpg")
					stone.albedo_color = Color("ffe6bb") if key == "Kalk" else Color("c2d2b2")
					stone.normal_enabled = true
					stone.normal_texture = preload("res://assets/cave/textures/rock_face_nor_gl_1k.jpg")
					stone.normal_scale = 0.38
					stone_finishes[key] = stone
				mesh.set_surface_override_material(surface, stone_finishes[key])
	model.position = pos
	model.rotation.y = yaw
	parent.add_child(model)
	return model


# Passt ein Meshy-Modell in einen Kasten. Mit fit_height wird gleichmäßig nach der Höhe skaliert,
# das Modell steht dann unten auf dem Kasten und lehnt (back) an seiner Rückseite oder steht mittig.
func _fitted(scene: PackedScene, box: AABB, pos: Vector3, yaw := 0.0, parent: Node3D = self,
		turn := 0.0, fit_height := false, back := false) -> Node3D:
	var key := "%s/%s" % [scene.resource_path, turn]
	var holder := Node3D.new()
	var fit := Node3D.new()
	var model := scene.instantiate() as Node3D
	model.rotation.y = turn
	fit.add_child(model)
	holder.add_child(fit)
	if not meshy_bounds.has(key):
		var bounds := AABB()
		var first := true
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var local := model.transform * _relative(mesh, model)
			var part := local * mesh.get_aabb()
			bounds = part if first else bounds.merge(part)
			first = false
		meshy_bounds[key] = bounds
	var bounds: AABB = meshy_bounds[key]
	var size := box.size / bounds.size
	if fit_height:
		size = Vector3.ONE * size.y
	fit.scale = size
	var anchor := box.get_center()
	var source := bounds.get_center()
	if fit_height:
		anchor.y = box.position.y
		source.y = bounds.position.y
		if back:
			anchor.z = box.position.z
			source.z = bounds.position.z
	fit.position = anchor - source * size
	holder.position = pos
	holder.rotation.y = yaw
	parent.add_child(holder)
	return holder


func _relative(node: Node3D, top: Node3D) -> Transform3D:
	var result := Transform3D.IDENTITY
	while node != top:
		result = node.transform * result
		node = node.get_parent()
	return result


# Ein Wandstück ist 4 m breit, 8 m hoch und von beiden Seiten verkleidet.
func _panel(pos: Vector3, yaw := 0.0, parent: Node3D = self, carved := false) -> Node3D:
	var face := WALL_MASK if carved else WALL
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = yaw
	parent.add_child(holder)
	for side: PackedScene in [face, WALL]:
		var part := _fitted(side, AABB(Vector3(-2, 0, 0), Vector3(4, 8, 0.6)), Vector3.ZERO,
			0.0 if side == face else PI, holder)
		_dim(part)
	return holder


# Der helle Meshy-Kalkstein wird etwas abgedunkelt, damit Laternen und Jadelichter wirken.
func _dim(node: Node3D) -> void:
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
			if material == null:
				continue
			if not stone_finishes.has(material):
				var darker := material.duplicate() as BaseMaterial3D
				darker.albedo_color = material.albedo_color * Color(0.66, 0.64, 0.62)
				stone_finishes[material] = darker
			mesh.set_surface_override_material(surface, stone_finishes[material])


func _pillar(pos: Vector3, yaw := 0.0) -> void:
	_fitted(GUARD, AABB(Vector3(-1, 0, -1), Vector3(2, 7.95, 2)), pos, yaw, self, 0.0, true)


func _jade_mask(pos: Vector3, yaw: float, height := 1.5) -> void:
	_fitted(JADE_MASK, AABB(Vector3(-1, -height / 2, 0), Vector3(2, height, 1)), pos, yaw, self, 0.0, true, true)


func _solid(pos: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.shape = box
	body.add_child(collider)
	add_child(body)
	return body


func _wall(x: float, distance: float, yaw := 0.0, carved := false) -> void:
	var body := _solid(Vector3(x, 4, -distance), Vector3(4, 8, 0.8))
	body.rotation.y = yaw
	_panel(Vector3.DOWN * 4, 0, body, carved)


func _floor(x: float, distance: float, height := 0.0) -> void:
	_model(TILE, Vector3(x, height, -distance))
	_solid(Vector3(x, height - 0.25, -distance), Vector3(4, 0.5, 4))


func _roof(distance: float, width: float, depth: float) -> Node3D:
	var roof := _solid(Vector3(0, 8.25, -distance), Vector3(width, 0.5, depth))
	_model(TILE, Vector3.UP * 0.25, 0, roof).scale = Vector3(width / 4, 1, depth / 4)
	return roof


func _entrance() -> void:
	_floor(0, -2, 3)
	_wall(0, -4)
	_roof(4, 5, 16)
	for side in [-1, 1]:
		for d in [-2, 2, 6, 10]:
			_wall(side * 2.4, d, PI / 2)
	for step in 12:
		_model(TILE, Vector3(0, 3 - step * 0.25, -step - 0.5)).scale.z = 0.25
	# Durchgehende Rampe unter den Stufen für flüssiges Laufen in beide Richtungen.
	var ramp := _solid(Vector3(0, 1.4, -6), Vector3(4, 0.5, sqrt(153.0)))
	ramp.rotation.x = -atan(0.25)
	light(Vector3(0, 5, 0), GOLD, 8, 3)
	light(Vector3(0, 3, -9), JADE, 7, 2)


func _embers(pos: Vector3, width: float, depth: float) -> void:
	var dust := GPUParticles3D.new()
	dust.position = pos
	dust.amount = int(width * depth * 0.8)
	dust.lifetime = 9
	dust.preprocess = 9
	dust.visibility_aabb = AABB(Vector3(-width, -1, -depth/2), Vector3(width*2, 10, depth))
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = Vector3(width - 1, 0.4, depth/2)
	motion.gravity = Vector3.ZERO
	motion.direction = Vector3.UP
	motion.spread = 12
	motion.initial_velocity_min = 0.35
	motion.initial_velocity_max = 0.9
	motion.scale_min = 0.3
	motion.scale_max = 1.0
	dust.process_material = motion
	var spark := QuadMesh.new()
	spark.size = Vector2(0.048, 0.048)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	glow.albedo_color = JADE * 1.6
	spark.material = glow
	dust.draw_pass_1 = spark
	add_child(dust)


func _hall(start: float, index: int) -> Hall:
	var hall := Hall.new()
	hall.start = start
	hall.target = TARGETS[index]
	var count := hall.target.size()
	hall.pit = start + 12
	hall.end = hall.pit + 4 * LANES[index].size() + 12
	var half_width := 12 + 4 * index
	var mid := (start + hall.end) / 2
	hall.roof = _roof(mid, 2 * half_width + 1, hall.end - start)
	_embers(Vector3(0, -6, -mid), half_width, hall.end - hall.pit - 12)
	for side in [-1, 1]:
		for d in range(int(start) + 2, int(hall.end), 4):
			_wall(side * (half_width + 0.4), d, PI / 2, posmod(d / 4, 3) == 0)
		for d in range(int(hall.pit) + 2, int(hall.end) - 12, 4):
			_panel(Vector3(side * (half_width + 0.4), -8, -d), PI / 2)
		for d in range(int(hall.pit) + 4, int(hall.end) - 12, 8):
			var x: float = side * (half_width - 0.15)
			_fitted(SERPENT, AABB(Vector3(-2, -0.9, 0), Vector3(4, 3.6, 3)), Vector3(x, 2.7, -d),
				-side * PI/2, self, 0.0, true, true)
			if d + 4 < hall.end - 12:
				_jade_mask(Vector3(x, 4.4, -d - 4), -side * PI/2)
			light(Vector3(x - side * 3, 2.8, -d), [GOLD, JADE, Color("f38854")][index], 9, 3)
		for edge in [start, hall.end]:
			for x in range(4, half_width + 1, 4):
				_wall(side * x, edge, 0.0, x == 4)
			for tier in 3:
				_model(TILE, Vector3(side * (4.1 - tier * 0.3), 5 + tier * 0.45, -edge)).scale.z = 0.44
		for d in [start + 2, hall.end - 2]:
			_pillar(Vector3(5.8 * side, 0, -d))
			_solid(Vector3(5.8 * side, 4, -d), Vector3(1.35, 8, 1.35))
			light(Vector3(4.7 * side, 3.6, -d + 0.8), GOLD, 8, 4)
	for edge in [start, hall.end]:
		_panel(Vector3(0, 5.85, -edge)).scale.y = 0.28
	# Über dem Sonnentor wacht eine Jademaske.
	_jade_mask(Vector3(0, 7.0, -hall.end + 0.62), 0.0, 1.6)
	for x in range(2 - half_width, half_width, 4):
		for edge in [hall.pit - 0.45, hall.end - 11.55]:
			_panel(Vector3(x, -8.45, -edge))
		for d in [start + 2, start + 6, start + 10, hall.end - 10, hall.end - 6, hall.end - 2]:
			_floor(x, d)
	light(Vector3(0, 5, -hall.pit + 3), GOLD, 9, 3)
	light(Vector3(0, 4, -hall.end + 3), GOLD, 8, 3)
	for row in range(0, LANES[index].size(), 2):
		var x: float = LANES[index][row] * 4
		var z := -hall.pit - 4 * row - 4
		light(Vector3(x, -2.7, z), JADE, 11, 3)
		light(Vector3(x, 5, z), GOLD, 9, 1.8)
	for side in [-1, 1]:
		for d in [hall.pit - 5, hall.end - 7]:
			var x: float = side * (half_width - 3)
			_pillar(Vector3(x, 0, -d), -side * PI/2)
			_solid(Vector3(x, 4, -d), Vector3(1.5, 8, 1.5))
			light(Vector3(x - side * 2, 3, -d), JADE, 9, 2.5)
	# Bis die Brücke eingerastet ist, hält eine unsichtbare Wand an der Abgrundkante.
	hall.barrier = _solid(Vector3(0, 4, -hall.pit - 0.2), Vector3(2 * half_width, 8, 0.4))
	hall.gate = _solid(Vector3(0, 3, -hall.end), Vector3(4, 6, 0.7))
	_fitted(GATE, AABB(Vector3(-2, 0, -0.35), Vector3(4, 6, 0.9)), Vector3.DOWN * 3, 0, hall.gate)
	for i in count:
		var x := (i - (count - 1) * 0.5) * 3.2
		if count % 2 == 1:
			x += 1.6
		var pos := Vector3(x, 0, -hall.pit + 3)
		_model(LEVER_BASE, pos)
		if absf(x) > 4:
			light(pos + Vector3(0, 3.4, 1.2), GOLD, 5.5, 2.2)
		var lever := _model(LEVER_ARM, pos + Vector3.UP * 0.8)
		lever.rotation = TILTS[0] * TILT
		hall.levers.append(lever)
		_solid(pos + Vector3.UP * 0.4, Vector3(1.1, 0.8, 1.1))
		var sign_label := label_at(pos + Vector3(0, 1.65, -2.05), "")
		sign_label.visibility_range_end = 0
		sign_label.pixel_size = 0.012
		sign_label.font_size = 64
		sign_label.no_depth_test = true
		sign_label.hide()
		hall.signs.append(sign_label)
		hall.turns.append(0)
	_bridge(hall, index)
	for i in count:
		_sign(hall, i)
	return hall


func _corridor(start: float, index: int) -> void:
	_roof(start + 6, 5, 12)
	for d in [2, 6, 10]:
		_floor(0, start + d)
		_wall(-2.4, start + d, PI / 2)
		if index != 0 or d != 6:
			_wall(2.4, start + d, PI / 2)
	light(Vector3(0, 3.5, -start - 6), GOLD, 8, 3)
	if index == 2:
		_wall(0, start + 12)


func _secret_room() -> void:
	secret = _solid(Vector3(2.4, 4, -secret_depth), Vector3(0.8, 8, 4))
	_panel(Vector3.DOWN * 4, PI / 2, secret)
	_model(DIAL, Vector3(0.54, -2.6, 0), 0, secret).rotation.z = PI / 2
	light(Vector3(1.5, 1.6, -secret_depth), JADE, 3, 1.5)
	for x in [4, 8]:
		_floor(x, secret_depth)
		_wall(x, secret_depth - 2)
		_wall(x, secret_depth + 2)
	_wall(10, secret_depth, PI / 2)
	_model(TILE, Vector3(6, 8, -secret_depth)).scale.x = 2
	prop("ruins/ruin_pedestal", Vector3(8, 0, -secret_depth), 0.9)
	treasure = prop("level3/jewel_v2", Vector3(8, 1, -secret_depth), 0.7)
	light(Vector3(7, 2.6, -secret_depth), GOLD, 6, 4)


# Jede Zeile des Wegs ist vier Meter tief. Ein Spurwechsel benötigt zwei Winkel.
func _bridge(hall: Hall, index: int) -> void:
	var lane := 0
	var straight := [DISC, SPAN, KITE]
	for row: int in LANES[index].size():
		var next: int = LANES[index][row]
		var depth := hall.pit + 2 + 4 * row
		var group := row >> 1
		if next == lane:
			_piece(hall, group, straight[(row + index) % 3], lane, depth, 0)
		else:
			var right := next > lane
			_piece(hall, group, ELBOW, lane, depth, 0.0 if right else -PI/2)
			_piece(hall, group, ELBOW, next, depth, PI if right else PI/2)
		lane = next


func _piece(hall: Hall, group: int, asset: PackedScene, lane: int, depth: float, yaw: float) -> void:
	var piece := Piece.new()
	piece.group = group
	piece.yaw = yaw
	piece.model = _model(asset, Vector3(lane * 4, 0, -depth))
	# Nur die ebene Deckfläche aus Blender zählt. Aussparungen bleiben offen.
	for mesh: MeshInstance3D in piece.model.find_children("*", "MeshInstance3D", true, false):
		var local := piece.model.global_transform.affine_inverse() * mesh.global_transform
		var faces := local * mesh.mesh.get_faces()
		for j in range(0, faces.size(), 3):
			if absf(faces[j].y) < 0.001 and absf(faces[j+1].y) < 0.001 and absf(faces[j+2].y) < 0.001:
				piece.deck.append_array(faces.slice(j, j+3))
	assert(not piece.deck.is_empty(), "Plattform ohne Deckfläche")
	hall.pieces.append(piece)
	_align(hall, piece)


func _align(hall: Hall, piece: Piece, motion: Tween = null) -> void:
	var i := piece.group
	var error := posmod(hall.turns[i] - hall.target[i], 4)
	var height := -0.75 * mini(error, 4 - error)
	if motion == null:
		piece.model.position.y = height
		piece.model.rotation.y = piece.yaw - error * PI/2
	else:
		motion.tween_property(piece.model, "rotation:y", -PI/2, 0.65).as_relative()
		motion.tween_property(piece.model, "position:y", height, 0.65)


func _enable_bridge(hall: Hall) -> void:
	var body := StaticBody3D.new()
	body.name = "Steinbruecke"
	add_child(body)
	for piece in hall.pieces:
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(piece.deck)
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.transform = piece.model.transform
		body.add_child(collision)


# Ab der zweiten Halle nimmt jeder Hebel seinen rechten Nachbarn mit; der letzte bewegt nur sich.
func _linked(hall: Hall, i: int) -> int:
	var count := hall.levers.size()
	return i + 1 if count > 3 and i < count - 1 else -1


func _sign(hall: Hall, i: int) -> void:
	var other := _linked(hall, i)
	var link := "+%d" % (other + 1) if other >= 0 else ""
	hall.signs[i].text = "%d%s\n%s / %s" % [i + 1, link, ARROWS[hall.turns[i]], ARROWS[hall.target[i]]]
	hall.signs[i].modulate = JADE if hall.turns[i] == hall.target[i] else GOLD


func _pull_lever(hall: Hall, index: int) -> void:
	if hall.moving or hall.solved:
		return
	hall.moving = true
	sound(hall.levers[index].position, STONE)
	var affected := [index]
	var other := _linked(hall, index)
	if other >= 0:
		affected.append(other)
	var motion := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	for i: int in affected:
		hall.turns[i] = (hall.turns[i] + 1) % 4
		# Erst aus der Rastung in die Mitte, dann durch die nächste Nut.
		var tilt: Vector3 = TILTS[hall.turns[i]] * TILT
		motion.tween_property(hall.levers[i], "rotation", Vector3.ZERO, 0.19)
		motion.tween_property(hall.levers[i], "rotation", tilt, 0.24).from(Vector3.ZERO).set_delay(0.19)
		_sign(hall, i)
	for piece in hall.pieces:
		if piece.group in affected:
			_align(hall, piece, motion)
	await motion.finished
	hall.moving = false
	if hall.turns != hall.target:
		return
	hall.solved = true
	hall.solved_at = _now()
	hall.barrier.queue_free()
	for sign_label in hall.signs:
		sign_label.hide()
	# Erst die vollständig eingerastete Brücke trägt. Das Tor sperrt auch weite Sprünge.
	_enable_bridge(hall)
	create_tween().tween_property(hall.gate, "position:y", 9.0, 1.3)
	sound(hall.levers[index].position, CHIME)
	GameState.flash_event("Die Brücke trägt. Folge den Jadepunkten.", 3)
	if halls.all(func(room: Hall) -> bool: return room.solved):
		GameState.set_flag("inside_temple_open")


# Spielzeit statt Wanduhr, damit Pausen und Tests mit fester Bildrate gleich ablaufen.
func _now() -> float:
	return clock


func _near_lever(hall: Hall) -> int:
	var nearest := -1
	var radius := 1.85
	for i in hall.levers.size():
		var distance := player.position.distance_to(hall.levers[i].position - Vector3.UP * 0.8)
		if distance < radius:
			nearest = i
			radius = distance
	return nearest


func _interact_label() -> String:
	var key := GameState.action_label("interact")
	return key + " kurz" if GameState.using_gamepad else key


func _near_secret() -> bool:
	return secret.position.y == 4 and player.position.distance_to(Vector3(2, 0, -secret_depth)) < 1.85


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or GameState.ui_just_closed() or not player.is_physics_processing():
		return
	if _near_secret():
		get_viewport().set_input_as_handled()
		sound(secret.position, STONE)
		create_tween().tween_property(secret, "position:y", 10.0, 1.2)
		return
	for hall in halls:
		var i := _near_lever(hall)
		if i >= 0 and not hall.solved:
			get_viewport().set_input_as_handled()
			_pull_lever(hall, i)
			return


func _physics_process(delta: float) -> void:
	clock += delta
	if not player.is_physics_processing():
		return
	var depth := -player.position.z
	if player.position.y < -3.5:
		player.position = safe_spot
		player.velocity = Vector3.ZERO
		player.set("air_momentum", Vector3.ZERO)
		_set_view(null)
		player.reset_physics_interpolation()
		GameState.flash_event("Folge den Jadepunkten über die Brücke.", 2)
		return
	action_hint.text = ""
	prompt.text = ""
	if _near_secret():
		prompt.position = Vector3(1.3, 2.45, -secret_depth)
		prompt.text = "%s  Stein drücken" % _interact_label()
	if treasure.visible and player.position.distance_to(Vector3(8, 0, -secret_depth)) < 1.6:
		treasure.hide()
		GameState.add_coin(15)
		sound(player.position, CHIME)
		GameState.flash_event("Geheimkammer entdeckt!  +15 Münzen", 3)
	var current: Hall
	for index in halls.size():
		var hall := halls[index]
		if depth < hall.start or depth > hall.end:
			continue
		var margin := 2.0 if active_hall == hall else 3.0
		# Nach dem Lösen zeigt die Vogelperspektive noch kurz die Brücke, dann führt die normale Kamera hinüber.
		var overview := not hall.solved or _now() - hall.solved_at < 1.6
		if overview and depth >= hall.start + margin and depth <= hall.end - margin:
			current = hall
		if not hall.solved and depth > hall.pit - 1.2 and _now() - barrier_hint_at > 4.0:
			barrier_hint_at = _now()
			GameState.flash_event("Die Brücke ist noch nicht ausgerichtet. Stelle zuerst alle Hebel aufs Ziel.", 3)
		var spawn := Vector3(0, 0.15, -hall.start - 2)
		if safe_spot != spawn:
			safe_spot = spawn
			var hint: String = ["Links steht die Hebelstellung, rechts das Ziel.",
				"+ zeigt, welcher Hebel mitgeht.",
				"Jeder Hebel nimmt den rechten mit. Fang links an."][index]
			GameState.flash_message("%s  ·  %s" % [TITLES[index], hint], 4)
		var i := _near_lever(hall)
		for j in hall.signs.size():
			hall.signs[j].outline_modulate = Color("ac5616") if i == j else Color.BLACK
		if current and not hall.solved and i < 0 and GameState.using_gamepad:
			action_hint.text = "Linker Stick   Zum Hebel gehen"
		if i >= 0 and not hall.solved:
			action_hint.text = "%s   Hebel %d umlegen" % [_interact_label(), i + 1]
		break
	_set_view(current)
