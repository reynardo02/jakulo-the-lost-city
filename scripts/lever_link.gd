extends Node
## Verbindet einen Hebel (Signal pulled) mit einem moving_part (activate).

@export var source: NodePath
@export var target: NodePath


func _ready() -> void:
	var lever := get_node_or_null(source)
	if lever and lever.has_signal("pulled"):
		lever.pulled.connect(_pull)


func _pull() -> void:
	var part := get_node_or_null(target)
	if part and part.has_method("activate"):
		part.activate()
