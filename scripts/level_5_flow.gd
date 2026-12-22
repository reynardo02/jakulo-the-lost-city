extends Node
## Ablauf von Level 5. Betritt der Spieler die Höhle des Kapitäns, läuft einmal die Cutscene
## (Paul 22.12.): Der Kapitän lehnt schwer verletzt an der Wand und gibt dem Spieler das Dynamit
## (und seine Grubenkarte, siehe `give_mine_map`). Er will vor dem Verräter warnen, doch bevor er
## den Namen sagen kann, trifft ihn ein Pfeil aus dem Dunkel. Man sieht nur einen Schatten
## im Gang, der verschwindet (scripts/captain_ambush.gd).
## Danach geht es durch die markierte Wand ins Labyrinth (Sprengwände: blast_wall.gd).

@export var cutscene: NodePath
@export var trigger: NodePath
## Knoten mit captain_ambush.gd (Pfeil, Schatten, Zusammensacken)
@export var ambush: NodePath
## Der Kapitän gibt außer dem Dynamit auch seine Grubenkarte (Vorschlag aus dem Akt-2-Plan).
## Aus = keine Karte, und die Zeile dazu entfällt in der Cutscene.
@export var give_mine_map := true
@export_multiline var mine_map_line := "Und nimm meine Karte von der Mine. Ich habe eingezeichnet, was ich gefunden habe."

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
	# Nach einem Tod (Neuladen) hat der Spieler das Dynamit schon, und der Kapitän ist tot.
	if GameState.has_flag(MET_FLAG):
		if not GameState.has_item("dynamite"):
			GameState.add_item("dynamite")
		if give_mine_map and not GameState.has_item("mine_map"):
			GameState.add_item("mine_map")
		_set_captain_dead.call_deferred()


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


## Von der Zeitleiste: die Zeile zur Grubenkarte, nur wenn es die Karte gibt.
func captain_map_line() -> void:
	var scene := get_node_or_null(cutscene)
	if give_mine_map and scene and scene.has_method("say"):
		scene.say("Kapitän", mine_map_line)


## Ende der Cutscene (auch beim Überspringen): Dynamit, Karte, Notizen, kurzer Hinweis.
func give_dynamite() -> void:
	_set_captain_dead()
	if GameState.has_flag(MET_FLAG):
		return
	GameState.set_flag(MET_FLAG)
	if not GameState.has_item("dynamite"):
		GameState.add_item("dynamite")
	if give_mine_map and not GameState.has_item("mine_map"):
		GameState.add_item("mine_map")
		GameState.unlock_note("mine_map")
	GameState.unlock_note("rival")
	GameState.unlock_note("dynamite")
	GameState.flash_message("Dynamit erhalten! %s halten = zielen, loslassen = werfen" % GameState.action_label("dynamite"), 4.0)


func _set_captain_dead() -> void:
	var node := get_node_or_null(ambush)
	if node and node.has_method("set_dead"):
		node.set_dead()
