extends StaticBody3D
## Drehbarer Bronzespiegel (Level 8, Grabviertel). Benutzen dreht ihn um eine Achteldrehung.
## Jeder Strahl, der ihn trifft, geht in Blickrichtung der Scheibe weiter (lokal +z).
## Ohne Scheibe (`present` = false) steht nur der Fuß da, bis Leo die fehlende einsetzt.

signal turned

const MODEL := "res://assets/props/level8/bronze_mirror.glb"
const BEAM_HEIGHT := 1.35
const GRIND := preload("res://assets/music/sounds/stone_hit.wav")

var present := true
var step := 0            ## Achteldrehungen, 0 = +z (Süden), 2 = +x (Osten)
var _lit := false
var _head := Node3D.new()
var _face_mat: StandardMaterial3D
var _audio := AudioStreamPlayer3D.new()


func setup(at: Vector3, first_step: int, bronze: Material, stone: Material) -> void:
	position = at
	step = first_step
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 0.5
	cylinder.height = 1.9
	shape.shape = cylinder
	shape.position.y = 0.95
	add_child(shape)
	var foot := CylinderMesh.new()
	foot.top_radius = 0.42
	foot.bottom_radius = 0.6
	foot.height = 0.45
	foot.radial_segments = 8
	_part(self, foot, Vector3(0, 0.22, 0), stone)
	add_child(_head)
	_head.rotation.y = step * PI / 4
	_face_mat = StandardMaterial3D.new()
	_face_mat.albedo_color = Color(0.95, 0.68, 0.35)
	_face_mat.metallic = 0.95
	_face_mat.roughness = 0.12
	_face_mat.emission_enabled = true
	_face_mat.emission = Color(1.0, 0.75, 0.35)
	_face_mat.emission_energy_multiplier = 0.12
	var post := CylinderMesh.new()
	post.top_radius = 0.07
	post.bottom_radius = 0.1
	post.height = 0.5
	_part(self, post, Vector3(0, 0.65, 0), bronze)
	if ResourceLoader.exists(MODEL):
		var model := (load(MODEL) as PackedScene).instantiate() as Node3D
		_head.add_child(model)
		_fit(model)
	else:
		var disc := CylinderMesh.new()
		disc.top_radius = 0.56
		disc.bottom_radius = 0.56
		disc.height = 0.08
		_part(_head, disc, Vector3(0, BEAM_HEIGHT, 0), bronze, Vector3(PI / 2, 0, 0))
	var shine := CylinderMesh.new()
	shine.top_radius = 0.44
	shine.bottom_radius = 0.44
	shine.height = 0.03
	_part(_head, shine, Vector3(0, BEAM_HEIGHT, 0.09), _face_mat, Vector3(PI / 2, 0, 0))
	# Kleiner Zeiger am Fuß: zeigt auch von hinten, wohin der Spiegel blickt.
	var needle := PrismMesh.new()
	needle.size = Vector3(0.26, 0.4, 0.05)
	_part(_head, needle, Vector3(0, 0.47, 0.42), _face_mat, Vector3(PI / 2, 0, 0))
	_audio.stream = GRIND
	_audio.bus = &"Sounds"
	_audio.volume_db = -8.0
	_audio.pitch_scale = 0.7
	add_child(_audio)
	_head.visible = present


## Meshy-Modell: Scheibenmitte auf Strahlhöhe, 1,9 m hoch.
func _fit(model: Node3D) -> void:
	var box := AABB()
	var first := true
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var part := mesh.transform * mesh.get_aabb()
		box = part if first else box.merge(part)
		first = false
	var k := 1.95 / maxf(box.size.y, 0.01)
	model.scale = Vector3.ONE * k
	model.position = Vector3(-box.get_center().x, -box.position.y, -box.get_center().z) * k


func _part(parent: Node3D, mesh: Mesh, at: Vector3, mat: Material, turn := Vector3.ZERO) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.rotation = turn
	node.material_override = mat
	parent.add_child(node)


func beam_point() -> Vector3:
	return global_position + Vector3.UP * BEAM_HEIGHT


func out_dir() -> Vector3:
	return Vector3(sin(step * PI / 4), 0, cos(step * PI / 4))


func turn() -> void:
	step = (step + 1) % 8
	_audio.play()
	var tween := create_tween()
	tween.tween_property(_head, "rotation:y", _head.rotation.y + PI / 4, 0.3).set_trans(Tween.TRANS_SINE)
	turned.emit()


func set_present(on: bool) -> void:
	present = on
	_head.visible = on


func is_lit() -> bool:
	return _lit


func set_lit(on: bool) -> void:
	_lit = on
	_face_mat.emission_energy_multiplier = 2.6 if on else 0.12
