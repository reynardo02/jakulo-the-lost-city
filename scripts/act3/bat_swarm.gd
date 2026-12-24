extends Node3D
## Fledermausschwarm: hängt an der Decke und schläft, solange es dunkel ist. Kommt der Spieler mit
## brennender Fackel in die Nähe, fliegt er auf, löscht die Fackel, nimmt ihm kurz die Sicht und
## stößt ihn zurück. Danach muss er sie selbst wieder anzünden. Das kostet kein Leben. Wer die Fackel vorher ausmacht (T, Controller: Dreieck halten), kommt durch.

const SCREECH := preload("res://assets/music/sounds/bird_screech.wav")
const COUNT := 16
const WARN := 0.55
const ATTACK := 0.5
const RETURN := 2.4

@export var radius := 6.0
## In diese Richtung (Welt) stößt der Schwarm.
@export var push := Vector3(0, 0, 6.5)

var state := "sleep"   # sleep, warn, attack, back
var attacks := 0
var _time := 0.0
var _bats: Array[Node3D] = []
var _home: Array[Vector3] = []
var _player: CharacterBody3D
var _audio := AudioStreamPlayer3D.new()


func _ready() -> void:
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.1, 0.07, 0.07)
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	skin.roughness = 0.9
	var eyes := StandardMaterial3D.new()
	eyes.albedo_color = Color(1, 0.3, 0.1)
	eyes.emission_enabled = true
	eyes.emission = Color(1, 0.25, 0.08)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in COUNT:
		var bat := _bat(skin, eyes)
		var at := Vector3(rng.randf_range(-1.6, 1.6), rng.randf_range(-0.35, 0.0), rng.randf_range(-1.8, 1.8))
		bat.position = at
		bat.rotation.y = rng.randf() * TAU
		add_child(bat)
		_bats.append(bat)
		_home.append(at)
	_audio.stream = SCREECH
	_audio.pitch_scale = 1.8
	_audio.volume_db = -4.0
	add_child(_audio)
	_fold(1.0)


func _bat(skin: Material, eye_mat: Material) -> Node3D:
	var bat := Node3D.new()
	var body := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.07
	ball.height = 0.24
	ball.radial_segments = 8
	ball.rings = 5
	body.mesh = ball
	body.material_override = skin
	body.rotation.x = PI / 2
	bat.add_child(body)
	for side in [-1, 1]:
		var eye := MeshInstance3D.new()
		var dot := SphereMesh.new()
		dot.radius = 0.014
		dot.height = 0.028
		eye.mesh = dot
		eye.material_override = eye_mat
		eye.position = Vector3(side * 0.03, 0.03, 0.11)
		bat.add_child(eye)
		# Flügel: gezackte Fläche, hängt an der Schulter und schlägt um z
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var tip := Vector3(side * 0.42, 0, 0.02)
		var hand := Vector3(side * 0.22, 0, 0.13)
		var root := Vector3(side * 0.04, 0, 0.07)
		var back := Vector3(side * 0.04, 0, -0.1)
		var notch := Vector3(side * 0.2, 0, -0.06)
		for tri: Array in [[root, hand, back], [hand, notch, back], [hand, tip, notch]]:
			for v: Vector3 in tri:
				st.set_normal(Vector3.UP)
				st.add_vertex(v)
		var wing := MeshInstance3D.new()
		wing.name = "L" if side < 0 else "R"
		wing.mesh = st.commit()
		wing.material_override = skin
		bat.add_child(wing)
	return bat


func _physics_process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as CharacterBody3D
		return
	_time += delta
	var to := _player.global_position - global_position
	var near := Vector2(to.x, to.z).length() < radius and GameState.is_torch_lit() and _player.is_physics_processing()
	match state:
		"sleep":
			if near:
				_set_state("warn")
				_audio.play()
		"warn":
			_fold(1.0 - _time / WARN)
			if not near:
				_set_state("back")
			elif _time >= WARN:
				_set_state("attack")
		"attack":
			var goal := to_local(_player.global_position + Vector3.UP * 1.5)
			for i in _bats.size():
				var spread := _home[i] * 0.4
				_bats[i].position = _home[i].lerp(goal + spread, smoothstep(0.0, 1.0, _time / ATTACK))
			_flap()
			if _time >= ATTACK:
				_hit()
				_set_state("back")
		"back":
			for i in _bats.size():
				var a := _time * 5.0 + i
				var loop := Vector3(cos(a), 0.4 * sin(a * 1.7), sin(a)) * (1.5 * (1.0 - _time / RETURN))
				_bats[i].position = _bats[i].position.lerp(_home[i] + loop, minf(1.0, delta * 4.0))
			_flap()
			if _time >= RETURN:
				for i in _bats.size():
					_bats[i].position = _home[i]
				_fold(1.0)
				_set_state("sleep")


func _set_state(next: String) -> void:
	state = next
	_time = 0.0


## 1 = zusammengefaltet an der Decke, 0 = Flügel offen.
func _fold(amount: float) -> void:
	for bat in _bats:
		bat.rotation.x = PI * 0.5 * amount
		(bat.get_node("L") as Node3D).rotation.z = 1.35 * amount
		(bat.get_node("R") as Node3D).rotation.z = -1.35 * amount


func _flap() -> void:
	for i in _bats.size():
		var bat := _bats[i]
		bat.rotation.x = 0.0
		var beat := sin(Time.get_ticks_msec() * 0.03 + i * 1.3) * 0.9
		(bat.get_node("L") as Node3D).rotation.z = beat
		(bat.get_node("R") as Node3D).rotation.z = -beat


func _hit() -> void:
	attacks += 1
	var snuffed: bool = GameState.snuff_torch()
	_player.stagger(push, 0.45)
	var layer := CanvasLayer.new()
	layer.layer = 8
	var dark := ColorRect.new()
	dark.color = Color(0.02, 0.01, 0.01, 0.93)
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(dark)
	add_child(layer)
	var fade := create_tween()
	fade.tween_interval(0.35)
	fade.tween_property(dark, "color:a", 0.0, 1.1)
	fade.tween_callback(layer.queue_free)
	if snuffed:
		GameState.flash_message("Die Fledermäuse haben deine Fackel gelöscht! Licht schreckt sie auf.\nWieder anzünden: %s" % GameState.action_label("torch"), 4.5)
	else:
		GameState.flash_message("Das Licht hat die Fledermäuse aufgeschreckt!", 2.5)
