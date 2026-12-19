extends Node3D
## Gorillakind im Nest (Vergessener Tempel). Atmet sichtbar, wiegt sich ein wenig und dreht den
## Kopf (das ganze Modell) neugierig zum Spieler, wenn er in der Nähe ist. Keine Kollision:
## Die Mutter (scripts/gorilla_mother.gd) passt auf, dass niemand herankommt.

@export var look_radius: float = 12.0

var _t := 0.0
var _base_yaw := 0.0
var _model: Node3D


func _ready() -> void:
	add_to_group("gorilla_baby")
	_base_yaw = rotation.y
	_model = get_child(0) as Node3D if get_child_count() > 0 else null


func _process(delta: float) -> void:
	_t += delta
	if _model:
		var breathe := 1.0 + sin(_t * 2.6) * 0.02
		_model.scale = Vector3(1.0, breathe, 1.0)
		_model.rotation.z = sin(_t * 0.9) * 0.05
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var target := _base_yaw
	if player:
		var to := player.global_position - global_position
		to.y = 0.0
		if to.length() < look_radius and to.length() > 0.1:
			target = atan2(to.x, to.z)
	rotation.y = lerp_angle(rotation.y, target, minf(1.0, delta * 1.5))
