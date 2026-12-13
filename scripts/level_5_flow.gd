extends Node
## Ablauf von Level 5. Die Sprengstellen öffnen sich selbst, wenn ihr Flag schon steht.
## Der Kapitän rutscht frei, sobald die Rettung zündet, und gibt das dritte Juwel.

@export var captain: NodePath
@export var freed_spot: NodePath
@export var rival_site: NodePath

const JEWEL_FLAG := "jewel_l5_3"


func _ready() -> void:
	_place_captain()
	var site := get_node_or_null(rival_site)
	if site and site.has_signal("detonated"):
		site.detonated.connect(_on_detonated)


func _on_detonated(site_id: String) -> void:
	if site_id != "rival":
		return
	GameState.unlock_note("rival")
	if not GameState.has_flag(JEWEL_FLAG):
		GameState.add_item("jewel")
		GameState.set_flag(JEWEL_FLAG)
		GameState.flash_message("Der Kapitän drückt dir ein Juwel in die Hand.", 2.4)
	_slide_captain()


func _place_captain() -> void:
	if not GameState.has_flag("rival_rescued"):
		return
	var body := get_node_or_null(captain) as Node3D
	var spot := get_node_or_null(freed_spot) as Node3D
	if body == null or spot == null:
		return
	body.global_position = spot.global_position
	body.rotation = Vector3.ZERO


func _slide_captain() -> void:
	var body := get_node_or_null(captain) as Node3D
	var spot := get_node_or_null(freed_spot) as Node3D
	if body == null or spot == null:
		return
	body.rotation = Vector3.ZERO
	create_tween().tween_property(body, "global_position", spot.global_position, 1.1)
