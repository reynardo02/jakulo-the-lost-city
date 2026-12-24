extends Node3D
## Bodenstacheln. `beat` = 0: Druckplatte, klickt beim Betreten und stößt nach kurzem Vorlauf zu.
## `beat` > 0: Stacheln im Takt (Sekunden pro Durchgang, `offset` verschiebt ihn). Kurz vorher
## schauen die Spitzen aus den Löchern. Ein Treffer kostet ein Leben und wirft zurück.

const CLICK := preload("res://assets/music/sounds/tap.wav")
const SHOT := preload("res://assets/music/sounds/stone_whoosh.wav")
const WARN := 0.5
const UP_TIME := 0.7
const HEIGHT := 0.8

@export var size := Vector2(2.2, 2.2)
@export var beat := 0.0
@export var offset := 0.0
@export var active := true

var fired := 0    # für Tests
var up := 0.0
var _time := -1.0
var _hit := false
var _clock := 0.0
var _spikes := Node3D.new()
var _player: CharacterBody3D
var _audio := AudioStreamPlayer3D.new()


func _ready() -> void:
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.42, 0.36, 0.28)
	iron.metallic = 0.75
	iron.roughness = 0.42
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.03, 0.025, 0.02)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.065
	cone.height = HEIGHT
	cone.radial_segments = 8
	cone.material = iron
	var hole := CylinderMesh.new()
	hole.top_radius = 0.085
	hole.bottom_radius = 0.085
	hole.height = 0.01
	hole.radial_segments = 12
	hole.material = dark
	var nx := maxi(2, roundi(size.x / 0.45))
	var nz := maxi(2, roundi(size.y / 0.45))
	var tips: Array[Transform3D] = []
	for i in nx:
		for j in nz:
			tips.append(Transform3D(Basis(), Vector3((i + 0.5) / nx * size.x - size.x / 2, 0, (j + 0.5) / nz * size.y - size.y / 2)))
	add_child(_multi(hole, tips, 0.052))
	add_child(_spikes)
	_spikes.add_child(_multi(cone, tips, -HEIGHT / 2))
	_audio.max_distance = 22.0
	add_child(_audio)
	_place()


func _multi(mesh: Mesh, spots: Array[Transform3D], y: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i].translated(Vector3.UP * y))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	return node


func _physics_process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as CharacterBody3D
	if beat > 0.0 and active:
		_clock += delta
		var t := fposmod(_clock + offset, beat)
		if _time < 0.0 and t < WARN + UP_TIME:
			_start(false)
	if _time < 0.0:
		if active and beat <= 0.0 and _on_plate(0.0):
			_start(true)
		return
	var before := _time
	_time += delta
	if before < WARN and _time >= WARN:
		_play(SHOT, -6.0, 1.3)
	if _time < WARN:
		up = move_toward(up, 0.1, delta * 1.5)
	elif _time < WARN + UP_TIME:
		up = move_toward(up, 1.0, delta * 12.0)
		if up > 0.4 and not _hit and _on_plate(0.1):
			_strike()
	else:
		up = move_toward(up, 0.0, delta * 3.0)
		if up <= 0.0 and (beat > 0.0 or not _on_plate(0.2)):
			_time = -1.0
	_place()


func _start(click: bool) -> void:
	_time = 0.0
	_hit = false
	fired += 1
	if click:
		_play(CLICK, 0.0, 1.0)


func _on_plate(margin: float) -> bool:
	if _player == null:
		return false
	var p := to_local(_player.global_position)
	return absf(p.x) < size.x / 2 + margin and absf(p.z) < size.y / 2 + margin and p.y > -0.4 and p.y < 0.55


func _strike() -> void:
	if _player.is_dodging():
		return
	_hit = true
	# Im Takt: zurück Richtung Eingang (+z). Platte: nur ein Hüpfer, sonst landet er auf der nächsten.
	_player.stagger(global_basis.z.normalized() * (3.4 if beat > 0.0 else 0.2), 0.35)
	GameState.hurt(_player, "Stacheln!")


func _place() -> void:
	_spikes.position.y = up * HEIGHT + 0.02


func _play(stream: AudioStream, volume: float, pitch: float) -> void:
	_audio.stream = stream
	_audio.volume_db = volume
	_audio.pitch_scale = pitch
	_audio.play()
