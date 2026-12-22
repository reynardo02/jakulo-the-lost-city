extends Node
## Ablauf von Level 3 (Sumpf und der große Baum). Hängt als Knoten "Ablauf" im Level.
##
## 1. Betritt der Spieler die Lichtung (ClearingTrigger), läuft die Flut-Cutscene: Eine Wache
##    legt am Rand der Lichtung einen Hebel um, die Schleuse öffnet sich. Danach gilt der
##    Checkpoint "l3_flut" und das Wasser (rising_water.gd) beginnt zu steigen.
## 2. Oben in der Krone legt der Spieler den Hebel um (CrownLever): Das Wasser sinkt, die
##    Abschluss-Cutscene zeigt den Dorfbewohner aus Level 2 am Fuß des Baums und den
##    freigespülten Höhleneingang. Danach übernimmt der Spieler am Baumfuß.
##
## Der Zustand hängt am Checkpoint, damit er nach einem Tod (Level lädt neu) stimmt:
## Ab "l3_flut" ist die Schleuse offen und die Cutscene läuft nicht noch einmal,
## bei "l3_ende" ist die Flut gestoppt. Alte Abstiegs-Checkpoints werden migriert.
## Hat der Spieler den Dorfbewohner in Level 2 befreit (Flag "villager_freed"), ist er am Ende
## freundlicher. Optional kann er beim Aufstieg mit einer Liane helfen (helper_vine, helper_area).
##
## Rückkehr (return_mode, Pauls Wunsch vom 20.12.): Sonne statt Regen, keine Flut. Auf der
## Lichtung ruft die Wache "Schaltet ihn aus, bevor er den Geheimweg findet!" und rennt weg.
##
## Erster Besuch (Pauls Plan vom 19.12.): Der Höhleneingang ist noch nicht zu sehen. Nach dem
## Kronenhebel ruft Baro aus seinem Käfig in der Krone; er zeigt nach der Befreiung den geheimen
## Pfad zum Dorf (scripts/level_3_rescue.gd, Knoten "Ausbau"). Erst ab dem zweiten Besuch
## (GameState.visit_count) liegen Höhleneingang, Portal zu Level 4 und Dorfbewohner da, und der
## Hebel startet wie bisher die Abschluss-Cutscene mit dem Dorfbewohner.

const FLOOD_CHECKPOINT := "l3_flut"
const FLOODED_CHECKPOINTS := ["l3_flut", "l3_wurzeln", "l3_stamm", "l3_krone"]
const END_CHECKPOINT := "l3_ende"
const LEGACY_DESCENT_CHECKPOINT := "l3_abstieg"
const CAGE_CHECKPOINT := "l3_kaefig"     # oben in der Krone nach dem Hebel (erster Besuch)
const PATH_CHECKPOINT := "l3_pfad"       # im geheimen Pfad
const DONE_CHECKPOINTS := [END_CHECKPOINT, LEGACY_DESCENT_CHECKPOINT, CAGE_CHECKPOINT, PATH_CHECKPOINT]
const LEVEL_ID := "level_3"
const CAVE_FROM_VISIT := 2               # ab diesem Besuch ist der Weg zur Höhle zu sehen
const DONE_FLAG := "l3_flood_stopped"
const FREED_FLAG := "villager_freed"
const GUARD_CALLED_FLAG := "l3r_guard_called"   # Rückkehr: die Wache hat schon gerufen
const GUARD_LINE := "Schaltet ihn aus, bevor er den Geheimweg findet! Macht schnell!"
const CUTSCENE := preload("res://scripts/cutscene.gd")

@export var water: NodePath
@export var clearing_trigger: NodePath
@export var flood_cutscene: NodePath
@export var end_cutscene: NodePath
@export var guard: NodePath             ## Wache am Schleusenhebel
@export var sluice_lever: NodePath      ## lever.gd am Rand der Lichtung
@export var sluice_gate: NodePath       ## Schleusentor (fährt nach oben)
@export var sluice_water: NodePath      ## Wasserfall aus der Schleuse (erst sichtbar, wenn offen)
@export var crown_lever: NodePath       ## lever.gd oben in der Krone
@export var villager: NodePath
@export var cave_block: NodePath        ## Schlamm vor dem Höhleneingang
@export var helper_vine: NodePath
@export var helper_area: NodePath       ## hier ruft der Dorfbewohner beim Aufstieg
@export var flood_spawn: NodePath       ## Marker3D: Startpunkt nach der Flut-Cutscene
@export var end_spawn: NodePath         ## Marker3D: Startpunkt nach dem Abschluss
@export var rescue: NodePath            ## scripts/level_3_rescue.gd (Baro, geheimer Pfad, Gaspfad)
@export var cave_nodes: Array[NodePath] = []   ## Höhleneingang samt Portal: beim ersten Besuch entfernt
@export var crown_spawn: NodePath       ## Marker3D: Startpunkt in der Krone nach dem Hebel
@export var rain: NodePath              ## scripts/rain.gd: hört auf, sobald der Kronenhebel umgelegt ist
## Rückkehr zum großen Baum (scenes/level_3_return.tscn, eigenes Level nach der Schwefelklamm):
## Höhleneingang und Dorfbewohner sind da, der Kronenhebel startet die alte Abschluss-Cutscene,
## Baro ist nicht mehr im Käfig. Die Gegner (Bogenschützen statt Affen) setzt
## scripts/tree_return.gd ein.
@export var return_mode: bool = false
## Zum Ausprobieren im Editor: so tun, als wäre das der n-te Besuch (0 = echt zählen).
@export var debug_visit: int = 0

var _sluice_open := false
var _ended := false
var _gate_closed_y := 0.0
var _gate_tween: Tween
var _visit := 1


## Ist der Weg zur Höhle schon zu sehen? Erst ab dem zweiten Besuch des Levels.
func cave_visible() -> bool:
	return return_mode or _visit >= CAVE_FROM_VISIT


func _ready() -> void:
	_visit = debug_visit if debug_visit > 0 else GameState.visit_count(LEVEL_ID)
	_gate_closed_y = (get_node(sluice_gate) as Node3D).position.y
	if not cave_visible():
		for path in cave_nodes:
			var node := get_node_or_null(path)
			if node:
				node.queue_free()
	var checkpoint := GameState.checkpoint_id
	var done := checkpoint in DONE_CHECKPOINTS
	if not done:
		GameState.set_flag(DONE_FLAG, false)   # z. B. beim erneuten Spielen des Levels
	if return_mode:
		_ready_return(done)
	elif checkpoint in FLOODED_CHECKPOINTS or done:
		_open_sluice_now()
	else:
		(get_node(clearing_trigger) as Area3D).body_entered.connect(_on_clearing_entered)
	if done:
		_stop_rain(0.0)
		_show_ending_state()
		(get_node(crown_lever) as Node).call("pull", false)
		(get_node(water) as Node).call("drain_now")
		if checkpoint == LEGACY_DESCENT_CHECKPOINT:
			_on_end_cutscene_finished.call_deferred()
	else:
		(get_node(villager) as Node3D).hide()
		(get_node(crown_lever) as Node).connect("pulled", _on_crown_lever_pulled)

	var freed := GameState.has_flag(FREED_FLAG)
	var vine := get_node_or_null(helper_vine)
	if vine and not freed:
		vine.queue_free()
	var area := get_node_or_null(helper_area) as Area3D
	if area and freed and not done:
		area.body_entered.connect(_on_helper_area_entered)
	_play_villager_idle()


# ---------- Rückkehr: keine Flut, die Wache ruft ----------

## Bei der Rückkehr scheint die Sonne: kein Regen, kein steigendes Wasser, die Schleuse bleibt
## zu. Statt der Flut-Cutscene ruft die Wache am Schleusenhebel ihre Bogenschützen.
func _ready_return(done: bool) -> void:
	_stop_rain(0.0)
	var w := get_node(water)
	w.set("checkpoint_ids", PackedStringArray())   # kein Abschnitt lässt das Wasser steigen
	w.call("drain_now")
	_drop_water_line()
	if done or GameState.has_flag(GUARD_CALLED_FLAG):
		(get_node(guard) as Node3D).hide()
	else:
		(get_node(clearing_trigger) as Area3D).body_entered.connect(_on_clearing_entered_return)


## Bei der Rückkehr gibt es keine Flut: Die Zeile „das Wasser fließt ab“ fällt aus der
## Abschluss-Cutscene. Animation und Bibliothek werden kopiert, damit level_3.tscn
## (gleiche Ressource) seine Zeile behält.
func _drop_water_line() -> void:
	var cut := get_node_or_null(end_cutscene)
	var player := cut.get_node_or_null("AnimationPlayer") as AnimationPlayer if cut else null
	if player == null:
		return
	var anim_name := StringName(cut.get("animation"))
	var lib_name := player.find_animation_library(player.get_animation(anim_name))
	var lib := player.get_animation_library(lib_name).duplicate() as AnimationLibrary
	var anim := player.get_animation(anim_name).duplicate() as Animation
	for t in anim.get_track_count():
		if anim.track_get_type(t) != Animation.TYPE_METHOD:
			continue
		for k in range(anim.track_get_key_count(t) - 1, -1, -1):
			var args: Array = anim.method_track_get_params(t, k)
			if args.size() >= 2 and String(args[1]).contains("Wasser"):
				anim.track_remove_key(t, k)
	var key := String(anim_name).trim_prefix(String(lib_name) + "/")
	lib.remove_animation(key)
	lib.add_animation(key, anim)
	player.remove_animation_library(lib_name)
	player.add_animation_library(lib_name, lib)


func _on_clearing_entered_return(body: Node3D) -> void:
	if not body.is_in_group("player") or GameState.has_flag(GUARD_CALLED_FLAG):
		return
	GameState.set_flag(GUARD_CALLED_FLAG)
	(get_node(clearing_trigger) as Area3D).body_entered.disconnect(_on_clearing_entered_return)
	var g := get_node(guard) as Node3D
	await _shout(g, [["Wache", GUARD_LINE]])
	# Sie rennt zum Baum davon, die Bogenschützen übernehmen.
	var tween := create_tween()
	tween.tween_property(g, "global_position", g.global_position + Vector3(-4.0, 0, -12.0), 3.0)
	tween.tween_callback(g.hide)
	g.look_at(g.global_position + Vector3(-4.0, 0, -12.0), Vector3.UP, true)
	_play_animation(g, &"Walk")


## Kurze Untertitel-Szene über die Schulter des Spielers auf `actor` (wie die Dorfgespräche).
func _shout(actor: Node3D, lines: Array) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var scene := Node3D.new()
	scene.name = "WacheRuft"
	scene.set_script(CUTSCENE)
	var cam := Camera3D.new()
	cam.name = "Camera"
	cam.fov = 50.0
	scene.add_child(cam)
	var anim_player := AnimationPlayer.new()
	anim_player.name = "AnimationPlayer"
	scene.add_child(anim_player)
	var anim := Animation.new()
	var track := anim.add_track(Animation.TYPE_METHOD)
	anim.track_set_path(track, NodePath("."))
	var t := 0.2
	for line in lines:
		anim.track_insert_key(track, t, {"method": &"say", "args": [line[0], line[1]]})
		t += clampf(1.6 + String(line[1]).length() / 17.0, 3.0, 8.0)
	anim.track_insert_key(track, t - 0.1, {"method": &"clear_text", "args": []})
	anim.length = t
	var library := AnimationLibrary.new()
	library.add_animation(&"cutscene", anim)
	anim_player.add_animation_library(&"", library)
	get_parent().add_child(scene)
	var a := actor.global_position
	var p := player.global_position
	var to_player := Vector3(p.x - a.x, 0, p.z - a.z)
	if to_player.length() < 0.1:
		to_player = Vector3.BACK
	to_player = to_player.normalized()
	var side := Vector3.UP.cross(to_player)
	# Die Wache steht weit weg am Schleusenhebel: Kamera ein paar Meter vor ihr, leicht seitlich.
	var dist := minf(Vector2(p.x - a.x, p.z - a.z).length(), 5.0)
	cam.global_position = a + to_player * dist + side * 1.2 + Vector3.UP * 1.8
	cam.look_at(a + Vector3.UP * 1.4)
	# Die Wache dreht sich zum Spieler und ruft
	actor.look_at(Vector3(p.x, a.y, p.z), Vector3.UP, true)
	scene.call("play")
	await scene.finished
	scene.queue_free()


# ---------- Flut ----------

func _on_clearing_entered(body: Node3D) -> void:
	if _sluice_open or not body.is_in_group("player"):
		return
	_sluice_open = true   # Trigger nur einmal
	GameState.unlock_note("big_tree")
	var cutscene := get_node(flood_cutscene)
	cutscene.finished.connect(_on_flood_cutscene_finished, CONNECT_ONE_SHOT)
	cutscene.play()


## Methoden-Spur der Flut-Cutscene: Die Wache legt den Hebel um.
func pull_sluice_lever() -> void:
	(get_node(sluice_lever) as Node).call("pull")


## Methoden-Spur der Flut-Cutscene: Das Tor fährt hoch, das Wasser schießt herein.
func open_sluice() -> void:
	var gate := get_node(sluice_gate) as Node3D
	if gate.has_meta("opened"):
		return
	gate.set_meta("opened", true)
	var rain_node := get_node_or_null(rain)
	if rain_node:
		create_tween().tween_property(rain_node, "amount_ratio", 1.0, 2.4)
	create_tween().tween_property(gate, "position:y", gate.position.y + 3.4, 1.2) \
		.set_trans(Tween.TRANS_SINE)
	var fall := get_node(sluice_water) as Node3D
	fall.show()
	fall.scale = Vector3(1, 0.05, 1)
	create_tween().tween_property(fall, "scale", Vector3.ONE, 0.8)


## Methoden-Spur der Flut-Cutscene: Die Wache läuft davon.
func guard_leave() -> void:
	var g := get_node(guard) as Node3D
	var tween := create_tween()
	tween.tween_property(g, "rotation:y", 0.0, 0.3)
	tween.tween_property(g, "position", g.position + Vector3(1.5, 0, 9.0), 3.0)
	tween.tween_callback(g.hide)
	_play_animation(g, &"Walk")


func _on_flood_cutscene_finished() -> void:
	_open_sluice_now()
	GameState.set_checkpoint(FLOOD_CHECKPOINT, (get_node(flood_spawn) as Node3D).global_position)
	GameState.flash_event("Das Wasser steigt!\nSchnell zum großen Baum!", 3.5)


## Endzustand der Flut-Cutscene ohne Animation (nach dem Überspringen oder einem Neustart).
func _open_sluice_now() -> void:
	_sluice_open = true
	(get_node(sluice_lever) as Node).call("pull", false)
	var gate := get_node(sluice_gate) as Node3D
	if not gate.has_meta("opened"):
		gate.set_meta("opened", true)
	var rain_node := get_node_or_null(rain)
	if rain_node:
		create_tween().tween_property(rain_node, "amount_ratio", 1.0, 2.4)
		gate.position.y += 3.4
	var fall := get_node(sluice_water) as Node3D
	fall.show()
	fall.scale = Vector3.ONE
	(get_node(guard) as Node3D).hide()


# ---------- Aufstieg ----------

func _on_helper_area_entered(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	(get_node(helper_area) as Area3D).body_entered.disconnect(_on_helper_area_entered)
	GameState.flash_event("„Fremder! Hier oben – nimm die Liane!“\n%s aus dem Dorf hilft dir." % Decisions.VILLAGER_NAME, 4.0)


# ---------- Abschluss ----------

func _on_crown_lever_pulled() -> void:
	if _ended:
		return
	_ended = true
	GameState.set_flag(DONE_FLAG)
	var gate := get_node(sluice_gate) as Node3D
	_gate_tween = create_tween()
	_gate_tween.tween_property(gate, "position:y", _gate_closed_y, 1.4)
	(get_node(sluice_water) as Node3D).hide()
	(get_node(water) as Node).call("recede")
	_stop_rain(4.0)
	if not cave_visible():
		# Erster Besuch: Baro ruft aus dem Käfig, der Spieler bleibt oben in der Krone.
		get_node(rescue).call("call_from_cage", func() -> void:
			GameState.set_checkpoint(CAGE_CHECKPOINT, (get_node(crown_spawn) as Node3D).global_position)
			GameState.flash_event("Das Wasser sinkt.\nBaro sitzt im Käfig neben dir!", 3.0))
		return
	var cutscene := get_node(end_cutscene)
	cutscene.finished.connect(_on_end_cutscene_finished, CONNECT_ONE_SHOT)
	cutscene.play()


## Der Regen hört auf (nach dem Kronenhebel bleibt es trocken, auch nach einem Neustart
## an einem späteren Checkpoint). `fade` = Sekunden zum Ausblenden, 0 = sofort.
func _stop_rain(fade: float) -> void:
	var node := get_node_or_null(rain)
	if node and node.has_method("stop"):
		node.call("stop", fade)


## Methoden-Spur der Abschluss-Cutscene: Schnitt nach unten. Wasser weg, Dorfbewohner da,
## Höhle frei. Der Spieler wird während des Kameraschnitts zum Baumfuß versetzt.
func show_ending() -> void:
	(get_node(water) as Node).call("drain_now")
	_show_ending_state()
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var spawn := get_node(end_spawn) as Node3D
	if player:
		if player.get("current_vine") != null:
			player.current_vine.detach()
			player.current_vine = null
		player.global_position = spawn.global_position
		player.rotation.y = spawn.global_rotation.y
		player.velocity = Vector3.ZERO
		player.air_momentum = Vector3.ZERO
		player.jump_time = -1.0
		player.get_node("CameraPivot").rotation.y = 0.0
		player.get_node("visuals").global_rotation.y = spawn.global_rotation.y


## Methoden-Spur der Abschluss-Cutscene: Zeile `index` des Dorfbewohners. Der Text hängt
## davon ab, ob der Spieler ihn in Level 2 befreit hat.
func villager_say(index: int) -> void:
	var freed := GameState.has_flag(FREED_FLAG)
	var lines: Array = [
		"Du hast mich im Dorf befreit – und ich halte mein Wort." if freed
			else "Du … du hast mich im Käfig sitzen lassen. Ich kam auch allein heraus.",
		"Das Wasser hat zwischen den Wurzeln einen alten Gang freigespült." if freed
			else "Trotzdem: Zwischen den Wurzeln liegt jetzt ein Gang frei.",
		"Er führt tief unter den Dschungel. Dort beginnt der Weg zur Stadt. Viel Glück!" if freed
			else "Geh schon. Was dich da unten erwartet, ist nicht mehr meine Sache.",
		# Beide Wege: Er kündigt das Wiedersehen in Level 4 an (dort gibt er die Fackel).
		"Wir sehen uns wieder, Fremder. Darauf kannst du dich verlassen." if freed
			else "Aber glaub nicht, dass du mich los bist. Wir sehen uns wieder.",
	]
	if return_mode:
		lines[1] = "Hörst du das? Hinter den Wurzeln antwortet etwas aus der Tiefe."
		lines[2] = "Die Stufen führen in die Dunkelheit. Warte unten auf mein Licht!"
		if index == 1:
			var echo := AudioStreamPlayer3D.new()
			echo.stream = preload("res://assets/music/sounds/rumble.wav")
			echo.bus = &"Sounds"
			echo.pitch_scale = 0.68
			echo.volume_db = -6
			get_node("../Abschluss/MagicPortal").add_child(echo)
			echo.finished.connect(echo.queue_free)
			echo.play()
	var cutscene := get_node(end_cutscene)
	if index >= 0 and index < lines.size():
		cutscene.call("say", Decisions.VILLAGER_NAME, lines[index])


func _on_end_cutscene_finished() -> void:
	show_ending()
	GameState.set_checkpoint(END_CHECKPOINT, (get_node(end_spawn) as Node3D).global_position)
	GameState.flash_event("Der Höhleneingang ist frei.", 3.0)


func _show_ending_state() -> void:
	GameState.set_flag(DONE_FLAG)
	if _gate_tween:
		_gate_tween.kill()
	(get_node(sluice_gate) as Node3D).position.y = _gate_closed_y
	(get_node(sluice_water) as Node3D).hide()
	# Der Dorfbewohner zeigt den Höhleneingang erst, wenn man zurückkehrt.
	(get_node(villager) as Node3D).visible = cave_visible()
	var block := get_node_or_null(cave_block) as Node3D
	if block:
		block.queue_free()


func _play_villager_idle() -> void:
	_play_animation(get_node(villager) as Node3D, &"Idle")


func _play_animation(model: Node3D, animation: StringName) -> void:
	for p in model.find_children("*", "AnimationPlayer", true, false):
		var anim := p as AnimationPlayer
		if anim.has_animation(animation):
			anim.get_animation(animation).loop_mode = Animation.LOOP_LINEAR
			anim.play(animation)
		return
