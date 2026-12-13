extends StaticBody3D
## Verschütteter Durchgang mit rotem Kreuz: lässt sich mit Dynamit (dynamite.gd) wegsprengen.
## Lokale X-Achse läuft entlang der Wand, Z zeigt zu einer der beiden Seiten.
## Kinder: "Form" (Kollision), "Geroell" (alles, was beim Sprengen verschwindet),
## optional "Reste" (liegt erst danach auf dem Boden).
## flag_name: einmal gesprengt, bleibt der Gang auch nach einem Tod offen.

signal blasted

@export var flag_name: String = ""
## Halbe Dicke der Wand (m): so weit vor der Mitte landet eine geworfene Stange.
@export var half_depth: float = 0.9
@export var aim_height: float = 1.2
@export var aim_radius: float = 1.8

var is_open := false


func _ready() -> void:
	add_to_group("blast_target")
	if flag_name != "" and GameState.has_flag(flag_name):
		_open(false)


func can_be_blasted() -> bool:
	return not is_open


func get_blast_point() -> Vector3:
	return global_position + Vector3.UP * aim_height


func get_blast_radius() -> float:
	return aim_radius


## Landepunkt vor der Wand auf der Seite von from.
func get_landing_point(from: Vector3) -> Vector3:
	var normal := global_basis.z.normalized()
	var side := signf((from - global_position).dot(normal))
	if side == 0.0:
		side = 1.0
	return global_position + normal * side * (half_depth + 0.35) + Vector3.UP * 0.05


func blast() -> void:
	if is_open:
		return
	if flag_name != "":
		GameState.set_flag(flag_name)
	_open(true)
	blasted.emit()


func _open(animated: bool) -> void:
	is_open = true
	remove_from_group("blast_target")
	for shape in find_children("*", "CollisionShape3D", true, false):
		(shape as CollisionShape3D).set_deferred("disabled", true)
	collision_layer = 0
	var rest := get_node_or_null("Reste") as Node3D
	if rest:
		rest.visible = true
	var rubble := get_node_or_null("Geroell") as Node3D
	if rubble == null:
		return
	if not animated:
		rubble.visible = false
		return
	# Die Brocken fliegen kurz auseinander und schrumpfen im Staub der Explosion.
	var tween := create_tween().set_parallel()
	for child in rubble.get_children():
		var piece := child as Node3D
		if piece == null:
			continue
		var away := piece.position
		away.y = 0.0
		var push := away.normalized() * 1.2 if away.length() > 0.05 else Vector3.ZERO
		push += Vector3(randf_range(-0.6, 0.6), randf_range(0.6, 1.6), randf_range(-0.8, 0.8))
		tween.tween_property(piece, "position", piece.position + push, 0.3).set_ease(Tween.EASE_OUT)
		tween.tween_property(piece, "scale", Vector3.ONE * 0.02, 0.35).set_ease(Tween.EASE_IN).set_delay(0.1)
	tween.chain().tween_callback(func() -> void: rubble.visible = false)
	GameState.flash_message("Der Weg ist frei!", 1.6)
