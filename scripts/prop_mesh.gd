extends Node3D
## Tauscht das Kind "Placeholder" gegen eine GLB, sobald am Pfad eine echte Datei liegt
## (Magic "glTF", kein Git-LFS-Pointer). Der Pfad steht in der Szene, ein späteres
## Modell braucht keinen Codewechsel.

@export_file("*.glb") var glb_path: String = ""
## Gleichmäßige Skalierung und Verschiebung nach dem Einsetzen der GLB.
## Der Versatz ist in Metern, nachdem die Skalierung gilt (Boden oder Decke auf y = 0).
@export var model_scale: Vector3 = Vector3.ONE
@export var model_offset: Vector3 = Vector3.ZERO
@export var model_rotation_degrees: Vector3 = Vector3.ZERO
## Weitere Kopien als MultiMesh, relativ zum gesetzten Modell. Ein Mesh, ein Draw-Call.
@export var extra_offsets: PackedVector3Array = PackedVector3Array()
## 0 lässt die Sichtweite aus. Sonst blendet das Modell mit dieser Distanz aus.
@export var visibility_end: float = 0.0


func _ready() -> void:
	if not is_real_glb(glb_path):
		_apply_visibility(self)
		return
	var packed := load(glb_path) as PackedScene
	if packed == null:
		return
	var model := packed.instantiate()
	model.name = "Model"
	model.scale = model_scale
	model.position = model_offset
	model.rotation_degrees = model_rotation_degrees
	add_child(model)
	var placeholder := get_node_or_null("Placeholder")
	if placeholder is Node3D:
		(placeholder as Node3D).visible = false
	_repeat(model)
	_apply_visibility(self)


func _repeat(model: Node3D) -> void:
	if extra_offsets.is_empty():
		return
	var meshes: Array = model.find_children("*", "MeshInstance3D", true, false)
	if meshes.size() != 1 or (meshes[0] as MeshInstance3D).mesh == null:
		return
	var source := meshes[0] as MeshInstance3D
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = source.mesh
	multi.instance_count = extra_offsets.size()
	var basis := model.transform.basis
	for i in extra_offsets.size():
		multi.set_instance_transform(i, Transform3D(basis, model.position + extra_offsets[i]))
	var repeat := MultiMeshInstance3D.new()
	repeat.name = "Repeat"
	repeat.multimesh = multi
	repeat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(repeat)


func _apply_visibility(node: Node) -> void:
	if visibility_end <= 0.0:
		return
	if node is GeometryInstance3D:
		var geom := node as GeometryInstance3D
		geom.visibility_range_end = visibility_end
		geom.visibility_range_end_margin = 4.0
		geom.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	for child in node.get_children():
		_apply_visibility(child)


static func is_real_glb(path: String) -> bool:
	if path == "" or not FileAccess.file_exists(path):
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var magic := file.get_buffer(4)
	file.close()
	return magic == "glTF".to_utf8_buffer()
