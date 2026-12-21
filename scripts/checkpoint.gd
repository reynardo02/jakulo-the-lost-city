extends Node3D
## Im Editor bleibt der Mast zum Platzieren sichtbar. Im Spiel zählt nur die Area.
@export var checkpoint_id: String = ""

@onready var _area: Area3D = $Area
@onready var _spawn_point: Marker3D = $SpawnPoint


func _ready() -> void:
	hide()
	if checkpoint_id == "":
		checkpoint_id = str(get_path())
	_area.body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		GameState.set_checkpoint(checkpoint_id, _spawn_point.global_position)
