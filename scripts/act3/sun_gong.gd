extends Node3D
## Sonnengong (Level 8, Aquädukt). Wer ihn schlägt (Benutzen oder Schlinge), ruft goldene
## Trittsteine: Sie tragen, solange der Gong klingt. In den letzten zwei Sekunden flackern sie.
## Vorher sieht man nur ihre blassen Umrisse. Der Ursprung ist die Mitte der Scheibe.

signal rung

const CHIME := preload("res://assets/music/sounds/coin.wav")
const TICK := preload("res://assets/music/sounds/tap.wav")
const WARN := 2.0

var hold := 9.0
var left := 0.0
var slabs: Array[StaticBody3D] = []
var _shapes: Array[CollisionShape3D] = []
var _solid: Array[MeshInstance3D] = []
var _ghost: Array[MeshInstance3D] = []
var _gold := StandardMaterial3D.new()
var _pale := StandardMaterial3D.new()
var _glow := OmniLight3D.new()
var _tick := 0.0
var _audio := AudioStreamPlayer3D.new()
var _clock := AudioStreamPlayer3D.new()


func _ready() -> void:
	add_to_group("sling_target")


func setup(places: Array[Vector3], size: Vector3, seconds: float) -> void:
	hold = seconds
	_gold.albedo_color = Color(1.0, 0.76, 0.3)
	_gold.metallic = 0.6
	_gold.roughness = 0.3
	_gold.emission_enabled = true
	_gold.emission = Color(1.0, 0.6, 0.15)
	_gold.emission_energy_multiplier = 0.7
	_pale.albedo_color = Color(1.0, 0.8, 0.35, 0.3)
	_pale.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pale.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var cube := BoxMesh.new()
	cube.size = size
	var disc := CylinderMesh.new()
	disc.top_radius = size.x * 0.32
	disc.bottom_radius = size.x * 0.32
	disc.height = 0.04
	for place in places:
		var body := StaticBody3D.new()
		body.top_level = true
		add_child(body)
		body.global_position = place
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		shape.position.y = -size.y / 2
		shape.disabled = true
		body.add_child(shape)
		var ghost := _mesh(body, cube, -size.y / 2, _pale)
		ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var solid := _mesh(body, cube, -size.y / 2, _gold)
		_mesh(solid, disc, size.y / 2 + 0.01, _gold)
		solid.hide()
		slabs.append(body)
		_shapes.append(shape)
		_ghost.append(ghost)
		_solid.append(solid)
	_glow.light_color = Color(1.0, 0.75, 0.35)
	_glow.omni_range = 5.0
	_glow.light_energy = 0.5
	add_child(_glow)
	for player: AudioStreamPlayer3D in [_audio, _clock]:
		player.bus = &"Sounds"
		player.max_distance = 40.0
		add_child(player)
	_audio.stream = CHIME
	_audio.pitch_scale = 0.3
	_audio.volume_db = 6.0
	_clock.stream = TICK
	_clock.volume_db = -4.0


func _mesh(parent: Node3D, mesh: Mesh, y: float, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position.y = y
	node.material_override = mat
	parent.add_child(node)
	return node


func is_ringing() -> bool:
	return left > 0.0


func can_be_hit() -> bool:
	return left < hold - 1.0


func get_sling_radius() -> float:
	return 0.9


func sling_hit() -> void:
	ring()


func ring() -> void:
	left = hold
	_tick = 1.0
	_audio.play()
	rotation.x = 0.0
	var swing := create_tween()
	for k: float in [0.16, -0.12, 0.08, -0.04, 0.0]:
		swing.tween_property(self, "rotation:x", k, 0.22).set_trans(Tween.TRANS_SINE)
	for i in slabs.size():
		_shapes[i].disabled = false
		_solid[i].show()
		_ghost[i].hide()
		_solid[i].scale = Vector3(0.2, 1, 0.2)
		create_tween().tween_property(_solid[i], "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	rung.emit()


func _physics_process(delta: float) -> void:
	if left <= 0.0:
		return
	left -= delta
	_glow.light_energy = 0.5 + 2.0 * clampf(left / hold, 0.0, 1.0)
	_tick -= delta
	if _tick <= 0.0:
		_tick = 1.0 if left > 3.0 else 0.35
		_clock.pitch_scale = 1.0 if left > 3.0 else 1.5
		_clock.play()
	var blink := left < WARN and fmod(left, 0.3) < 0.13
	for i in slabs.size():
		_solid[i].visible = left > 0.0 and not blink
		_ghost[i].visible = not _solid[i].visible
		if left <= 0.0:
			_shapes[i].disabled = true
