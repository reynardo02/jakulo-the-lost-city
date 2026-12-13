extends Node
## Ablauf von Level 5. Betritt der Spieler die Höhle des Kapitäns, läuft einmal die Cutscene:
## Der Kapitän hat sich verirrt, ist vom Skorpion gestochen und gibt dem Spieler das Dynamit.
## Danach geht es durch die markierte Wand ins Labyrinth (Sprengwände: blast_wall.gd).

@export var cutscene: NodePath
@export var trigger: NodePath

const MET_FLAG := "l5_captain_met"

var _started := false


func _ready() -> void:
	# Die Schlinge aus Level 3 gehört dazu: damit schießt man die Skorpione ab.
	# Ein direkter Start im Editor (F6) hätte sie sonst nicht.
	if not GameState.has_item("sling"):
		GameState.add_item("sling")
	var area := get_node_or_null(trigger) as Area3D
	if area:
		area.body_entered.connect(_on_body_entered)
	# Nach einem Tod (Neuladen) hat der Spieler das Dynamit schon.
	if GameState.has_flag(MET_FLAG) and not GameState.has_item("dynamite"):
		GameState.add_item("dynamite")


func _on_body_entered(body: Node3D) -> void:
	if _started or not body.is_in_group("player") or GameState.has_flag(MET_FLAG):
		return
	_started = true
	var scene := get_node_or_null(cutscene)
	if scene == null or not scene.has_method("play"):
		give_dynamite()
		return
	scene.finished.connect(give_dynamite, CONNECT_ONE_SHOT)
	scene.play()


## Ende der Cutscene (auch beim Überspringen): Dynamit, Notizen, kurzer Hinweis.
func give_dynamite() -> void:
	if GameState.has_flag(MET_FLAG):
		return
	GameState.set_flag(MET_FLAG)
	if not GameState.has_item("dynamite"):
		GameState.add_item("dynamite")
	GameState.unlock_note("rival")
	GameState.unlock_note("dynamite")
	GameState.flash_message("Dynamit erhalten! %s halten = zielen, loslassen = werfen" % GameState.action_label("dynamite"), 4.0)
