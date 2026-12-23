extends Node3D
## Lavasee: trägt nur, solange die Lavaschuhe glühen (scripts/lava_boots.gd). Sonst verbrennt man
## sich und springt zurück auf den letzten Stein. Ursprung in der Mitte der Oberfläche.

const SHADER := preload("res://assets/level7/lava.gdshader")

@export var size := Vector2(14, 14)
## Steine zum Zurückspringen (Welt), in Laufrichtung (-z) sortiert.
var safe: Array[Vector3] = []
var burns := 0   # für Tests
var _player: CharacterBody3D


func _ready() -> void:
	var plane := PlaneMesh.new()
	plane.size = size
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	var mesh := MeshInstance3D.new()
	mesh.mesh = plane
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, 1.0, size.y)
	shape.shape = box
	shape.position.y = -0.52
	body.add_child(shape)
	add_child(body)
	# Schein über der Fläche
	var count := maxi(1, roundi(size.y / 7.0))
	for i in count:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0, 1.6, size.y * ((i + 0.5) / count - 0.5))
		lamp.light_color = Color(1.0, 0.38, 0.1)
		lamp.omni_range = 9.0
		lamp.light_energy = 1.5
		add_child(lamp)
	var ember := CPUParticles3D.new()
	ember.amount = int(size.x * size.y * 0.12)
	ember.lifetime = 2.6
	ember.preprocess = 2.0
	ember.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	ember.emission_box_extents = Vector3(size.x / 2, 0.05, size.y / 2)
	ember.direction = Vector3.UP
	ember.spread = 25.0
	ember.gravity = Vector3(0, 0.3, 0)
	ember.initial_velocity_min = 0.3
	ember.initial_velocity_max = 1.1
	var dot := BoxMesh.new()
	dot.size = Vector3.ONE * 0.02
	var fire := StandardMaterial3D.new()
	fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire.albedo_color = Color(1.0, 0.5, 0.12)
	dot.material = fire
	ember.mesh = dot
	add_child(ember)


func _physics_process(_delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as CharacterBody3D
		return
	var at := to_local(_player.global_position)
	if absf(at.x) > size.x / 2 or absf(at.z) > size.y / 2 or absf(at.y) > 0.12:
		return
	var boots := _player.get_node_or_null("Lavaschuhe")
	if boots == null or boots.burning or not _player.is_physics_processing() and not _player.is_dodging():
		return
	if boots.is_active():
		boots.touch_lava()
		return
	burns += 1
	boots.burn_to(_back(_player.global_position))


## Der letzte Stein, an dem man schon vorbei ist.
func _back(from: Vector3) -> Vector3:
	var best := safe[0]
	for spot in safe:
		if spot.z > from.z:
			best = spot
	return best
