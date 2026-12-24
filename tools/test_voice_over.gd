extends SceneTree
## Vertonung: Gibt es zu jeder Dialogzeile eine Aufnahme, und laufen die Untertitel lang genug?
## godot --headless --fixed-fps 60 --path . -s res://tools/test_voice_over.gd

var failed := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		print("FEHLER: ", what)


func _run() -> void:
	await process_frame
	var voice := root.get_node("VoiceOver")
	var state := root.get_node("GameState")
	var settings := root.get_node("GameSettings")
	_check_files(voice)
	_check_scenes(voice)
	_check_keys(voice)
	await _check_messages(voice, state)
	await _check_cutscene(voice)
	check(AudioServer.get_bus_index("Voice") > 0, "Bus Voice fehlt")
	var before: float = settings.voice_volume
	settings.voice_volume = 0.0
	settings.call("_apply_audio")
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Voice")), "Regler auf 0 schaltet Stimmen stumm")
	check(not AudioServer.is_bus_mute(AudioServer.get_bus_index("Sounds")), "Effekte bleiben an")
	settings.voice_volume = before
	settings.call("_apply_audio")
	print("%d Prüfungen, %d Fehler" % [checks, failed])
	quit(1 if failed else 0)


## Jede Aufnahme lässt sich laden und ist weder leer noch endlos.
func _check_files(voice: Node) -> void:
	var lines: Script = load("res://scripts/voice_lines.gd")
	var all: Dictionary = lines.get_script_constant_map()["EXACT"].duplicate()
	all.merge(lines.get_script_constant_map()["PATTERNS"])
	for text: String in all:
		var stream := load("res://assets/voice/%s.ogg" % all[text]) as AudioStream
		check(stream != null, "Aufnahme fehlt: " + all[text])
		if stream:
			var length := stream.get_length()
			check(length > 0.25 and length < 2.0 + text.length() / 7.0, "Länge %.1f s passt nicht: %s" % [length, all[text]])


## Alle say()-Zeilen aus den Zeitleisten der Szenen sind vertont (Erzähltext ohne Sprecher bleibt stumm).
func _check_scenes(voice: Node) -> void:
	var expression := RegEx.create_from_string("\"args\": \\[\"([^\"]+)\", \"((?:[^\"\\\\]|\\\\.)+)\"\\],\\s*\"method\": &\"say\"")
	var found := 0
	for path in ["green_path", "level_3", "level_5", "prolog"]:
		var source := FileAccess.get_file_as_string("res://scenes/%s.tscn" % path)
		for hit in expression.search_all(source):
			found += 1
			check(voice.call("path_of", hit.get_string(2)) != "", "%s ohne Stimme: %s" % [path, hit.get_string(2)])
	check(found >= 25, "nur %d say-Zeilen in den Szenen gefunden" % found)


func _check_keys(voice: Node) -> void:
	check(voice.call("path_of", "Halte R2 zum Zielen und lass zum Schießen los. Für den ersten Sieg jeder Runde gibt es fünf Münzen.") != "", "Tastenname im Text")
	check(voice.call("path_of", "Nimm diese Maske. Setz sie auf, bevor du hineingehst (M).") != "", "Taste in Klammern")
	check(voice.call("path_of", "Der Aufzug ruckt an und fährt hinauf.") == "", "Hinweise bleiben stumm")
	check(voice.call("path_of", "") == "", "leerer Text bleibt stumm")
	for message in ["Treffer! James: „Na warte!“", "James (oben auf der Galerie): „Leo! Zäh bist du ja. Aber die Maschinen hier unten hören jetzt auf mich.“",
			"„Fremder! Hier oben – nimm die Liane!“\nAmaru aus dem Dorf hilft dir.", "James: Das Auge gehört mir!",
			"Gefangener: „Ich komme hier auch ohne dich heraus.“", "Prinzessin: „Noch 3 blaue Falter. Und nicht rennen, sonst fliegen sie weg!“"]:
		check(voice.call("path_of", voice.call("spoken_part", message)) != "", "Meldung ohne Stimme: " + message)


## Eine gesprochene Meldung bleibt mindestens so lange stehen, wie gesprochen wird.
func _check_messages(voice: Node, state: Node) -> void:
	state.call("flash_event", "James: „An den Ventilen hab ich auch gedreht. Und der Sand ist wie Wasser, nur schlimmer!“", 0.1)
	var length: float = voice.call("left")
	check(length > 1.0, "flash_event spricht")
	await create_timer(length * 0.8).timeout
	check(voice.call("left") > 0.0, "Stimme läuft bei 80 %")
	await create_timer(length * 0.2 + 0.5).timeout
	check(voice.call("left") == 0.0, "Stimme ist fertig")


## Zeitleiste mit zu kurzem Abstand: Die zweite Zeile wartet auf die erste, das Ende auf die zweite.
func _check_cutscene(voice: Node) -> void:
	var first := "Freunde? Du warst immer der Held, Leo. Jede Expedition, jede Zeitung, jeder Trinkspruch galt dir."
	var second := "Oh nein."
	var scene := Node3D.new()
	scene.set_script(load("res://scripts/cutscene.gd"))
	var cam := Camera3D.new()
	cam.name = "Camera"
	scene.add_child(cam)
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	scene.add_child(player)
	var anim := Animation.new()
	var track := anim.add_track(Animation.TYPE_METHOD)
	anim.track_set_path(track, NodePath("."))
	anim.track_insert_key(track, 0.1, {"method": &"say", "args": ["James", first]})
	anim.track_insert_key(track, 1.0, {"method": &"say", "args": ["Leo", second]})
	anim.length = 1.2
	var library := AnimationLibrary.new()
	library.add_animation(&"cutscene", anim)
	player.add_animation_library(&"", library)
	root.add_child(scene)
	var state := {"done": false}
	scene.connect("finished", func() -> void: state.done = true)
	scene.call("play")
	await create_timer(2.0).timeout
	var label: Control = scene.get("_caption")
	check(label != null and label.text == first, "erste Zeile steht noch, solange James spricht")
	var waited := 0.0
	while label and is_instance_valid(label) and label.text == first and waited < 20.0:
		await process_frame
		waited += 1.0 / 60.0
	check(is_instance_valid(label) and label.text == second, "danach kommt die zweite Zeile")
	check(voice.call("left") > 0.0 and not state.done, "Leo spricht noch zu Ende")
	await create_timer(voice.call("left") + 0.5).timeout
	check(state.done, "Cutscene ist zu Ende")
	# Überspringen bricht die Stimme ab
	scene.call("play")
	await create_timer(0.6).timeout
	check(voice.call("left") > 0.0, "Stimme läuft wieder")
	scene.call("_skip")
	check(voice.call("left") == 0.0, "Überspringen beendet die Stimme")
	scene.queue_free()
