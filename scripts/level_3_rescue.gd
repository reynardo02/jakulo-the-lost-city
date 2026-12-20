extends Node3D
## Level 3: Baro im Käfig, der geheime Pfad zum Dorf und der Gaspfad. Wurzel der Szene
## scenes/level3/rescue_paths.tscn (gebaut von tools/level3/build_rescue_paths.gd), hängt als
## Knoten "Ausbau" in level_3.tscn. Den Rest des Levels steuert scripts/level_3_flow.gd.
##
## Ablauf beim ersten Besuch:
## 1. Baro sitzt oben in der Krone in einem Käfig der feindlichen Dorfleute. Vor dem Kronenhebel
##    lässt er sich nicht befreien ("Erst der Hebel!").
## 2. Nach dem Hebel ruft er (Cutscene "BaroRuf", gestartet von level_3_flow.gd).
## 3. BENUTZEN am Käfig: Cutscene "BaroBefreiung". Der Käfig wird hochgezogen, Baro springt
##    hinaus und hinunter, der Spieler steht danach am Baumfuß. Baro wartet an den Ranken in der
##    linken Felswand (Flag "l3_baro_freed").
## 4. Kommt der Spieler zu ihm, zeigt er den geheimen Pfad (Cutscene "GeheimerPfad", Flag
##    "l3_secret_open"): Die Ranken fallen, dahinter liegt ein Felsgang mit drei Pfeilfallen
##    (scripts/dart_trap.gd), durch die man sich mit dem Schild den Weg freiblockt. Am Ende wartet
##    Baro neben dem Portal zum Weg ins Dorf.
## Der Gaspfad (rechte Felswand) ist von Anfang an offen, aber ohne Gasmaske (scripts/gas_zone.gd)
## kommt man nicht hinein. Dahinter liegt eine kleine Grotte mit Münzen.

const FREED := "l3_baro_freed"
const SECRET_OPEN := "l3_secret_open"
const FLOOD_STOPPED := "l3_flood_stopped"
const END_LINE := "l3_baro_end_line"
const CAGE_LIFT := 2.6   # so weit wird der Käfig am Seil hochgezogen (m)
const CHECKPOINT_END := "l3_ende"

@onready var baro: Node3D = $Baro
@onready var cage: Node3D = $Kaefig
@onready var caged_baro: Node3D = $Kaefig/BaroImKaefig
@onready var cage_talk: Area3D = $Kaefig/Riegel
@onready var curtain: Node3D = $GeheimerPfad/Ranken
@onready var curtain_body: StaticBody3D = $GeheimerPfad/Ranken/Sperre
@onready var curtain_trigger: Area3D = $GeheimerPfad/BaroZeigt
@onready var end_trigger: Area3D = $GeheimerPfad/BaroAmEnde
@onready var traps: Node = $GeheimerPfad/Fallen
@onready var spots: Node = $BaroPlaetze
@onready var cutscenes: Node = $Cutscenes

var _cage_y := 0.0
var _returning := false   # Rückkehr zum großen Baum: Baro ist längst frei, der Käfig leer


func _ready() -> void:
	_cage_y = cage.position.y
	var flow := get_parent().get_node_or_null("Ablauf")
	_returning = flow != null and bool(flow.get("return_mode"))
	cage_talk.connect("talked", _on_cage_talked)
	curtain_trigger.body_entered.connect(_on_curtain_trigger)
	end_trigger.body_entered.connect(_on_end_trigger)
	_apply_state()


## Stellt alles so hin, wie es zu den Flags passt (Laden, Neustart, übersprungene Cutscene).
func _apply_state() -> void:
	if _returning:
		# Bei der Rückkehr hängt der Käfig leer oben, Baro ist nicht da, der Pfad bleibt zu.
		caged_baro.visible = false
		cage.position.y = _cage_y + CAGE_LIFT
		cage_talk.set("enabled", false)
		_set_curtain(true)
		for trap in traps.get_children():
			trap.set("active", false)
		baro.hide()
		return
	var freed := GameState.has_flag(FREED)
	var open := GameState.has_flag(SECRET_OPEN)
	caged_baro.visible = not freed
	cage.position.y = _cage_y + (CAGE_LIFT if freed else 0.0)
	cage_talk.set("enabled", not freed)
	_set_curtain(not open)
	for trap in traps.get_children():
		trap.set("active", open)
	if open:
		_place_baro("Ende", "EndeBlick")
	elif freed:
		_place_baro("Vorhang", "VorhangBlick")
	else:
		baro.hide()


func _place_baro(spot: String, look: String) -> void:
	baro.call("place", (spots.get_node(spot) as Node3D).global_position,
		(spots.get_node(look) as Node3D).global_position)


func _set_curtain(closed: bool) -> void:
	curtain.visible = closed
	for shape in curtain_body.get_children():
		if shape is CollisionShape3D:
			(shape as CollisionShape3D).set_deferred("disabled", not closed)


# ---------- Käfig ----------

## Nach dem Kronenhebel (level_3_flow.gd): Baro ruft aus dem Käfig. `done` läuft danach.
func call_from_cage(done: Callable) -> void:
	if _returning or GameState.has_flag(FREED):
		done.call()
		return
	var scene := cutscenes.get_node("BaroRuf")
	scene.finished.connect(func() -> void:
		cage_talk.call("refresh")
		done.call(), CONNECT_ONE_SHOT)
	scene.call("play")


func _on_cage_talked() -> void:
	if _returning or GameState.has_flag(FREED):
		return
	if not GameState.has_flag(FLOOD_STOPPED):
		GameState.flash_message("„Erst der Hebel! Sonst ertrinken wir beide in diesem Käfig!“", 3.0)
		return
	cage_talk.set("enabled", false)
	var scene := cutscenes.get_node("BaroBefreiung")
	scene.finished.connect(_on_freed, CONNECT_ONE_SHOT)
	scene.call("play")


## Methoden-Spur: Der Riegel springt auf, der Käfig fährt am Seil nach oben.
func lift_cage() -> void:
	create_tween().tween_property(cage, "position:y", _cage_y + CAGE_LIFT, 1.6) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Methoden-Spur: Baro steht frei auf dem Ast (der Käfig-Baro verschwindet).
func baro_out() -> void:
	caged_baro.hide()
	var from := caged_baro.global_position
	baro.call("place", from, (spots.get_node("Ausstieg") as Node3D).global_position)
	baro.call("leap", (spots.get_node("Ausstieg") as Node3D).global_position, 0.7, 1.0)


## Methoden-Spur: Baro springt hinunter in die Tiefe.
func baro_jump_down() -> void:
	baro.call("leap", (spots.get_node("Sprungziel") as Node3D).global_position, 1.6, 2.5)


## Methoden-Spur: Schnitt nach unten. Spieler am Baumfuß, Baro daneben.
func to_tree_base() -> void:
	_move_player(spots.get_node("SpielerBaumfuss") as Node3D)
	_place_baro("Baumfuss", "SpielerBaumfuss")


## Methoden-Spur: Baro trabt zu den Ranken in der linken Felswand.
func baro_to_curtain() -> void:
	baro.call("walk", (spots.get_node("Vorhang") as Node3D).global_position, 3.3, 2.2)


func _on_freed() -> void:
	GameState.set_flag(FREED)
	GameState.unlock_note("baro_cage")
	var spawn := spots.get_node("SpielerBaumfuss") as Node3D
	if GameState.checkpoint_id != CHECKPOINT_END:
		_move_player(spawn)
		GameState.set_checkpoint(CHECKPOINT_END, spawn.global_position)
	_apply_state()
	GameState.flash_message("Folge Baro zur Felswand!", 3.0)


func _move_player(spawn: Node3D) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	if player.get("current_vine") != null:
		player.current_vine.detach()
		player.current_vine = null
	player.global_position = spawn.global_position
	player.rotation.y = spawn.global_rotation.y
	if player is CharacterBody3D:
		(player as CharacterBody3D).velocity = Vector3.ZERO
	if "air_momentum" in player:
		player.set("air_momentum", Vector3.ZERO)
	if "jump_time" in player:
		player.set("jump_time", -1.0)
	var pivot := player.get_node_or_null("CameraPivot") as Node3D
	if pivot:
		pivot.rotation.y = 0.0
	var visuals := player.get_node_or_null("visuals") as Node3D
	if visuals:
		visuals.global_rotation.y = spawn.global_rotation.y


# ---------- Geheimer Pfad ----------

func _on_curtain_trigger(body: Node3D) -> void:
	if _returning or not body.is_in_group("player") or not GameState.has_flag(FREED) or GameState.has_flag(SECRET_OPEN):
		return
	var scene := cutscenes.get_node("GeheimerPfad")
	if scene.get("is_playing"):
		return
	scene.finished.connect(_on_path_shown, CONNECT_ONE_SHOT)
	scene.call("play")


## Methoden-Spur: Baro reißt die Ranken herunter.
func open_curtain() -> void:
	var tween := create_tween()
	tween.tween_property(curtain, "scale", Vector3(1.0, 0.05, 1.0), 0.6) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_callback(_set_curtain.bind(false))
	tween.tween_callback(func() -> void: curtain.scale = Vector3.ONE)


## Methoden-Spur: Baro läuft in den Felsgang voraus.
func baro_into_path() -> void:
	baro.call("run_off", (spots.get_node("PfadInnen") as Node3D).global_position, 2.0)


func _on_path_shown() -> void:
	GameState.set_flag(SECRET_OPEN)
	_apply_state()
	GameState.flash_message("Pfeilfallen! %s halten und den Pfeilen entgegengehen." % GameState.action_label("block"), 4.5)


func _on_end_trigger(body: Node3D) -> void:
	if _returning or not body.is_in_group("player") or not GameState.has_flag(SECRET_OPEN) or GameState.has_flag(END_LINE):
		return
	GameState.set_flag(END_LINE)
	GameState.flash_message("Baro: „Siehst du? Kein Kratzer. Na gut, ein paar.\nHinter dem Portal geht es zum Dorf der Prinzessin. Ich bin direkt hinter dir!“", 5.5)
