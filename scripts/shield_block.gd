extends Node
## Schild der Prinzessin (Grüner Pfad). Hängt als Kind "Schild" am Spieler.
##
## Aktion "block" (X, Controller L1) gedrückt halten hebt das Schild vor den Körper, sobald
## man es hat (GameState.SHIELD_ITEM). Dann geht der Spieler langsam und kann nicht springen.
## Gegner fragen vor ihrem Treffer GameState.try_block(spieler, von) ab: kommt der Treffer
## von vorn, prallt er ab (block_impact: kleiner Rückstoß, dumpfer Schlag).
##
## L1 + R1 am Controller ist Schleichen (Pauls Belegung vom 16.12.): Solange R1 ("dynamite")
## mit gedrückt ist, blockt das Schild nicht.
##
## Ohne Block hängt das Schild auf dem Rücken, mit Block wandert es vor die Brust.

const MODEL := "res://assets/props/shield.glb"
const DIAMETER := 0.62          # Meter
const SPEED_FACTOR := 0.4       # Anteil der normalen Laufgeschwindigkeit beim Blocken
const RAISE_TIME := 0.12        # Sekunden bis das Schild oben ist
const IMPACT_PUSH := 2.2        # m/s Rückstoß bei einem geblockten Treffer
const THUD := preload("res://assets/music/sounds/stone_hit.wav")

## Lage im Modellraum der Figur (Blick +z): auf dem Rücken und vor der Brust.
var back_pose := Transform3D(Basis.from_euler(Vector3(0.0, PI, 0.25)), Vector3(0.02, 1.2, -0.2))
var front_pose := Transform3D(Basis.from_euler(Vector3(-0.1, 0.0, 0.0)), Vector3(0.08, 1.12, 0.42))

var blocking := false

var _player: CharacterBody3D
var _holder: Node3D
var _raise := 0.0
var _sound: AudioStreamPlayer3D


func _ready() -> void:
	_player = get_parent() as CharacterBody3D
	_sound = AudioStreamPlayer3D.new()
	_sound.stream = THUD
	_sound.volume_db = -4.0
	add_child(_sound)
	_build_model.call_deferred()


func _build_model() -> void:
	var visuals := _player.get_node_or_null("visuals") as Node3D
	if visuals == null:
		return
	_holder = Node3D.new()
	_holder.name = "Schild"
	visuals.add_child(_holder)
	var model: Node3D
	if ResourceLoader.exists(MODEL):
		model = (load(MODEL) as PackedScene).instantiate() as Node3D
		_fit(model)
	else:
		model = _fallback_model()
	_holder.add_child(model)
	_holder.transform = back_pose
	_holder.visible = GameState.has_item(GameState.SHIELD_ITEM)
	GameState.items_changed.connect(func(_items: Dictionary) -> void:
		if is_instance_valid(_holder):
			_holder.visible = GameState.has_item(GameState.SHIELD_ITEM))


## Meshy-Modell: Vorderseite zeigt nach +z, Mitte auf den Halter, Durchmesser DIAMETER.
func _fit(model: Node3D) -> void:
	var box := AABB()
	var first := true
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var b := mi.transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first:
		return
	# Die Scheibe ist so breit wie das Modell; die Federn hängen unten heraus.
	var k := DIAMETER / box.size.x
	model.scale = Vector3.ONE * k
	var disc_center := Vector3(box.get_center().x, box.end.y - box.size.x * 0.5, box.get_center().z)
	model.position = -disc_center * k


func _fallback_model() -> Node3D:
	var mesh := MeshInstance3D.new()
	var disk := CylinderMesh.new()
	disk.top_radius = DIAMETER * 0.5
	disk.bottom_radius = DIAMETER * 0.5
	disk.height = 0.05
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.36, 0.18)
	disk.material = mat
	mesh.mesh = disk
	mesh.rotation.x = PI * 0.5
	return mesh


func _physics_process(delta: float) -> void:
	blocking = _wants_block()
	_raise = move_toward(_raise, 1.0 if blocking else 0.0, delta / RAISE_TIME)
	if is_instance_valid(_holder) and _holder.visible:
		_holder.transform = back_pose.interpolate_with(front_pose, _raise)


func _wants_block() -> bool:
	if not GameState.has_item(GameState.SHIELD_ITEM):
		return false
	if not _player.is_physics_processing():
		return false   # Cutscene, Tod
	if not Input.is_action_pressed("block") or Input.is_action_pressed("dynamite"):
		return false
	if _player.get("current_vine") != null or _player.get("is_sneaking"):
		return false
	if _player.has_method("is_knocked_down") and _player.call("is_knocked_down"):
		return false
	return _player.is_on_floor()


## Geblockter Treffer: dumpfer Schlag und ein kleiner Schub weg von der Quelle.
func impact(away: Vector3) -> void:
	_sound.pitch_scale = randf_range(0.85, 1.0)
	_sound.play()
	_player.call("add_push", away * IMPACT_PUSH * 4.0)
