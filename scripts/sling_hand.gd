extends Node3D
## Die Schleuder in der Hand des Spielers (gesteuert von scripts/sling.gd).
##
## Beim Zielen hält Jakulo die Schleuder (assets/props/scout_sling.glb) in der rechten Faust mit
## ausgestrecktem Arm zum Ziel. Die linke Hand greift das Lederstück mit dem Stein und zieht das
## Gummiband bis an die Wange (Meshy "Archery Shot 1", gespiegelt: scripts/sling_pose.gd).
## Beim Loslassen schnellt das Lederstück nach vorn durch die Gabel, der Stein fliegt, die Arme
## sinken wieder. Außerhalb des Zielens ist die Schleuder nicht zu sehen; andere Gegenstände
## (Fackel, Schild) legt der Spieler solange weg, die Hände sind nur für die Schleuder da.
##
## Hängt als Kind am Skelett des Spielers. Die Bänder und das Lederstück liegen in Weltkoordinaten
## (top_level), damit sie zwischen Gabel und linker Hand gespannt werden können.

const MODEL := preload("res://assets/props/scout_sling.glb")
const POSE := preload("res://scripts/sling_pose.gd")
const GRIP := preload("res://scripts/hand_grip.gd")
const DRAW_ANIM := "res://assets/character/anims/sling_draw.res"

## Ausschnitt der Animation: ab DRAW_FROM greift die linke Hand an die Gabel, bei DRAW_TO ist
## das Band ganz gezogen. Zum Ende hin bremst die Zughand ab.
const DRAW_FROM := 0.43
const DRAW_TO := 1.03
const DRAW_TIME := 0.54
const RAISE_TIME := 0.19
const LOWER_TIME := 0.32     ## s, bis die Arme nach dem Schuss wieder unten sind
const LOWER_DELAY := 0.08    ## s, so lange bleibt der Arm nach dem Schuss noch oben
const SIZE := 1.12
const GRIP_HEIGHT := 0.105   ## m, Griffstelle über dem unteren Ende der Schleuder
## Am Modell (m): innere Enden der Gabel, an denen das Band hängt, und die Ruhelage des Leders.
const TIP_L := Vector3(-0.083, 0.274, 0.0)
const TIP_R := Vector3(0.083, 0.274, 0.0)
const POUCH_REST := Vector3(0.0, 0.226, 0.0)

var drawn := 0.0       ## 0 = Band locker, 1 = ganz gezogen
var active := false    ## Haltung (auch noch beim Absenken nach dem Schuss)

var _player: CharacterBody3D
var _skeleton: Skeleton3D
var _pose: SkeletonModifier3D
var _right_fist: SkeletonModifier3D
var _left_pinch: SkeletonModifier3D
var _attachment: BoneAttachment3D
var _model: Node3D
var _bands: Array[MeshInstance3D] = []
var _pouch: MeshInstance3D
var _stone: MeshInstance3D
var _phase := ""       ## "", "draw", "release"
var _t := 0.0
var _weight := 0.0
var _yaw_offset := Vector2.ZERO   ## x: nur Oberkörper, y: mit Beinen
var _pouch_pos := Vector3.ZERO
var _pouch_vel := Vector3.ZERO
var _band_delta := 0.0
var _pinch: Array[BoneAttachment3D] = []   ## Daumen- und Zeigefingerspitze links


func setup(player: CharacterBody3D, sk: Skeleton3D) -> void:
	_player = player
	_skeleton = sk
	name = "Schleuder"
	_pose = POSE.new()
	_pose.name = "SchleuderHaltung"
	sk.add_child(_pose)
	_pose.setup(sk, load(DRAW_ANIM) as Animation)
	_right_fist = GRIP.new()
	_right_fist.name = "SchleuderFaust"
	_right_fist.only_hand = 1
	_right_fist.curl_degrees = Vector3(66, 78, 52)
	_right_fist.active = false
	sk.add_child(_right_fist)
	_left_pinch = GRIP.new()
	_left_pinch.name = "SchleuderZug"
	_left_pinch.only_hand = 0
	_left_pinch.curl_degrees = Vector3(30, 55, 35)
	_left_pinch.thumb_degrees = -18.0
	_left_pinch.active = false
	sk.add_child(_left_pinch)
	# Die Griffstelle der linken Hand über BoneAttachments: Die lesen die Knochen nach allen
	# Modifiern (get_bone_global_pose liefert außerhalb der Modifier die Pose ohne sie).
	for bone_name in ["mixamorig_LeftHandThumb3", "mixamorig_LeftHandIndex2"]:
		if sk.find_bone(bone_name) < 0:
			continue
		var at := BoneAttachment3D.new()
		at.bone_name = bone_name
		sk.add_child(at)
		_pinch.append(at)
	# Richtung des gestreckten Arms in der gezogenen Haltung: so weit muss sich die Figur
	# drehen, damit der Arm (nicht die Brust) zum Ziel zeigt.
	for i in 2:
		var dir: Vector3 = _pose.arm_direction(sk, DRAW_TO, i == 1)
		_yaw_offset[i] = atan2(dir.x, dir.z)

	_attachment = BoneAttachment3D.new()
	_attachment.name = "SchleuderHand"
	_attachment.bone_name = "mixamorig_RightHand"
	sk.add_child(_attachment)
	_model = _stripped_model()
	_attachment.add_child(_model)
	# Wie die Fackel (scripts/carried_prop.gd): Die X-Achse des Handknochens läuft am Griff entlang.
	var hand := Basis(Vector3.DOWN, Vector3.BACK, Vector3.DOWN.cross(Vector3.BACK))
	_model.basis = hand.inverse().scaled(Vector3.ONE * SIZE)
	_model.position = Vector3(0, 0.098, 0.033) - _model.basis.y * GRIP_HEIGHT

	var band_mat := StandardMaterial3D.new()
	band_mat.albedo_color = Color(0.62, 0.37, 0.15)
	band_mat.roughness = 0.7
	for i in 2:
		var band := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.007
		cyl.bottom_radius = 0.005
		cyl.height = 1.0
		cyl.radial_segments = 6
		cyl.rings = 1
		cyl.material = band_mat
		band.mesh = cyl
		band.top_level = true
		add_child(band)
		_bands.append(band)
	_pouch = MeshInstance3D.new()
	var leather := SphereMesh.new()
	leather.radius = 0.5
	leather.height = 1.0
	leather.radial_segments = 12
	leather.rings = 6
	var pouch_mat := StandardMaterial3D.new()
	pouch_mat.albedo_color = Color(0.3, 0.19, 0.12)
	pouch_mat.roughness = 0.85
	leather.material = pouch_mat
	_pouch.mesh = leather
	_pouch.top_level = true
	add_child(_pouch)
	_stone = MeshInstance3D.new()
	var pebble := SphereMesh.new()
	pebble.radius = 0.027
	pebble.height = 0.054
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.35, 0.33, 0.3)
	pebble.material = stone_mat
	_stone.mesh = pebble
	_stone.top_level = true
	add_child(_stone)
	_show(false)
	sk.skeleton_updated.connect(_on_skeleton_updated)


## Die Schleuder hat ein eigenes Band mit Lederstück. Das Modell bringt ein lockeres Band mit,
## das hier weggeschnitten wird: Vom Leder (Fläche "Leder") bleibt nur die Wicklung am Griff.
func _stripped_model() -> Node3D:
	var root := MODEL.instantiate() as Node3D
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var src := (mi as MeshInstance3D).mesh
		var out := ArrayMesh.new()
		for s in src.get_surface_count():
			var arrays := src.surface_get_arrays(s)
			var mat := src.surface_get_material(s)
			if mat and mat.resource_name == "Leder":
				arrays = _grip_only(arrays)
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			out.surface_set_material(out.get_surface_count() - 1, mat)
		(mi as MeshInstance3D).mesh = out
	return root


func _grip_only(arrays: Array) -> Array:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if indices.is_empty():
		return arrays
	var kept := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		var keep := true
		for k in 3:
			var v := verts[indices[i + k]]
			if absf(v.x) > 0.035 or v.y > 0.215:
				keep = false
		if keep:
			kept.append_array([indices[i], indices[i + 1], indices[i + 2]])
	arrays[Mesh.ARRAY_INDEX] = kept
	return arrays


func start_draw() -> void:
	if _phase != "draw":
		_phase = "draw"
		_t = 0.0
		_pouch_vel = Vector3.ZERO


## Lässt das Band los. Gibt zurück, wo der Stein die Schleuder verlässt (Gabelmitte).
func release() -> Vector3:
	_phase = "release"
	_t = 0.0
	_stone.visible = false
	# Das gespannte Band schnellt nach vorn, durch die Gabel hindurch
	var rest := _model.global_transform * POUCH_REST
	_pouch_vel = (rest - _pouch_pos) * 38.0 * drawn
	drawn = 0.0
	return _model.global_transform * Vector3(0.0, 0.27, 0.0)


func cancel() -> void:
	if _phase == "draw":
		_phase = "release"
		_t = 0.0


## Jedes Bild aus Sling._process. `aim` ist die Zielrichtung (Welt), Länge 1.
func update(delta: float, aim: Vector3) -> void:
	var blocked: bool = (not _player.is_on_floor() or _player.current_vine != null
			or not _player.action_anim.is_empty())
	if blocked and _phase != "":
		_phase = "release"
	_t += delta
	match _phase:
		"draw":
			_weight = minf(1.0, _weight + delta / RAISE_TIME)
			drawn = smoothstep(0.0, DRAW_TIME, _t)
			_pose.time = lerpf(DRAW_FROM, DRAW_TO, drawn)
		"release":
			if _t > LOWER_DELAY:
				_weight = maxf(0.0, _weight - delta / LOWER_TIME)
			drawn = 0.0
			if _weight <= 0.0:
				_phase = ""
		_:
			_weight = 0.0
	active = _weight > 0.0
	var w := _weight * _weight * (3.0 - 2.0 * _weight)
	_pose.weight = w
	_pose.active = active
	_show(active)
	if not active:
		return

	# Figur so drehen, dass der gestreckte Arm zum Ziel zeigt
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	var stand := clampf(1.0 - speed / 1.5, 0.0, 1.0)
	_pose.stand = stand
	var flat := Vector3(aim.x, 0.0, aim.z)
	if flat.length_squared() > 0.01:
		flat = flat.normalized()
		var visuals := _player.visuals as Node3D
		var offset := lerpf(_yaw_offset.x, _yaw_offset.y, stand)
		var yaw := atan2(flat.x, flat.z) - offset
		visuals.global_rotation.y = lerp_angle(visuals.global_rotation.y, yaw, minf(1.0, 0.35 + w))
		_pose.lateral = flat.cross(Vector3.UP).normalized()
		# Die Bogenanimation hält die Faust unter Schulterhöhe. Die Gabel auf Zielhöhe heben.
		var follow_through := 0.0
		if _phase == "release":
			follow_through = 0.055 * sin(_t * 29.0) * exp(-10.0 * _t)
		_pose.pitch = clampf(asin(clampf(aim.y, -1.0, 1.0)) + 0.14 + follow_through, -0.7, 0.8)
		# Die rechte Faust hält die Schleuder aufrecht, die Gabel quer zum Ziel
		var up := (Vector3.UP - aim * aim.dot(Vector3.UP)).normalized()
		var side := aim.cross(up).normalized()
		var frame := Basis(-side, up, aim).orthonormalized()
		# Fürs Auge etwas schräg (Gabel kippt zur Daumenseite)
		frame = Basis(aim, -0.18) * frame
		_right_fist.set_hand_basis(1, Basis(-frame.y, frame.z, -frame.x))
	_right_fist.influence = w
	_left_pinch.influence = w * (0.4 + 0.6 * drawn)
	_band_delta += delta


## Nach Animation und Modifiern (und nach den BoneAttachments): Band und Leder an Gabel und
## linke Hand dieses Bildes hängen, sonst hinkt das Band beim schnellen Ziehen ein Bild nach.
func _on_skeleton_updated() -> void:
	if active and _band_delta > 0.0:
		_update_band(_band_delta)
		_band_delta = 0.0


func _show(on: bool) -> void:
	_model.visible = on
	_right_fist.active = on
	_left_pinch.active = on
	for band in _bands:
		band.visible = on
	_pouch.visible = on
	_stone.visible = on and _phase == "draw"


func _update_band(delta: float) -> void:
	var xf := _model.global_transform
	var rest := xf * POUCH_REST
	if _phase == "draw":
		var pinch := _pinch_point()
		# Erst greift die Hand das Leder an der Gabel, dann zieht sie es zurück
		var grab := smoothstep(0.2, 0.55, drawn)
		_pouch_pos = rest.lerp(pinch, grab)
	else:
		# Analytisch gedämpfte Feder: auch bei niedriger Bildrate kein Überschlagen.
		var displacement := _pouch_pos - rest
		var sine := sin(35.0 * delta) / 35.0
		var cosine := cos(35.0 * delta)
		var decay := exp(-24.0 * delta)
		_pouch_pos = rest + decay * (displacement * cosine + (_pouch_vel + 24.0 * displacement) * sine)
		_pouch_vel = decay * (_pouch_vel * cosine - (1849.0 * displacement + 24.0 * _pouch_vel) * sine)
	var forward := xf.basis.z.normalized()
	var up := xf.basis.y.normalized()
	var across := xf.basis.x.normalized()
	for i in 2:
		var tip: Vector3 = xf * (TIP_L if i == 0 else TIP_R)
		var end := _pouch_pos + across * (0.018 if i == 1 else -0.018)
		_stretch(_bands[i], tip, end)
	var pull := (_pouch_pos - rest)
	var facing := (-pull).normalized() if pull.length() > 0.02 else forward
	var right := up.cross(facing).normalized()
	if right.length_squared() < 0.5:
		right = across
	var basis := Basis(right, facing.cross(right).normalized(), facing)
	_pouch.global_transform = Transform3D(basis.scaled(Vector3(0.05, 0.034, 0.016)), _pouch_pos)
	_stone.global_position = _pouch_pos + facing * 0.012


func _pinch_point() -> Vector3:
	if _pinch.is_empty():
		return _model.global_transform * POUCH_REST
	var sum := Vector3.ZERO
	for at in _pinch:
		sum += at.global_position
	return sum / _pinch.size()


func _stretch(band: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	var dir := to - from
	var length := maxf(dir.length(), 0.001)
	var y := dir / length
	var x := y.cross(Vector3.UP)
	if x.length_squared() < 0.01:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	var z := x.cross(y).normalized()
	band.global_transform = Transform3D(Basis(x, y * length, z), (from + to) * 0.5)


func _exit_tree() -> void:
	for node in [_pose, _right_fist, _left_pinch, _attachment] + _pinch:
		if is_instance_valid(node) and not node.is_queued_for_deletion():
			node.queue_free()
