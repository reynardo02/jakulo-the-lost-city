extends Node3D
## Level 5, Paul 22.12.: Der Kapitän will den Spieler vor dem Verräter warnen, aber bevor er
## den Namen sagen kann, trifft ihn ein Pfeil aus dem Dunkel. Man sieht nur einen Schatten im
## Gang, der sich umdreht und verschwindet.
##
## Die Zeitleiste der Cutscene `KapitaenSzene` ruft die Methoden hier auf:
##   show_shadow()  – der Schatten steht im Gang, den Bogen erhoben
##   shoot()        – Pfeil fliegt vom Schatten zum Kapitän, bleibt stecken, der Kapitän sackt zusammen
##   shadow_leave() – der Schatten dreht sich um, geht in den Gang und löst sich auf
## set_dead() stellt den Endzustand ohne Ablauf her (Überspringen, Neuladen nach einem Tod).
##
## Modelle lassen sich austauschen, ohne den Ablauf anzufassen. Fehlt eine Datei, nimmt der
## Ablauf den Ersatz (ältere Modelle), damit das Level auch ohne den Prolog-Umbau läuft:
## - `arrow_model`: James' rot gefiederter Pfeil (.tscn: Ursprung an der Spitze, Spitze nach -z).
##   Ersatz: assets/traps/dart.glb mit drei roten Federn per Code (`red_feathers`).
## - `shadow_model`: Figur des Schattens, James. Jedes Material wird schwarz; nur der Umriss zählt.
## - `rigged_captain`: geriggter Kapitän. Er sitzt an der Wand (Pose per Code aus den Knochen,
##   `sit_*`), nach dem Treffer sackt er zur Seite. Ohne ihn bleibt das alte, gekippte Modell.

signal arrow_hit

@export var captain: NodePath
@export var shadow_at := Vector3(0.7, 0.0, -14.6)       ## Stand des Schattens im Gang
@export var leave_to := Vector3(1.0, 0.0, -10.0)        ## dorthin geht er weg
@export var hit_offset := Vector3(0.06, 0.18, 0.12)     ## Treffpunkt am Kapitän (lokal am Kapitän-Knoten)
@export var flight_time := 0.32
@export_file("*.glb", "*.tscn") var arrow_model := "res://scenes/props/red_arrow.tscn"
@export var arrow_length := 0.8                          ## m
@export var red_feathers := true                         ## nur beim Ersatzpfeil
@export var feather_color := Color(0.78, 0.06, 0.04)
@export_file("*.glb", "*.tscn") var shadow_model := "res://assets/prolog/james.glb"
@export var shadow_bow := true
@export_file("*.glb", "*.tscn") var rigged_captain := "res://assets/prolog/captain_rigged.glb"
## Sitzhaltung des geriggten Kapitäns (Grad): Rücken an der Wand, Beine ausgestreckt.
@export var sit_back := -22.0
## So weit sitzt er vom Fußpunkt des alten Modells zur Wand hin (m).
@export var sit_wall_gap := 0.6
@export var sit_head := 14.0
## Nach dem Treffer: Oberkörper kippt zur Seite, Kopf fällt nach vorn.
@export var dead_side := 22.0
@export var dead_head := 45.0
## Wie der Kapitän nach dem Treffer liegt: Drehung um die Weltachsen (Grad) und Absinken (m).
@export var slump_rotation := Vector3(-24.0, 0.0, 12.0)
@export var slump_drop := 0.08

const BOW_GLB := "res://assets/village/tribal_bow.glb"
const FALLBACK_ARROW := "res://assets/traps/dart.glb"
const FALLBACK_SHADOW := "res://assets/character/Meshy_AI_Adventure_Scout_All_Animations(1).glb"
const SHOT_SOUND := preload("res://assets/music/sounds/stone_whoosh.wav")
const HIT_SOUND := preload("res://assets/music/sounds/tap.wav")

var _shadow: Node3D
var _shadow_mat: StandardMaterial3D
var _shadow_anim: AnimationPlayer
var _back_light: OmniLight3D
var _arrow: Node3D
var _flight: Tween
var _dead := false
var _seated: Node3D          # geriggter Kapitän, falls vorhanden
var _skeleton: Skeleton3D
var _chest: BoneAttachment3D
var _dead_amount := 0.0


func _ready() -> void:
	_build_shadow()
	_build_seated_captain()


func _pick(path: String, fallback: String) -> String:
	return path if path != "" and ResourceLoader.exists(path) else fallback


func _captain() -> Node3D:
	return get_node_or_null(captain) as Node3D


# ---------- für die Zeitleiste ----------

func show_shadow() -> void:
	if _shadow == null:
		return
	_shadow.visible = true
	_back_light.visible = true
	_shadow_mat.albedo_color.a = 1.0
	_shadow.global_position = shadow_at
	var target := _hit_point()
	target.y = shadow_at.y
	if target.distance_to(shadow_at) > 0.1:
		_shadow.look_at(target, Vector3.UP, true)
	_play_shadow_anim(["Idle", "Idle_9"])


func shoot() -> void:
	var cap := _captain()
	if cap == null or _dead:
		return
	var from := shadow_at + Vector3(0, 1.4, 0)
	var to := _hit_point()
	_arrow = _make_arrow()
	add_child(_arrow)
	_arrow.global_position = from
	_arrow.look_at(to, Vector3.UP)
	_sound(SHOT_SOUND, from, -4.0)
	_flight = create_tween()
	_flight.tween_property(_arrow, "global_position", to, flight_time)
	_flight.tween_callback(_on_hit)


func shadow_leave() -> void:
	if _shadow == null or not _shadow.visible:
		return
	var away := leave_to
	away.y = _shadow.global_position.y
	_shadow.look_at(away, Vector3.UP, true)
	_play_shadow_anim(["Walk", "Walking"])
	var tw := create_tween().set_parallel()
	tw.tween_property(_shadow, "global_position", away, 2.2)
	tw.tween_property(_shadow_mat, "albedo_color:a", 0.0, 1.6).set_delay(0.6)
	tw.tween_property(_back_light, "light_energy", 0.0, 1.8).set_delay(0.4)
	tw.chain().tween_callback(_hide_shadow)


## Endzustand ohne Ablauf: Pfeil steckt, Kapitän liegt, kein Schatten.
func set_dead() -> void:
	_hide_shadow()
	var cap := _captain()
	if cap == null or _dead:
		return
	if _arrow == null:
		_arrow = _make_arrow()
		add_child(_arrow)
		var to := _hit_point()
		_arrow.global_position = to
		_arrow.look_at(to + (to - (shadow_at + Vector3(0, 1.4, 0))).normalized(), Vector3.UP)
	else:
		if _flight:
			_flight.kill()
		_arrow.global_position = _hit_point()
	_stick_arrow()
	_dead = true
	if _seated:
		_pose(1.0)
	else:
		cap.global_transform = _slumped(cap.global_transform)


# ---------- intern ----------

func _hit_point() -> Vector3:
	if _chest:
		# Brust: Spine-Knochen, ein Stück nach vorn (Blickrichtung des Modells)
		return _chest.global_position + Vector3.UP * 0.12 + _seated.global_basis.z.normalized() * 0.14
	var cap := _captain()
	return cap.global_transform * hit_offset if cap else global_position


func _on_hit() -> void:
	var cap := _captain()
	if cap == null or _dead:
		return
	_dead = true
	_sound(HIT_SOUND, _arrow.global_position, 0.0)
	_stick_arrow()
	var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if _seated:
		tw.tween_method(_pose, 0.0, 1.0, 0.8)
	else:
		tw.tween_property(cap, "global_transform", _slumped(cap.global_transform), 0.7)
	arrow_hit.emit()


## Pfeil hängt am Kapitän, damit er beim Zusammensacken mitgeht.
func _stick_arrow() -> void:
	var holder: Node3D = _chest if _chest else _captain()
	if _arrow and holder and _arrow.get_parent() != holder:
		_arrow.reparent(holder, true)
		# ein Stück steckt im Körper
		_arrow.global_position += -_arrow.global_basis.z * arrow_length * 0.2


func _slumped(t: Transform3D) -> Transform3D:
	var r := slump_rotation * PI / 180.0
	var basis := Basis.from_euler(r) * t.basis
	return Transform3D(basis, t.origin + Vector3.DOWN * slump_drop)


## Pfeil mit Spitze nach lokal -z.
func _make_arrow() -> Node3D:
	var holder := Node3D.new()
	holder.name = "Pfeil"
	var path := _pick(arrow_model, FALLBACK_ARROW)
	if path.ends_with(".tscn"):
		# fertiger Pfeil: Ursprung an der Spitze, Spitze nach -z
		var arrow := (load(path) as PackedScene).instantiate() as Node3D
		holder.add_child(arrow)
		return holder
	if ResourceLoader.exists(path):
		var model := (load(path) as PackedScene).instantiate() as Node3D
		model.scale = Vector3.ONE * (arrow_length / 1.9)
		model.rotation.y = -PI / 2.0   # GLB liegt entlang x, Spitze bei -x → Spitze nach -z
		holder.add_child(model)
	else:
		var shaft := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.008
		cyl.bottom_radius = 0.008
		cyl.height = arrow_length
		shaft.mesh = cyl
		shaft.rotation.x = PI / 2.0
		holder.add_child(shaft)
	if red_feathers:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = feather_color
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.roughness = 0.9
		var quad := QuadMesh.new()
		quad.size = Vector2(0.05, 0.16)
		for i in 3:
			var vane := MeshInstance3D.new()
			vane.name = "Feder%d" % i
			vane.mesh = quad
			vane.material_override = mat
			# entlang des Schafts, ein Stück vor dem Ende, drei Fahnen im 120°-Abstand
			vane.transform = Transform3D(Basis(Vector3.FORWARD, TAU * i / 3.0) * Basis(Vector3.RIGHT, -PI / 2.0), Vector3.ZERO)
			vane.position = Basis(Vector3.FORWARD, TAU * i / 3.0) * Vector3(0, 0.03, arrow_length * 0.4)
			holder.add_child(vane)
	return holder


func _build_shadow() -> void:
	var path := _pick(shadow_model, FALLBACK_SHADOW)
	if not ResourceLoader.exists(path):
		return
	_shadow = Node3D.new()
	_shadow.name = "Schatten"
	add_child(_shadow)
	var model := (load(path) as PackedScene).instantiate() as Node3D
	_shadow.add_child(model)
	_shadow_mat = StandardMaterial3D.new()
	_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	_shadow_mat.disable_fog = true   # sonst färbt der Höhlennebel den Umriss braun
	_shadow_mat.albedo_color = Color(0.0, 0.0, 0.0, 1.0)
	if shadow_bow and ResourceLoader.exists(BOW_GLB):
		_attach_bow(model)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = _shadow_mat
		# Wirft trotzdem einen Schatten nach vorn in die Höhle
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		_shadow_anim = players[0]
	# Gegenlicht im Gang hinter ihm: Umriss vor warmem Schein, langer Schatten in die Höhle
	_back_light = OmniLight3D.new()
	_back_light.name = "Gegenlicht"
	_back_light.light_color = Color(1.0, 0.6, 0.3)
	_back_light.light_energy = 2.2
	_back_light.omni_range = 7.0
	_back_light.shadow_enabled = true
	add_child(_back_light)
	_back_light.global_position = shadow_at + Vector3(0.3, 1.5, 2.2)
	_hide_shadow()


func _attach_bow(model: Node3D) -> void:
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return
	var skeleton := skeletons[0] as Skeleton3D
	var bone := ""
	for b in ["LeftHand", "mixamorig_LeftHand"]:
		if skeleton.find_bone(b) >= 0:
			bone = b
	if bone == "":
		return
	var attach := BoneAttachment3D.new()
	attach.bone_name = bone
	skeleton.add_child(attach)
	var parent_scale := (skeleton.get_parent() as Node3D).scale.x if skeleton.get_parent() is Node3D else 1.0
	var holder := Node3D.new()
	holder.scale = Vector3.ONE / maxf(parent_scale, 0.0001)
	attach.add_child(holder)
	var bow := (load(BOW_GLB) as PackedScene).instantiate() as Node3D
	holder.add_child(bow)
	var basis := Basis.from_euler(Vector3(0, 90, 90) * PI / 180.0) * Basis(Vector3.UP, PI)
	bow.transform = Transform3D(basis.scaled_local(Vector3.ONE * (1.3 / 1.9)), Vector3(0.0, 0.08, 0.03))


func _play_shadow_anim(names: Array) -> void:
	if _shadow_anim == null:
		return
	for n in names + ["Idle", "Walk"]:
		if _shadow_anim.has_animation(n):
			var anim := _shadow_anim.get_animation(n)
			anim.loop_mode = Animation.LOOP_LINEAR
			_shadow_anim.play(n)
			return


## Geriggter Kapitän: steht an Stelle des alten Modells, sitzt mit dem Rücken an der Wand.
func _build_seated_captain() -> void:
	var cap := _captain()
	if cap == null or rigged_captain == "" or not ResourceLoader.exists(rigged_captain):
		return
	var model := (load(rigged_captain) as PackedScene).instantiate() as Node3D
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		model.free()
		return
	for player in model.find_children("*", "AnimationPlayer", true, false):
		(player as AnimationPlayer).stop()
		(player as AnimationPlayer).autoplay = ""
	_skeleton = skeletons[0]
	for child in cap.get_children():
		(child as Node3D).visible = false
	# Der alte Knoten ist gekippt; das neue Modell steht aufrecht an seinem Fußpunkt.
	_seated = Node3D.new()
	_seated.name = "KapitaenSitzend"
	add_child(_seated)
	var origin := cap.global_position
	var facing := Vector3(cap.global_basis.y.x, 0.0, cap.global_basis.y.z) * -1.0   # weg von der Wand
	if facing.length() < 0.1:
		facing = Vector3.RIGHT
	facing = facing.normalized()
	var seat := origin - facing * sit_wall_gap
	_seated.global_transform = Transform3D(Basis.looking_at(-facing), Vector3(seat.x, 0.0, seat.z))
	_seated.add_child(model)
	_chest = BoneAttachment3D.new()
	_chest.name = "Brust"
	_chest.bone_name = "Spine" if _skeleton.find_bone("Spine") >= 0 else _skeleton.get_bone_name(0)
	_skeleton.add_child(_chest)
	_pose(0.0)


## Sitzpose aus der Ruhelage: Oberschenkel nach vorn, Rücken zurück an die Wand, Kopf gesenkt.
## `dead` blendet zum Zusammensacken über (0 = lebt, 1 = tot).
func _pose(dead: float) -> void:
	if _skeleton == null:
		return
	_dead_amount = dead
	_skeleton.reset_bone_poses()
	var right := Vector3.RIGHT   # Skelettraum: x seitlich, y oben, z nach vorn
	var fwd := Vector3.BACK
	for side in ["Left", "Right"]:
		_turn(side + "UpLeg", right, -88.0)
		_turn(side + "Leg", right, 12.0)
		_turn(side + "Foot", right, 25.0)
		# Arme hängen neben dem Körper, Hände im Schoß
		var s := -1.0 if side == "Left" else 1.0
		_turn(side + "Arm", fwd, s * 42.0)
		_turn(side + "ForeArm", right, -40.0)
	_turn("Spine02", right, sit_back)
	_turn("Spine02", fwd, dead_side * dead)
	_turn("Spine01", fwd, dead_side * dead)
	_turn("Spine", right, 8.0 * dead)
	_turn("neck", right, sit_head + dead_head * dead)
	_turn("Head", fwd, -12.0 * dead)
	# Sitzhöhe: Hüfte knapp über dem Boden
	var hips := _skeleton.find_bone("Hips")
	if hips >= 0:
		var pose := _skeleton.get_bone_global_pose(hips)
		var model_scale := (_skeleton.get_parent() as Node3D).scale.y if _skeleton.get_parent() is Node3D else 1.0
		var drop := pose.origin.y - 0.14 / maxf(model_scale, 0.0001)
		pose.origin.y -= drop
		pose.origin.z -= 0.12 / maxf(model_scale, 0.0001)   # Gesäß an die Wand
		_skeleton.set_bone_global_pose(hips, pose)


## Dreht einen Knochen um eine Achse im Skelettraum; die Kinder gehen mit.
func _turn(bone_name: String, axis: Vector3, degrees: float) -> void:
	var bone := _skeleton.find_bone(bone_name)
	if bone < 0 or is_zero_approx(degrees):
		return
	var pose := _skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(axis, deg_to_rad(degrees)) * pose.basis
	_skeleton.set_bone_global_pose(bone, pose)


func _hide_shadow() -> void:
	if _shadow:
		_shadow.visible = false
	if _back_light:
		_back_light.visible = false
		_back_light.light_energy = 2.2


func _sound(stream: AudioStream, at: Vector3, volume_db: float) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.volume_db = volume_db
	add_child(p)
	p.global_position = at
	p.play()
	p.finished.connect(p.queue_free)
