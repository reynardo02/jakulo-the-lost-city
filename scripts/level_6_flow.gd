extends Node
## Figuren auf der Aussicht hängen an den Flags aus Level 2 und Level 5.
## Das Dynamit aus Level 5 hat man hier immer (Schamanenhöhle).
## Die Flasche wird hier nicht angefasst (siehe level_4_flow.gd).

@export var villager: NodePath
@export var captain: NodePath


func _ready() -> void:
	# Das Dynamit aus Level 5 öffnet die Höhle des Schamanen (Geröll mit rotem Kreuz).
	# Ein direkter Start im Editor (F6) hätte es sonst nicht.
	if not GameState.has_item("dynamite"):
		GameState.add_item("dynamite")
	var person := get_node_or_null(villager) as Node3D
	if person:
		person.visible = GameState.has_flag("villager_freed")
	person = get_node_or_null(captain) as Node3D
	if person:
		person.visible = GameState.has_flag("rival_rescued")
