extends Node3D
## Glyphenboden (Level 8, Grabviertel): ein Raster aus Platten über einer Grube. In jeder Reihe
## trägt nur die Platte mit dem richtigen Zeichen. Die Reihenfolge steht als Fries an der Wand:
## Sonne, Wasser, Auge, dann von vorn. Falsche Platten wackeln kurz und brechen weg. Sie bleiben
## weg, bis man den Boden einmal überquert hat oder das Level neu lädt.

signal crossed
signal broke(plate: Node3D)

const ORDER := ["sonne", "wasser", "auge"]
const SAFE := [1, 2, 1, 0, 1, 2]         ## richtige Spalte je Reihe, von Osten gezählt
const CRACK := preload("res://assets/music/sounds/stone_hit_2.wav")
const CHIME := preload("res://assets/music/sounds/coin.wav")
const SHAKE := 0.18

var plates: Array[Dictionary] = []       ## body, shape, row, good, time, lamp
var cell := Vector2(2.0, 2.0)
var solved := false
var _player: CharacterBody3D
var _last := -1
var _audio := AudioStreamPlayer3D.new()
var _mark: Callable


## Ursprung: Mitte der Ostkante. Reihe 0 liegt im Osten, gebaut wird nach -x. `mark` zeichnet
## ein Zeichen: mark.call(kind, parent, pos, size, turn).
func setup(stone: Material, mark: Callable) -> void:
	_mark = mark
	var cube := BoxMesh.new()
	cube.size = Vector3(cell.x - 0.08, 0.35, cell.y - 0.08)
	for row in SAFE.size():
		var others := ORDER.filter(func(kind: String) -> bool: return kind != ORDER[row % 3])
		for col in 3:
			var good: bool = col == SAFE[row]
			var kind: String = ORDER[row % 3] if good else others.pop_front()
			var body := StaticBody3D.new()
			body.position = Vector3(-(row + 0.5) * cell.x, 0, (col - 1) * cell.y)
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(cell.x, 0.35, cell.y)
			shape.shape = box
			shape.position.y = -0.175
			body.add_child(shape)
			var mesh := MeshInstance3D.new()
			mesh.mesh = cube
			mesh.position.y = -0.175
			mesh.material_override = stone
			body.add_child(mesh)
			add_child(body)
			# Zeichen steht richtig herum, wenn man von Osten kommt
			_mark.call(kind, body, Vector3(0, 0.02, 0), 1.25, Vector3(-PI / 2, PI / 2, 0))
			var lamp := OmniLight3D.new()
			lamp.light_color = Color(1.0, 0.8, 0.4)
			lamp.omni_range = 2.6
			lamp.light_energy = 0.0
			lamp.position.y = 0.6
			body.add_child(lamp)
			plates.append({"body": body, "shape": shape, "mesh": mesh, "row": row, "good": good, "time": -1.0, "lamp": lamp})
	_audio.bus = &"Sounds"
	add_child(_audio)
	if solved:
		for plate in plates:
			if not plate.good:
				_drop(plate, false)


func _physics_process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as CharacterBody3D
		return
	var p := to_local(_player.global_position)
	for i in plates.size():
		var plate := plates[i]
		if plate.time >= 0.0:
			plate.time -= delta
			plate.mesh.position.x = sin(plate.time * 90.0) * 0.04
			if plate.time < 0.0:
				_drop(plate, true)
			continue
		if plate.shape.disabled or not _player.is_on_floor() or absf(p.y) > 0.4:
			continue
		var at: Vector3 = plate.body.position
		if absf(p.x - at.x) > cell.x / 2 or absf(p.z - at.z) > cell.y / 2:
			continue
		if not plate.good:
			plate.time = SHAKE
			_play(CRACK, 0.8)
		elif i != _last:
			_last = i
			plate.lamp.light_energy = 1.6
			_play(CHIME, 0.8 + plate.row * 0.08)
	if not solved and _lit() > 2 and _player.is_on_floor() and absf(p.y) < 0.4:
		var far: float = -cell.x * SAFE.size()
		var row: int = plates[_last].row
		if p.x < far and row == SAFE.size() - 1 or p.x > 0.0 and row == 0:
			solved = true
			crossed.emit()


func _lit() -> int:
	return plates.filter(func(plate: Dictionary) -> bool: return plate.lamp.light_energy > 0.0).size()


func _drop(plate: Dictionary, animated: bool) -> void:
	plate.time = -1.0
	plate.shape.disabled = true
	if not animated:
		plate.body.hide()
		return
	_play(CRACK, 0.6)
	broke.emit(plate.body)
	var fall := create_tween().set_parallel()
	fall.tween_property(plate.body, "position:y", -4.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(plate.body, "rotation:z", 0.9, 0.7)
	fall.chain().tween_callback(plate.body.hide)


func _play(clip: AudioStream, pitch: float) -> void:
	_audio.stream = clip
	_audio.pitch_scale = pitch
	_audio.play()
