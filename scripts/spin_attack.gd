extends Node3D
## Pickel-Wirbel (beim Schamanen gekauft, Item GameState.SPIN_ITEM). Hängt als Kind am Spieler.
## Pickel-Taste am Boden mindestens HOLD_TIME halten und loslassen: Der Spieler dreht sich in
## SPIN_TIME einmal um sich selbst, beide Arme mit Pickeln ausgestreckt, und trifft alles im
## Umkreis von RADIUS: Knoten der Gruppe "spin_target" (spin_hit(von)) und rissige Eisplatten
## ("breakable_ice", hit()). Danach COOLDOWN Pause. Ein kurzer Druck bleibt, was er war
## (Kletterzug an der Wand, Schlag auf eine Eisplatte); an der Wand gibt es keinen Wirbel.

##
## Der Körper spielt dabei die Meshy-Animation "Axe Spin Attack" (Zustand "AxeSpin" aus
## combat_moves.gd): Die Drehung steckt in der Hüfte, die Arme folgen ihr. Fehlt sie, dreht sich
## wie früher die ganze Figur.

signal spun

const HOLD_TIME := 0.4
const SPIN_TIME := 0.7
const COOLDOWN := 1.5
const RADIUS := 1.6
const HIT_TIMES := [0.12, 0.35, 0.58]   # Prüfzeitpunkte während der Drehung
const AXE_GLB := "res://assets/props/ice_axe.glb"
const AXE_FALLBACK := preload("res://scenes/props/ice_axe.tscn")
const AXE_SCALE := 0.368
const AXE_SHAFT := Vector3(-0.455, 0.89, 0.0)   # wie ice_wall.gd
const AXE_PICK := Vector3(-0.855, -0.518, 0.0)
const AXE_GRIP := Vector3(0.45, -0.42, 0.0)
const WHOOSH := preload("res://assets/music/sounds/stone_whoosh.wav")
const ARM_OUT := 0.62      # Hand seitlich der Körpermitte (m)
const ARM_HIGH := 1.28

var spinning := false
var _held := 0.0
var _armed := false
var _cool := 0.0
var _t := 0.0
var _start_yaw := 0.0
var _hit_index := 0
var _hit_done: Array = []
var _axes: Array[Node3D] = []
var _sound: AudioStreamPlayer3D
var _body := false       # die Animation dreht den Körper
var _skeleton: Skeleton3D
var _hips := -1
@onready var _player := get_parent() as CharacterBody3D


func _ready() -> void:
	process_priority = 90   # nach dem Spieler: die Drehung überschreibt seine Blickrichtung
	_sound = AudioStreamPlayer3D.new()
	_sound.stream = WHOOSH
	_sound.unit_size = 6.0
	add_child(_sound)


func can_spin() -> bool:
	return GameState.has_item(GameState.SPIN_ITEM) and GameState.has_item("ice_axe")


func _physics_process(delta: float) -> void:
	_cool = maxf(0.0, _cool - delta)
	if spinning:
		_advance(delta)
		return
	if not can_spin() or _climbing():
		_held = 0.0
		_armed = false
		return
	# Controller: Viereck lang halten (pad_buttons.gd) = sofort wirbeln
	if Input.is_action_just_pressed("spin"):
		start_spin()
		_held = 0.0
		_armed = false
		return
	if Input.is_action_pressed("ice_axe"):
		_held += delta
		if _held >= HOLD_TIME and not _armed:
			_armed = true
			GameState.flash_message("Loslassen: Wirbel!", 0.6)
	else:
		if _armed:
			start_spin()
		_held = 0.0
		_armed = false


## Startet den Wirbel (Tests rufen das direkt). false, wenn er gerade nicht geht.
func start_spin() -> bool:
	var roll := _player.get_node_or_null("Rolle")
	if roll and roll.rolling:
		return false
	if spinning or _cool > 0.0 or not can_spin() or _climbing():
		return false
	if not _player.is_on_floor() and _player.is_physics_processing():
		return false
	spinning = true
	_t = 0.0
	_hit_index = 0
	_hit_done = []
	_start_yaw = _player.visuals.global_rotation.y
	_start_body()
	_show_axes(true)
	if _player.has_method("blend_arm_ik") and _player.arm_ik:
		_pose_arms()
		_player.blend_arm_ik(true, true)
	_sound.pitch_scale = 0.8
	_sound.play()
	_snow_ring()
	return true


func _advance(delta: float) -> void:
	_t += delta
	while _hit_index < HIT_TIMES.size() and _t >= HIT_TIMES[_hit_index]:
		_hit_index += 1
		_strike()
	if _t >= SPIN_TIME:
		spinning = false
		_cool = COOLDOWN
		if _player.get("action_anim") == "AxeSpin":
			_player.set("action_anim", "")
		_show_axes(false)
		if _player.arm_ik:
			_player.blend_arm_ik(false)
		_player.visuals.global_rotation.y = _start_yaw
		spun.emit()


func _process(_delta: float) -> void:
	if not spinning:
		return
	var k := clampf(_t / SPIN_TIME, 0.0, 1.0)
	# schnell an, am Ende abbremsen
	var turn := 0.0 if _body else TAU * (1.0 - pow(1.0 - k, 2.2))
	_player.visuals.global_rotation.y = _start_yaw + turn
	_pose_arms()
	_pose_axes(k)


func _start_body() -> void:
	var moves := _player.get_node_or_null("Kampf")
	_body = moves != null and moves.has_state("AxeSpin") and _player.is_physics_processing()
	if not _body:
		return
	if _skeleton == null:
		_skeleton = _player.visuals.find_children("*", "Skeleton3D", true, false)[0]
		_hips = _skeleton.find_bone("mixamorig_Hips")
	_player.set("action_anim", "AxeSpin")
	_player.playback.travel("AxeSpin", true)


## Rahmen für Arme und Pickel: Fußpunkt der Figur, Blick mit der Hüfte mitgedreht.
func _frame() -> Transform3D:
	var xf: Transform3D = _player.visuals.global_transform.orthonormalized()
	if _body:
		var turned := _skeleton.get_bone_global_pose(_hips).basis * _skeleton.get_bone_global_rest(_hips).basis.inverse()
		var ahead := (_skeleton.global_basis * turned * _skeleton.global_basis.inverse()) * xf.basis.z
		if Vector2(ahead.x, ahead.z).length() > 0.05:
			xf.basis = Basis(Vector3.UP, atan2(ahead.x, ahead.z))
	return xf


## Arme waagrecht zur Seite, Ellbogen leicht nach hinten.
func _pose_arms() -> void:
	var xf := _frame()
	for i in 2:
		var side := 1.0 if i == 0 else -1.0   # 0 = linke Hand: liegt bei +x (Blick +z)
		_player.hand_targets[i].global_position = xf * Vector3(side * ARM_OUT, ARM_HIGH, 0.08)
		_player.elbow_poles[i].global_position = xf * Vector3(side * 0.35, ARM_HIGH - 0.4, -0.5)


## Pickel in den Händen: Stiel zeigt nach außen und etwas hoch, die Haue nach vorn in
## Drehrichtung, wie beim Ausholen.
func _pose_axes(_k: float) -> void:
	var xf := _frame()
	var u := AXE_SHAFT.normalized()
	var v := (AXE_PICK - u * AXE_PICK.dot(u)).normalized()
	var local := Basis(u, v, u.cross(v))
	for i in 2:
		if not is_instance_valid(_axes[i]):
			continue
		var side := 1.0 if i == 0 else -1.0
		var out := (xf.basis * Vector3(side, 0.35, 0.0)).normalized()
		# Drehung gegen den Uhrzeigersinn von oben (yaw wächst): vorn liegt +z für die
		# linke, -z für die rechte Seite
		var lead := (xf.basis * Vector3(0, 0, side)).normalized()
		lead = (lead - out * lead.dot(out)).normalized()
		var world := Basis(out, lead, out.cross(lead))
		var b := (world * local.inverse()).orthonormalized().scaled(Vector3.ONE * AXE_SCALE)
		var hand := xf * Vector3(side * ARM_OUT, ARM_HIGH, 0.08)
		_axes[i].global_transform = Transform3D(b, hand - b * AXE_GRIP)


func _strike() -> void:
	var center := _player.global_position
	for group in ["spin_target", "breakable_ice"]:
		for node in get_tree().get_nodes_in_group(group):
			if node in _hit_done or not (node is Node3D):
				continue
			var flat := (node as Node3D).global_position - center
			flat.y = 0.0
			var reach := RADIUS + float(node.get("spin_reach") if node.get("spin_reach") != null else 0.0)
			if flat.length() > reach or absf((node as Node3D).global_position.y - center.y) > 2.5:
				continue
			_hit_done.append(node)
			if node.has_method("spin_hit"):
				node.spin_hit(center)
			elif node.has_method("hit"):
				node.hit()


func _climbing() -> bool:
	for wall in get_tree().get_nodes_in_group("ice_wall"):
		if wall.get("is_climbing"):
			return true
	return false


func _show_axes(on: bool) -> void:
	if _axes.is_empty():
		for i in 2:
			var holder := Node3D.new()
			holder.name = "WirbelPickel%d" % i
			holder.top_level = true
			var prop = load("res://scripts/prop_mesh.gd")
			var model: Node3D
			if prop.is_real_glb(AXE_GLB):
				model = (load(AXE_GLB) as PackedScene).instantiate() as Node3D
			else:
				model = AXE_FALLBACK.instantiate() as Node3D
				model.basis = Basis(Vector3.BACK, deg_to_rad(27.0))
			holder.add_child(model)
			add_child(holder)
			_axes.append(holder)
	for axe in _axes:
		axe.visible = on
	if on:
		_pose_axes(0.0)


func _snow_ring() -> void:
	var particles := CPUParticles3D.new()
	particles.one_shot = true
	particles.amount = 40
	particles.lifetime = 0.7
	particles.explosiveness = 0.6
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	particles.emission_ring_axis = Vector3.UP
	particles.emission_ring_radius = RADIUS * 0.7
	particles.emission_ring_inner_radius = RADIUS * 0.5
	particles.emission_ring_height = 0.1
	particles.direction = Vector3.UP
	particles.spread = 80.0
	particles.initial_velocity_min = 1.0
	particles.initial_velocity_max = 2.5
	particles.gravity = Vector3(0, -6.0, 0)
	var mesh := SphereMesh.new()
	mesh.radius = 0.05
	mesh.height = 0.1
	mesh.radial_segments = 6
	mesh.rings = 3
	var mat := StandardMaterial3D.new()
	# Im Schnee von Level 6 Flocken, auf Stein Staub
	var level: int = GameState.current_level_index()
	var snow: bool = level < 0 or GameState.LEVELS[level].id == "level_6"
	mat.albedo_color = Color(0.92, 0.96, 1.0) if snow else Color(0.62, 0.52, 0.4)
	mesh.material = mat
	particles.mesh = mesh
	particles.top_level = true
	add_child(particles)
	particles.global_position = _player.global_position + Vector3(0, 0.6, 0)
	particles.emitting = true
	get_tree().create_timer(1.2).timeout.connect(particles.queue_free)
