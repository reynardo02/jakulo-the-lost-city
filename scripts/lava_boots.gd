extends Node
## Lavaschuhe (Fund in Level 7, GameState.LAVA_BOOTS_ITEM). Hängt als Kind "Lavaschuhe" am Spieler.
## Aktion "lava_boots" (H, Controller R1 + Viereck schnell zusammen, siehe pad_buttons.gd): Leo
## stampft auf, die Sohlen glühen DURATION Sekunden und tragen ihn über Lava. Dort rennt er mit
## RUN_SPEED. Danach müssen sie auf Stein COOLDOWN Sekunden abkühlen. Ohne glühende Schuhe
## verbrennt Lava: Der Lavasee (scripts/act3/lava_pool.gd) ruft burn_to(), das kostet ein Leben.
## Animationen (Meshy, mit tools/ice_climb_anim/retarget.gd übertragen): LavaStomp, LavaRun, BurnHop.

signal activated

const DURATION := 3.6
const COOLDOWN := 1.2
const RUN_SPEED := 8.4
const LOW := 1.0      # ab hier flackern die Sohlen
const BURN_TIME := 0.75
const SHOE_SIZE := 1.12
const STATES := {
	"LavaStomp": ["res://assets/character/anims/lava_stomp.res", 2.4, false],
	"LavaRun": ["res://assets/character/anims/lava_run.res", 1.15, true],
	"BurnHop": ["res://assets/character/anims/burn_hop.res", 1.7, false],
}
const STOMP := preload("res://assets/music/sounds/stone_hit.wav")
const SIZZLE := preload("res://assets/music/sounds/stone_splash.wav")

var left := 0.0        # so lange glühen die Schuhe noch
var cooling := 0.0
var burning := false
var _lava_frames := 0  # > 0: steht gerade auf Lava
var _stomp := 0.0
var _soles: Array[Node3D] = []
var _skeleton: Skeleton3D
var _glow_mat := StandardMaterial3D.new()
var _light: OmniLight3D
var _sparks: CPUParticles3D
var _bar: ProgressBar
var _audio := AudioStreamPlayer3D.new()
@onready var _player := get_parent() as CharacterBody3D


func _ready() -> void:
	process_priority = 100   # Schuhe erst nach der Animation an die Füße setzen
	process_physics_priority = -5   # vor dem Spieler, damit Tempo und Animation im selben Bild stimmen
	_audio.unit_size = 6.0
	_player.add_child.call_deferred(_audio)
	_setup.call_deferred()


func is_active() -> bool:
	return left > 0.0


func on_lava() -> bool:
	return _lava_frames > 0


## Der Spieler rennt gerade über Lava (Tempo und Animation in player.gd).
func is_running() -> bool:
	return is_active() and on_lava()


## Der Lavasee meldet in jedem Physikbild, dass der Spieler auf ihm steht.
func touch_lava() -> void:
	_lava_frames = 2


func can_activate() -> bool:
	return GameState.has_item(GameState.LAVA_BOOTS_ITEM) and not is_active() and cooling <= 0.0 \
			and not burning and _player.is_physics_processing()


func activate() -> bool:
	if not can_activate():
		if GameState.has_item(GameState.LAVA_BOOTS_ITEM) and cooling > 0.0:
			GameState.flash_message("Die Schuhe kühlen noch ab.", 0.8)
		return false
	left = DURATION
	_player.is_sneaking = false
	if _player.is_on_floor() and Vector2(_player.velocity.x, _player.velocity.z).length() < 0.5:
		_stomp = 0.55
		_player.action_anim = "LavaStomp"
	_play(STOMP, 0.75, -2.0)
	activated.emit()
	return true


func _physics_process(delta: float) -> void:
	_lava_frames = maxi(0, _lava_frames - 1)
	if Input.is_action_just_pressed("lava_boots") and GameState.has_item(GameState.LAVA_BOOTS_ITEM):
		activate()
	if _stomp > 0.0:
		_stomp -= delta
		# Wer losläuft, bricht das Aufstampfen ab.
		var moving := Input.get_vector("move_left", "move_right", "move_forward", "move_backward").length() > 0.2
		if (_stomp <= 0.0 or moving) and _player.action_anim == "LavaStomp":
			_stomp = 0.0
			_player.action_anim = ""
	if left > 0.0:
		left = maxf(0.0, left - delta)
		if left <= 0.0:
			cooling = COOLDOWN
			_play(SIZZLE, 1.6, -14.0)
	else:
		cooling = maxf(0.0, cooling - delta)


func _process(_delta: float) -> void:
	_show()


## Verbrannt: ein Leben, Leo hüpft vor Schmerz im Bogen zurück auf den Stein bei `back`.
func burn_to(back: Vector3) -> void:
	if burning:
		return
	burning = true
	left = 0.0
	cooling = 0.0
	_play(SIZZLE, 1.3, 0.0)
	var last: bool = GameState.lives <= 1
	GameState.hurt(_player, "Heiß! Die Lava verbrennt dir die Füße.")
	if last:
		return   # das Level lädt neu
	_player.set_physics_process(false)
	_player.velocity = Vector3.ZERO
	_player.air_momentum = Vector3.ZERO
	_player.is_sprinting = false
	if _player.playback:
		_player.playback.travel("BurnHop")
	var from := _player.global_position
	var t := 0.0
	while t < BURN_TIME:
		await get_tree().physics_frame
		if not is_inside_tree():
			return
		t += get_physics_process_delta_time()
		var k := minf(t / BURN_TIME, 1.0)
		_player.global_position = from.lerp(back, k) + Vector3.UP * sin(k * PI) * 1.6
	_player.global_position = back
	_player.reset_physics_interpolation()
	await get_tree().create_timer(0.55, false).timeout
	if not is_inside_tree():
		return
	burning = false
	_player.set_physics_process(true)


# ---------- Darstellung ----------

func _setup() -> void:
	_setup_states()
	var sk: Array = _player.visuals.find_children("*", "Skeleton3D", true, false)
	if sk.is_empty():
		return
	_glow_mat.albedo_color = Color(0.16, 0.08, 0.05)
	_glow_mat.roughness = 0.5
	_glow_mat.emission_enabled = true
	_glow_mat.emission = Color(1.0, 0.36, 0.05)
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.09, 0.08, 0.09)
	stone.roughness = 0.35
	_skeleton = sk[0]
	for side in ["Left", "Right"]:
		var slot := BoneAttachment3D.new()
		slot.name = "Lavasohle" + side
		slot.bone_name = "mixamorig_%sFoot" % side
		_skeleton.add_child(slot)
		# Folgt dem Fuß, bleibt aber in Metern (siehe _show)
		var sole := make_boot(stone, _glow_mat)
		sole.top_level = true
		sole.visible = false
		slot.add_child(sole)
		_soles.append(sole)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.45, 0.12)
	_light.omni_range = 5.0
	_light.light_energy = 0.0
	_light.position.y = 0.4
	_player.add_child(_light)
	_sparks = CPUParticles3D.new()
	_sparks.emitting = false
	_sparks.amount = 26
	_sparks.lifetime = 0.55
	_sparks.local_coords = false
	_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_sparks.emission_sphere_radius = 0.22
	_sparks.direction = Vector3.UP
	_sparks.spread = 50.0
	_sparks.initial_velocity_min = 0.8
	_sparks.initial_velocity_max = 2.4
	_sparks.gravity = Vector3(0, -3.5, 0)
	var dot := BoxMesh.new()
	dot.size = Vector3.ONE * 0.035
	var fire := StandardMaterial3D.new()
	fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire.albedo_color = Color(1.0, 0.55, 0.12)
	dot.material = fire
	_sparks.mesh = dot
	_sparks.position.y = 0.1
	_player.add_child(_sparks)
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_bar = ProgressBar.new()
	_bar.max_value = DURATION
	_bar.show_percentage = false
	_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_bar.offset_left = -130
	_bar.offset_right = 130
	_bar.offset_top = -34
	_bar.offset_bottom = -20
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for style: Array in [["background", Color(0, 0, 0, 0.55)], ["fill", Color(1.0, 0.45, 0.1)]]:
		var box := StyleBoxFlat.new()
		box.bg_color = style[1]
		box.set_corner_radius_all(6)
		_bar.add_theme_stylebox_override(style[0], box)
	_bar.visible = false
	layer.add_child(_bar)


## Ein Schuh, Ursprung am Knöchel, Spitze nach +z. Auch für den Fund im Tempel.
static func make_boot(stone: Material, glow: Material) -> Node3D:
	var boot := Node3D.new()
	for part: Array in [
			[Vector3(0, -0.075, 0.06), Vector3(0.13, 0.035, 0.31), glow],
			[Vector3(0, -0.105, 0.06), Vector3(0.14, 0.03, 0.32), stone],
			[Vector3(0, -0.03, 0.12), Vector3(0.115, 0.06, 0.17), stone],
			[Vector3(0, 0.0, -0.01), Vector3(0.12, 0.13, 0.13), stone],
			[Vector3(0, 0.075, -0.01), Vector3(0.135, 0.022, 0.145), glow],
			[Vector3(0, 0.12, -0.01), Vector3(0.13, 0.07, 0.14), stone]]:
		var mesh := BoxMesh.new()
		mesh.size = part[1]
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = part[2]
		node.position = part[0]
		boot.add_child(node)
	return boot


func _show() -> void:
	if _light == null:
		return
	var on := is_active()
	var heat := 0.0
	if on:
		heat = 1.0
		if left < LOW:
			heat = 0.35 + 0.65 * float(int(left * 12.0) % 2)
	_glow_mat.emission_energy_multiplier = 3.2 * heat
	_light.light_energy = 1.6 * heat
	_sparks.emitting = is_running()
	_bar.visible = on
	_bar.value = left
	if not (on or cooling > 0.0):
		for sole in _soles:
			sole.hide()
		return
	var body := _skeleton.global_basis.orthonormalized()
	for sole in _soles:
		sole.show()
		# Drehung des Fußes gegenüber der Ruhepose: In der Ruhepose zeigt der Schuh nach vorn
		var slot := sole.get_parent() as BoneAttachment3D
		var bone := _skeleton.find_bone(slot.bone_name)
		var turn := _skeleton.get_bone_global_pose(bone).basis.orthonormalized() * _skeleton.get_bone_global_rest(bone).basis.orthonormalized().inverse()
		sole.global_transform = Transform3D((body * turn).orthonormalized().scaled(Vector3.ONE * SHOE_SIZE), slot.global_position)


func _play(clip: AudioStream, pitch: float, volume: float) -> void:
	_audio.stream = clip
	_audio.pitch_scale = pitch
	_audio.volume_db = volume
	if _audio.is_inside_tree():
		_audio.play()


func _setup_states() -> void:
	var tree := _player.get("animation_tree") as AnimationTree
	if tree == null:
		return
	var anim_player := tree.get_node_or_null(tree.anim_player) as AnimationPlayer
	var machine := tree.tree_root as AnimationNodeStateMachine
	if anim_player == null or machine == null:
		return
	var library := anim_player.get_animation_library(&"extra")
	if library == null:
		library = AnimationLibrary.new()
		anim_player.add_animation_library(&"extra", library)
	for state: String in STATES:
		var data: Array = STATES[state]
		if not library.has_animation(state):
			library.add_animation(state, _faster(load(data[0]) as Animation, data[1], data[2]))
		if machine.has_node(state):
			continue
		var node := AnimationNodeAnimation.new()
		node.animation = "extra/" + state
		machine.add_node(state, node)
	for state: String in STATES:
		for other in ["Idle_9", "Walking", "Sprint", "Crouch_Idle", "Crouch_Walk", "Jump_with_Arms_Open", "LavaRun", "LavaStomp", "BurnHop"]:
			if other == state or not machine.has_node(other):
				continue
			for pair in [[other, state], [state, other]]:
				if machine.has_transition(pair[0], pair[1]):
					continue
				var link := AnimationNodeStateMachineTransition.new()
				link.xfade_time = 0.1
				machine.add_transition(pair[0], pair[1], link)


func _faster(source: Animation, speed: float, loop: bool) -> Animation:
	var out := source.duplicate(true) as Animation
	for t in out.get_track_count():
		for k in out.track_get_key_count(t):
			out.track_set_key_time(t, k, source.track_get_key_time(t, k) / speed)
	out.length = source.length / speed
	out.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	return out
