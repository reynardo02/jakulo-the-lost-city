extends Node3D
## Tauscht das Kind "Placeholder" gegen eine GLB, sobald am Pfad eine echte Datei liegt
## (Magic "glTF", kein Git-LFS-Pointer). Der Pfad steht in der Szene, ein späteres
## Modell braucht keinen Codewechsel.

@export_file("*.glb") var glb_path: String = ""


func _ready() -> void:
	if not is_real_glb(glb_path):
		return
	var packed := load(glb_path) as PackedScene
	if packed == null:
		return
	var model := packed.instantiate()
	model.name = "Model"
	add_child(model)
	var placeholder := get_node_or_null("Placeholder")
	if placeholder is Node3D:
		(placeholder as Node3D).visible = false


static func is_real_glb(path: String) -> bool:
	if path == "" or not FileAccess.file_exists(path):
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var magic := file.get_buffer(4)
	file.close()
	return magic == "glTF".to_utf8_buffer()
