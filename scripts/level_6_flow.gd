extends Node
## Figuren auf der Aussicht hängen an den Flags aus Level 2 und Level 5.
## Die Flasche wird hier nicht angefasst (siehe level_4_flow.gd).

@export var villager: NodePath
@export var captain: NodePath


func _ready() -> void:
	var person := get_node_or_null(villager) as Node3D
	if person:
		person.visible = GameState.has_flag("villager_freed")
	person = get_node_or_null(captain) as Node3D
	if person:
		person.visible = GameState.has_flag("rival_rescued")
