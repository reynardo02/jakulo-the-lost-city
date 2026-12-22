extends Node3D
## Feindlicher Bogenschütze der Dorfleute (Rückkehr zum großen Baum, scenes/level_3_return.tscn).
##
## Steht fest an seinem Platz (am Boden im Sumpf oder oben auf einem Ast im Baum), dreht sich
## zum Spieler und schießt Pfeile auf ihn, sobald er ihn sehen kann (Sichtlinie, `range`).
## Vor jedem Schuss spannt er den Bogen (Animation "Shoot", die Pfeilspitze glüht auf): Wer
## dann mit erhobenem Schild zu ihm schaut, lässt den Pfeil abprallen (GameState.try_block),
## sonst kostet der Pfeil ein Leben und schubst den Spieler ein Stück.
##
## Ein Tritt (kick_attack.gd, Gruppe "kick_target") besiegt ihn: Er wird zurückgeschleudert
## und bleibt bewusstlos liegen. Steht er auf einem Ast und darunter ist nichts, fällt er in
## die Tiefe und verschwindet. Auch das Wespennest kann ihn vertreiben (flee()), und steigt
## das Wasser über seine Füße, wird er weggespült. Besiegt bleibt er, solange das Level-Flag
## `defeated_flag()` gilt (also auch nach einem Tod mit Neustart am Checkpoint).

signal defeated

@export var range: float = 24.0            ## so weit sieht und schießt er (m)
@export var interval: float = 2.6          ## Sekunden zwischen zwei Schüssen (inklusive Spannen)
@export var draw_time: float = 1.2         ## so lange spannt er den Bogen vor dem Schuss
@export var arrow_speed: float = 17.0      ## m/s
@export var start_delay: float = 0.0       ## Versatz, damit nicht alle im Gleichtakt schießen
@export var water: NodePath                ## rising_water.gd: über den Füßen = weggespült
@export var flag_prefix: String = "l3r_archer_"

const EYE := Vector3(0, 1.5, 0)
const MUZZLE := Vector3(0.8, 1.4, 0.0)     # hier verlässt der Pfeil den Bogen (linke Faust)
const HIT_RADIUS := 0.5
const GRACE := 1.2                         # nach einem Treffer so lange kein zweiter
const PUSH := 2.0                          # Rückstoß bei einem Treffer (m/s), nur ein kleiner Schubs
const AIM_SPREAD := 0.25                   # Streuung (m) am Ziel
const TURN_SPEED := 5.0
const MIN_DIST := 1.2                      # so nah schießt er nicht mehr (Tritt-Reichweite)
const GLOW_COLOR := Color(1.0, 0.35, 0.08)
## Pfeil-Modell. Wird EINMAL geladen und festgehalten (static), sonst gibt Godot die Szene frei,
## sobald kein Pfeil mehr fliegt, und lädt sie beim nächsten Schuss neu von der Platte: Das
## kostete jedes Mal über 100 ms und war das Ruckeln beim Schießen.
const ARROW_MODEL := "res://assets/traps/dart.glb"
const ARROW_SCALE := 0.42
const SHOT_SOUND := preload("res://assets/music/sounds/tap.wav")
const BLOCK_SOUND := preload("res://assets/music/sounds/stone_hit.wav")
## Kampfschrei beim Entdecken des Spielers (tools/generate_foley.py --cry-only), zwei Stimmen.
const WAR_CRIES: Array[AudioStream] = [
	preload("res://assets/music/sounds/war_cry.wav"),
	preload("res://assets/music/sounds/war_cry_2.wav"),
]
const CRY_STAGGER := 0.35                  # schreien zwei gleichzeitig, setzt der zweite so viel später ein
const FALL_LIMIT := 40.0                   # tiefer fällt er nicht, dann ist er weg
## Meshy-Modelle (docs/meshy-assets.md): Schütze mit Rig, Bogen, Animationen Shoot/Down/Idle
## (tools/level3/extract_archer_anims.gd). Der Bogen hängt an der linken Hand.
const MODEL_GLB := "res://assets/village/tribal_archer.glb"
const BOW_GLB := "res://assets/village/tribal_bow.glb"
const ANIMS_RES := "res://assets/village/tribal_archer_anims.res"
const ANIM_LIB := &"archer"
const BOW_BONE := "LeftHand"
const BOW_LENGTH := 1.3                    # m
## Lage des Bogens zur Hand (Hand-Knochen, Meter). Mit preview_tree_return.gd eingestellt.
const BOW_OFFSET := Vector3(0.0, 0.08, 0.03)
const BOW_ROTATION := Vector3(0, 90, 90)
const BOW_SPIN := 180.0                    # Drehung um die Längsachse des Bogens (Grad)
## Schuss-Animation (5 s): ab SHOOT_FROM spannt er, bei SHOOT_RELEASE fliegt der Pfeil.
const SHOOT_FROM := 0.3
const SHOOT_RELEASE := 3.6

static var _grace_until := 0              # gemeinsam für alle Bogenschützen
static var _arrow_scene: PackedScene
## Zurückweichen: Kommt der Spieler näher als RETREAT_DIST, geht der Schütze langsam rückwärts
## (nur solange hinter ihm Boden ist), statt stur stehen zu bleiben.
const RETREAT_DIST := 3.2
const RETREAT_SPEED := 0.9                 # m/s, gemächlich: Der Spieler holt ihn ein
static var _hint_shown := false
static var _cry_count := 0                 # wechselt die Stimme von Schütze zu Schütze
static var _last_cry_ms := -100000

var kick_reach := 0.4                      # kick_attack.gd: etwas mehr Reichweite (breite Figur)
var is_defeated := false

var _player: Node3D
var _timer := 0.0
var _called := false
var _drawing := false
var _draw_left := 0.0
var _arrows: Array[Dictionary] = []
var _sound: AudioStreamPlayer3D
var _cry: AudioStreamPlayer3D
var _body: StaticBody3D
var _model: Node3D
var _anim: AnimationPlayer
var _glow: MeshInstance3D
var _glow_light: OmniLight3D
var _tip_mesh: SphereMesh
var _tip_mat: StandardMaterial3D
var _trail_mesh: CylinderMesh
var _trail_mat: StandardMaterial3D
var _fall_vel := Vector3.ZERO
var _falling := false
var _fall_floor := -INF
var _after_shot := 0.0
var _retreating := false


func _ready() -> void:
	add_to_group("kick_target")
	add_to_group("tree_archer")
	_timer = draw_time + 0.6 + start_delay
	_model = get_node_or_null("Model") as Node3D
	if _model == null:
		_build_model()
	if _model:
		var players := _model.find_children("*", "AnimationPlayer", true, false)
		if not players.is_empty():
			_anim = players[0] as AnimationPlayer
			if ResourceLoader.exists(ANIMS_RES) and not _anim.has_animation_library(ANIM_LIB):
				_anim.add_animation_library(ANIM_LIB, load(ANIMS_RES) as AnimationLibrary)
	_sound = AudioStreamPlayer3D.new()
	_sound.unit_size = 6.0
	_sound.position = MUZZLE
	add_child(_sound)
	_cry = AudioStreamPlayer3D.new()
	_cry.unit_size = 14.0                  # ein Schrei trägt weit, auch oben aus dem Baum
	_cry.max_db = 6.0
	_cry.position = EYE
	add_child(_cry)
	_build_body()
	_build_glow()
	_prewarm()
	if GameState.has_flag(defeated_flag()):
		_lie_down_now()
	else:
		_play(&"Idle", true)


func defeated_flag() -> String:
	return flag_prefix + String(name)


# ---------- Aufbau ----------

func _build_model() -> void:
	if not ResourceLoader.exists(MODEL_GLB):
		return
	_model = (load(MODEL_GLB) as PackedScene).instantiate() as Node3D
	_model.name = "Model"
	add_child(_model)
	if not ResourceLoader.exists(BOW_GLB):
		return
	var skeletons := _model.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return
	var skeleton := skeletons[0] as Skeleton3D
	var attach := BoneAttachment3D.new()
	attach.name = "BogenHand"
	attach.bone_name = BOW_BONE
	skeleton.add_child(attach)
	# Das Skelett ist in Zentimetern (Armature skaliert 0,01): Bogen in Metern dagegenrechnen.
	var unit := 1.0 / maxf(skeleton.get_parent().get("scale").x if skeleton.get_parent() is Node3D else 1.0, 0.0001)
	var bow := (load(BOW_GLB) as PackedScene).instantiate() as Node3D
	bow.name = "Bogen"
	var holder := Node3D.new()
	holder.name = "Halter"
	holder.scale = Vector3.ONE * unit
	holder.position = Vector3.ZERO
	attach.add_child(holder)
	holder.add_child(bow)
	# Erst um die eigene Längsachse drehen (Sehne zum Schützen), dann in die Hand legen.
	var basis := Basis.from_euler(BOW_ROTATION * PI / 180.0) * Basis(Vector3.UP, BOW_SPIN * PI / 180.0)
	bow.transform = Transform3D(basis.scaled_local(Vector3.ONE * (BOW_LENGTH / 1.9)), BOW_OFFSET)

func _build_body() -> void:
	_body = StaticBody3D.new()
	_body.name = "Koerper"
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	shape.shape = capsule
	shape.position = Vector3(0, 0.9, 0)
	_body.add_child(shape)
	add_child(_body)


## Pfeil-Modell laden und einmal unsichtbar zeigen, damit Szene, Texturen und Shader schon da
## sind, wenn der erste Pfeil fliegt.
func _prewarm() -> void:
	if _arrow_scene == null and ResourceLoader.exists(ARROW_MODEL):
		_arrow_scene = load(ARROW_MODEL) as PackedScene
	var probe := _make_arrow()
	probe.name = "PfeilVorwaermen"
	add_child(probe)
	probe.position = Vector3(0, -50, 0)
	get_tree().create_timer(0.3).timeout.connect(probe.queue_free)


func _build_glow() -> void:
	_tip_mesh = SphereMesh.new()
	_tip_mesh.radius = 0.07
	_tip_mesh.height = 0.14
	_tip_mesh.radial_segments = 8
	_tip_mesh.rings = 4
	_tip_mat = StandardMaterial3D.new()
	_tip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tip_mat.albedo_color = Color(1.0, 0.8, 0.4)
	_trail_mesh = CylinderMesh.new()
	_trail_mesh.top_radius = 0.0
	_trail_mesh.bottom_radius = 0.05
	_trail_mesh.height = 1.6
	_trail_mesh.radial_segments = 6
	_trail_mesh.rings = 1
	_trail_mat = StandardMaterial3D.new()
	_trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_trail_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_trail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_trail_mat.albedo_color = Color(GLOW_COLOR, 0.7)
	# Vorwarnung: Beim Spannen glüht vorn am Bogen die Pfeilspitze auf.
	_glow = MeshInstance3D.new()
	_glow.name = "Spannglut"
	_glow.mesh = _tip_mesh
	_glow.material_override = _tip_mat
	_glow.position = MUZZLE + Vector3(0.05, 0, 0)
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow.visible = false
	add_child(_glow)
	_glow_light = OmniLight3D.new()
	_glow_light.light_color = GLOW_COLOR
	_glow_light.omni_range = 2.5
	_glow_light.light_energy = 0.0
	_glow_light.position = _glow.position
	add_child(_glow_light)


# ---------- Ablauf ----------

func _physics_process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	_move_arrows(delta)
	if _falling:
		_fall(delta)
		return
	if is_defeated or _player == null:
		return
	if _under_water():
		_swept_away()
		return
	var sees := _sees_player()
	if sees:
		if not _called:
			_called = true
			_war_cry()
			_warn_neighbours()
		_face_player(delta)
		if not _hint_shown:
			_hint_shown = true
			GameState.unlock_note("archers")
			GameState.flash_message("Bogenschützen! %s halten blockt die Pfeile,\n%s schaltet sie aus." \
				% [GameState.action_label("block"), GameState.action_label("kick")], 4.5)
	if _retreat(delta):
		return
	if _drawing:
		_draw_left -= delta
		_set_warning(clampf(1.0 - _draw_left / draw_time, 0.0, 1.0))
		if _draw_left <= 0.0:
			_drawing = false
			_set_warning(0.0)
			if sees:
				_shoot()
			_after_shot = 0.5
		return
	if _after_shot > 0.0:
		_after_shot -= delta
		if _after_shot <= 0.0:
			_play(&"Idle", true)
	if not sees:
		_timer = maxf(_timer, 0.8)
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = interval
		_drawing = true
		_draw_left = draw_time
		_play_shot()


## Spieler sehr nah: langsam rückwärts weg von ihm, solange hinter dem Schützen Boden ist und
## keine Wand im Weg. Währenddessen spannt er nicht. true, solange er zurückweicht.
func _warn_neighbours() -> void:
	for ally in get_parent().get_children():
		if ally == self or ally.get_script()!=get_script() or ally.is_defeated:
			continue
		if global_position.distance_to(ally.global_position)>16:
			continue
		# Auf den Ruf drehen, schießen darf der Nachbar nur bei eigener Sicht.
		ally._player = _player
		ally._face_player(0.35)
		var callout := Label3D.new()
		callout.text = "Da ist er!"
		callout.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		callout.position.y = 2.45
		callout.font_size = 44
		add_child(callout)
		var fade := callout.create_tween()
		fade.tween_interval(1.0)
		fade.tween_property(callout,"modulate:a",0.0,0.35)
		fade.tween_callback(callout.queue_free)
		break


## Entdeckt er den Spieler, stößt er einen Kampfschrei aus (einmal pro Schütze und Leben).
## Schreien mehrere fast gleichzeitig, setzen sie versetzt ein, damit es ein Chor wird.
func _war_cry() -> void:
	_cry.stream = WAR_CRIES[_cry_count % WAR_CRIES.size()]
	_cry_count += 1
	_cry.pitch_scale = randf_range(0.94, 1.06)
	var now := Time.get_ticks_msec()
	var wait := maxf(0.0, CRY_STAGGER - (now - _last_cry_ms) / 1000.0)
	_last_cry_ms = now + int(wait * 1000.0)
	if wait <= 0.0:
		_cry.play()
		return
	get_tree().create_timer(wait).timeout.connect(func() -> void:
		if is_instance_valid(self) and not is_defeated:
			_cry.play())


func _retreat(delta: float) -> bool:
	var flat := global_position - _player.global_position
	flat.y = 0.0
	var close := flat.length() < RETREAT_DIST and absf(_player.global_position.y - global_position.y) < 2.0
	if not close or flat.length() < 0.01:
		if _retreating:
			_retreating = false
			_play(&"Idle", true)
		return false
	var away := flat.normalized()
	var step := away * RETREAT_SPEED * delta
	var ahead := global_position + away * 0.6
	var space := get_world_3d().direct_space_state
	var floor_q := PhysicsRayQueryParameters3D.create(ahead + Vector3.UP * 0.5, ahead + Vector3.DOWN * 0.6, 1)
	floor_q.exclude = _excluded()
	var wall_q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.9, ahead + Vector3.UP * 0.9, 1)
	wall_q.exclude = _excluded()
	if space.intersect_ray(floor_q).is_empty() or not space.intersect_ray(wall_q).is_empty():
		# Kein Platz mehr nach hinten: stehen bleiben und weiter schießen
		if _retreating:
			_retreating = false
			_play(&"Idle", true)
		return false
	if not _retreating:
		_retreating = true
		_drawing = false
		_set_warning(0.0)
		_timer = maxf(_timer, 0.6)
		_play(&"Back", true)
	global_position += step
	_face_player(delta)
	return true


func _set_warning(amount: float) -> void:
	_glow.visible = amount > 0.05
	_glow.scale = Vector3.ONE * (0.5 + amount)
	_glow_light.light_energy = amount * 1.6


## Sieht er den Spieler? In Reichweite, nicht zu nah, und kein Fels/Stamm dazwischen.
func _sees_player() -> bool:
	var to := _player.global_position - global_position
	var dist := to.length()
	if dist > range or dist < MIN_DIST:
		return false
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(global_position + EYE, _player.global_position + Vector3.UP * 1.2)
	query.collision_mask = 1
	query.exclude = _excluded()
	var hit := space.intersect_ray(query)
	return hit.is_empty()


func _face_player(delta: float) -> void:
	var flat := _player.global_position - global_position
	flat.y = 0.0
	if flat.length() < 0.05:
		return
	# Beim Schießen steht der Schütze seitlich (Pfeil über die linke Schulter, lokal +x). Beim
	# Zurückweichen ("Back") zielt er mit dem Bogen nach vorn (+z) auf den Spieler.
	var want := atan2(flat.x, flat.z) - (0.0 if _retreating else PI / 2.0)
	rotation.y = lerp_angle(rotation.y, want, minf(1.0, TURN_SPEED * delta))


func _under_water() -> bool:
	var node := get_node_or_null(water)
	if node == null:
		return false
	var level = node.get("water_level")
	if level == null:
		return false
	return (node as Node3D).global_position.y - node.position.y + float(level) > global_position.y + 0.4


# ---------- Pfeile ----------

func _muzzle() -> Vector3:
	return to_global(MUZZLE)


func _shoot() -> void:
	var from := _muzzle()
	var target := _player.global_position + Vector3.UP * randf_range(1.0, 1.4)
	# leicht vorhalten, damit Weglaufen allein nicht reicht
	if _player is CharacterBody3D:
		var vel := (_player as CharacterBody3D).velocity
		vel.y = 0.0
		target += vel * (from.distance_to(target) / arrow_speed) * 0.6
	target += Vector3(randf_range(-AIM_SPREAD, AIM_SPREAD), 0, randf_range(-AIM_SPREAD, AIM_SPREAD))
	var dir := (target - from).normalized()
	var arrow := _make_arrow()
	get_parent().add_child(arrow)
	arrow.global_position = from
	arrow.look_at(from + dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.FORWARD)
	_arrows.append({"node": arrow, "dir": dir, "dist": 0.0, "fall": false, "vel": Vector3.ZERO})
	_sound.stream = SHOT_SOUND
	_sound.pitch_scale = randf_range(1.2, 1.4)
	_sound.play()


func _make_arrow() -> Node3D:
	var holder := Node3D.new()
	holder.name = "Pfeil"
	if _arrow_scene:
		var model := _arrow_scene.instantiate() as Node3D
		model.scale = Vector3.ONE * ARROW_SCALE
		model.rotation.y = -PI / 2.0   # GLB liegt entlang x, Spitze bei -x → Spitze nach -z
		holder.add_child(model)
	var tip := MeshInstance3D.new()
	tip.name = "Leuchtspitze"
	tip.mesh = _tip_mesh
	tip.material_override = _tip_mat
	tip.position = Vector3(0, 0, -0.38)
	tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(tip)
	var trail := MeshInstance3D.new()
	trail.name = "Leuchtspur"
	trail.mesh = _trail_mesh
	trail.material_override = _trail_mat
	trail.rotation = Vector3(PI / 2.0, 0, 0)
	trail.position = Vector3(0, 0, 0.8)
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(trail)
	return holder


func _move_arrows(delta: float) -> void:
	for a in _arrows.duplicate():
		var node := a.node as Node3D
		if not is_instance_valid(node):
			_arrows.erase(a)
			continue
		if a.fall:
			a.vel += Vector3.DOWN * 9.8 * delta
			node.global_position += a.vel * delta
			node.rotate_x(delta * 8.0)
			a.dist += delta
			if a.dist > 2.5:
				node.queue_free()
				_arrows.erase(a)
			continue
		var step: float = arrow_speed * delta
		var from := node.global_position
		var to: Vector3 = from + a.dir * step
		if _player != null and _hits_player(from, to):
			_on_hit(a)
			continue
		if _hits_world(from, to):
			node.queue_free()
			_arrows.erase(a)
			continue
		node.global_position = to
		a.dist += step
		if a.dist > range + 6.0:
			node.queue_free()
			_arrows.erase(a)


## Trifft der Weg from→to den Spieler (Zylinder um seine Achse)?
func _hits_player(from: Vector3, to: Vector3) -> bool:
	var p := _player.global_position
	var seg := to - from
	var t := 0.0
	var flat := Vector2(seg.x, seg.z)
	if flat.length_squared() > 0.0001:
		t = clampf(Vector2(p.x - from.x, p.z - from.z).dot(flat) / flat.length_squared(), 0.0, 1.0)
	var point := from + seg * t
	var d := Vector2(point.x - p.x, point.z - p.z).length()
	return d < HIT_RADIUS and point.y > p.y - 0.1 and point.y < p.y + 2.0


func _hits_world(from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collision_mask = 1
	query.exclude = _excluded()
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _on_hit(a: Dictionary) -> void:
	var node := a.node as Node3D
	var back: Vector3 = -a.dir
	if GameState.try_block(_player, node.global_position + back * 0.6):
		a.fall = true
		a.dist = 0.0
		a.vel = Vector3(back.x, 0, back.z).normalized() * 2.0 + Vector3.UP * 2.5
		for child in node.get_children():
			if child.name == &"Leuchtspur":
				child.queue_free()
		var thud := AudioStreamPlayer3D.new()
		thud.stream = BLOCK_SOUND
		thud.volume_db = -6.0
		get_parent().add_child(thud)
		thud.global_position = node.global_position
		thud.play()
		thud.finished.connect(thud.queue_free)
		return
	node.queue_free()
	_arrows.erase(a)
	if Time.get_ticks_msec() < _grace_until:
		return
	_grace_until = Time.get_ticks_msec() + int(GRACE * 1000.0)
	if _player.has_method("knockback"):
		var push: Vector3 = a.dir
		push.y = 0.0
		_player.call("knockback", push.normalized() * PUSH)
	GameState.hurt(_player, "Ein Pfeil!\nSchild hoch (%s) zum Bogenschützen!" % GameState.action_label("block"))


# ---------- Besiegt ----------

func can_be_kicked() -> bool:
	return not is_defeated


## Tritt des Spielers (kick_attack.gd): zurückgeschleudert und bewusstlos.
func kick_hit(from: Vector3) -> void:
	if is_defeated:
		return
	var away := global_position - from
	away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else -global_transform.basis.z
	_defeat(away, "Bogenschütze ausgeschaltet!")


## Wespennest (wasp_nest.gd): Er stolpert vor den Wespen davon und stürzt.
func flee() -> void:
	if is_defeated:
		return
	var away := -global_transform.basis.z
	if _player:
		away = global_position - _player.global_position
		away.y = 0.0
		away = away.normalized() if away.length() > 0.01 else -global_transform.basis.z
	_defeat(away, "")


func _defeat(away: Vector3, message: String) -> void:
	is_defeated = true
	_drawing = false
	_cry.stop()                            # ein Tritt bricht den Schrei ab
	_set_warning(0.0)
	remove_from_group("kick_target")
	GameState.set_flag(defeated_flag())
	_set_body(false)
	_play(&"Down", false)
	if message != "":
		GameState.flash_message(message, 1.5)
	# Schwung weg vom Spieler, dann schwerkraft bis zum Boden darunter
	look_at(global_position + away, Vector3.UP)   # Gesicht (+z) zum Spieler, Rücken zur Flugrichtung
	# Oben im Baum fliegt er weiter: Er stürzt vom Ast, statt oben liegen zu bleiben.
	_fall_vel = away * (6.0 if global_position.y > 2.0 else 3.2) + Vector3.UP * 2.6
	_fall_floor = -INF
	_falling = true
	defeated.emit()


func _fall(delta: float) -> void:
	_fall_vel += Vector3.DOWN * 12.0 * delta
	var from := global_position
	var to := from + _fall_vel * delta
	if _fall_vel.y < 0.0:
		var query := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 0.3, to)
		query.collision_mask = 1
		query.exclude = _excluded()
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			global_position = hit.position
			_falling = false
			if not has_animation(&"Down"):
				_topple()
			return
	global_position = to
	if _under_water() or global_position.y < from.y - FALL_LIMIT:
		_falling = false
		hide()


## Ohne Umfall-Animation: Figur kippt einfach nach hinten um.
func _topple() -> void:
	if _model:
		create_tween().tween_property(_model, "rotation:x", -PI / 2.0, 0.35) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## Schon besiegt (Neustart am Checkpoint): liegt bewusstlos da, oder ist ganz weg, wenn er
## von einem Ast gestürzt ist.
func _lie_down_now() -> void:
	is_defeated = true
	remove_from_group("kick_target")
	_set_body(false)
	_ground_check_and_lie.call_deferred()


## Im Baum gestürzt? Dann ist er nicht mehr da. Am Boden liegt er.
func _ground_check_and_lie() -> void:
	if global_position.y > 2.0:
		hide()
		return
	if has_animation(&"Down"):
		_play(&"Down", false)
		_anim.seek(_anim.current_animation_length, true)
	else:
		if _model:
			_model.rotation.x = -PI / 2.0


func _swept_away() -> void:
	is_defeated = true
	remove_from_group("kick_target")
	_set_body(false)
	hide()


## Was Sichtlinie, Pfeile und Sturz nicht treffen sollen: der eigene Körper und der Spieler.
func _excluded() -> Array[RID]:
	var list: Array[RID] = [_body.get_rid()]
	if _player is CollisionObject3D:
		list.append((_player as CollisionObject3D).get_rid())
	return list


func _set_body(on: bool) -> void:
	for child in _body.get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).set_deferred("disabled", not on)


## Spannen und Schießen: Die Schuss-Animation läuft so schnell, dass der Pfeil genau nach
## draw_time losfliegt, danach im normalen Tempo weiter (Nachschwingen).
func _play_shot() -> void:
	var anim_name := _anim_name(&"Shoot")
	if anim_name == &"":
		return
	_anim.get_animation(anim_name).loop_mode = Animation.LOOP_NONE
	_anim.play(anim_name, 0.15, (SHOOT_RELEASE - SHOOT_FROM) / draw_time)
	_anim.seek(SHOOT_FROM, true)


func _anim_name(animation: StringName) -> StringName:
	if _anim == null:
		return &""
	if _anim.has_animation(animation):
		return animation
	var prefixed := StringName(String(ANIM_LIB) + "/" + String(animation))
	return prefixed if _anim.has_animation(prefixed) else &""


func has_animation(animation: StringName) -> bool:
	return _anim_name(animation) != &""


func _play(animation: StringName, loop: bool) -> void:
	var anim_name := _anim_name(animation)
	if anim_name == &"":
		return
	_anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	_anim.play(anim_name, 0.15)
