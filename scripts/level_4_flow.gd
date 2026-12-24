extends Node
## Ablauf von Level 4. Am Eingang wartet der Dorfbewohner aus Level 2 und 3 und gibt in einer
## kurzen Cutscene ("Begruessung", cutscene.gd) seine Fackel. Sie ist dann noch aus, der Spieler
## zündet sie selbst an (Taste "torch").
## Die Trinkflasche bleibt Sache von GameState. Dieses Skript vergibt sie nicht.
## Nach dem Merge von PR #6 gilt: direktes Öffnen ab Level 3 (Index >= 2 in
## GameState.LEVELS) ruft grant_bottle(), ein Portal-Abschluss ohne Fund setzt
## _skip_debug_bottle und reicht die Flasche nicht nach. Level 4 steht in LEVELS.
##
## Die Cutscene läuft einmal: nach einem Tod hat der Spieler die Fackel schon (Flag bleibt).
## Ein Game Over im Hardmode setzt auf den Stand beim Betreten zurück (ohne Fackel und Flag), die Notiz
## "torch" bleibt aber. Dann gibt es die Fackel ohne Cutscene, aus.

const SEEN_FLAG := "l4_mouth_seen"
const FREED_FLAG := "villager_freed"

@export var greeting_cutscene: NodePath = ^"Begruessung"
@export var villager: NodePath = ^"Dorfbewohner"


func _ready() -> void:
	# Wer Level 3 geschafft hat, hat die Schlinge. Ein direkter Start im Editor
	# (F6) hat sie nicht, der Dunkelgang soll sie aber zeigen.
	if not GameState.has_item("sling"):
		GameState.add_item("sling")
	_play_villager_idle()
	if GameState.has_torch:
		GameState.set_flag(SEEN_FLAG)
		return
	if GameState.has_flag(SEEN_FLAG) or GameState.has_note("torch"):
		hand_over_torch()
		GameState.unlock_note("torch")
		return
	var cutscene := get_node_or_null(greeting_cutscene)
	if cutscene == null:
		hand_over_torch()
		_on_greeting_finished()
		return
	cutscene.finished.connect(_on_greeting_finished, CONNECT_ONE_SHOT)
	# Erst wenn Spieler und Kamera bereit sind.
	cutscene.play.call_deferred()


## Methoden-Spur der Cutscene (und Ersatz beim Überspringen): der Dorfbewohner gibt die
## Fackel. Sie brennt noch nicht. Die Notiz kommt erst nach der Cutscene (sonst blendet
## ihr Hinweis über die Untertitel).
func hand_over_torch() -> void:
	GameState.set_flag(SEEN_FLAG)
	GameState.grant_torch(false)


## Methoden-Spur der Cutscene: Zeile `index` des Dorfbewohners. Die erste hängt davon ab,
## ob der Spieler ihn in Level 2 befreit hat.
func villager_say(index: int) -> void:
	var freed := GameState.has_flag(FREED_FLAG)
	var lines: Array = [
		"Da bist du ja. Ich habe doch gesagt, wir sehen uns wieder." if freed
			else "Schau nicht so. Ich habe doch gesagt, wir sehen uns wieder.",
		"Hier, nimm meine Fackel. Sie geht nicht aus.",
		"Ich warte hier, unter der Erde kenne ich mich nicht aus.",
	]
	var cutscene := get_node_or_null(greeting_cutscene)
	if cutscene and index >= 0 and index < lines.size():
		cutscene.call("say", Decisions.VILLAGER_NAME, lines[index])


func _on_greeting_finished() -> void:
	hand_over_torch()
	GameState.unlock_note("torch")
	if not GameState.torch_on:
		GameState.flash_message("Die Fackel ist noch aus. Anzünden: %s" % GameState.action_label("torch"), 4.5)


func _play_villager_idle() -> void:
	var person := get_node_or_null(villager) as Node3D
	if person == null:
		return
	for p in person.find_children("*", "AnimationPlayer", true, false):
		var anim := p as AnimationPlayer
		if anim.has_animation(&"Idle"):
			anim.get_animation(&"Idle").loop_mode = Animation.LOOP_LINEAR
			anim.play(&"Idle")
		return
