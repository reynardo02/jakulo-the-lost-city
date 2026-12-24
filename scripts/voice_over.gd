extends Node
## Gesprochene Dialoge (Autoload "VoiceOver").
## Zu jeder vertonten Zeile gibt es eine Aufnahme unter assets/voice/<figur>/. Welche zu einem Text
## gehört, steht in voice_lines.gd (erzeugt von tools/voice/export_lines.py). Wer einen Untertitel
## zeigt, ruft play() mit demselben Text auf; ohne Aufnahme bleibt es still und die Länge ist 0.
## Es spricht immer nur eine Figur: Eine neue Zeile löst die alte ab.

const Lines := preload("res://scripts/voice_lines.gd")
const FOLDER := "res://assets/voice/"
## Methoden der Zeitleisten, die eine neue Zeile zeigen oder die alte ausblenden.
const CUES := [&"say", &"clear_text", &"villager_say", &"captain_map_line"]

var _player := AudioStreamPlayer.new()
var _left := 0.0
var _brackets := RegEx.create_from_string("\\s*\\([^)]*\\)")
var _spaces := RegEx.create_from_string("\\s+")


func _ready() -> void:
	# Im Laden ruht das Spiel, die Begrüßung soll trotzdem laufen (siehe play()).
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_player.bus = &"Voice"
	add_child(_player)
	get_tree().scene_changed.connect(stop)


func _process(delta: float) -> void:
	_left = maxf(_left - delta, 0.0)


## Spricht die Zeile und gibt ihre Länge in Sekunden zurück (0 = keine Aufnahme).
## `in_pause`: auch dann sprechen, wenn das Spiel gerade angehalten ist (Läden).
func play(text: String, in_pause := false) -> float:
	var path := path_of(text)
	if path == "":
		return 0.0
	var stream := load(path) as AudioStream
	if stream == null:
		return 0.0
	process_mode = Node.PROCESS_MODE_ALWAYS if in_pause else Node.PROCESS_MODE_PAUSABLE
	_player.stream = stream
	_player.play()
	_left = stream.get_length()
	return _left


## Für Meldungen wie 'James: „Na warte!“': spricht nur, was jemand sagt.
func play_message(text: String) -> float:
	return play(spoken_part(text))


func stop() -> void:
	_player.stop()
	_left = 0.0


## So lange spricht die aktuelle Zeile noch (Sekunden).
func left() -> float:
	return _left


## Spricht eine Zeile aus einer Zeitleiste. Ist die Aufnahme länger als der Platz bis zur nächsten
## Zeile, läuft die Zeitleiste (und damit die Kamera) so lange langsamer, dass sie genau passt.
func play_on_timeline(text: String, timeline: AnimationPlayer) -> void:
	var length := play(text)
	timeline.speed_scale = 1.0
	if length <= 0.0 or not timeline.is_playing():
		return
	var room := _next_cue(timeline) - timeline.current_animation_position
	timeline.speed_scale = clampf(room / (length + 0.1), 0.5, 1.0)


## Zeitpunkt der nächsten Zeile (oder des Ausblendens) in der laufenden Zeitleiste, sonst ihr Ende.
func _next_cue(timeline: AnimationPlayer) -> float:
	var anim := timeline.get_animation(timeline.current_animation)
	var now := timeline.current_animation_position + 0.05
	var next := anim.length
	for track in anim.get_track_count():
		if anim.track_get_type(track) != Animation.TYPE_METHOD:
			continue
		for key in anim.track_get_key_count(track):
			var time := anim.track_get_key_time(track, key)
			if time > now and time < next and anim.method_track_get_name(track, key) in CUES:
				next = time
	return next


## Aufnahme zu einem Text, "" wenn es keine gibt.
func path_of(text: String) -> String:
	var key := key_of(text)
	if key == "":
		return ""
	if Lines.EXACT.has(key):
		return FOLDER + Lines.EXACT[key] + ".ogg"
	for pattern: String in Lines.PATTERNS:
		if key.match(pattern):
			return FOLDER + Lines.PATTERNS[pattern] + ".ogg"
	return ""


## Text ohne Anführungszeichen, Klammern (Tastennamen) und Zeilenumbrüche.
func key_of(text: String) -> String:
	var key := _brackets.sub(text, "", true).replace("„", "").replace("“", "")
	return _spaces.sub(key, " ", true).strip_edges()


func spoken_part(text: String) -> String:
	var from := text.find("„")
	if from >= 0:
		return text.substr(from, text.rfind("“") - from + 1)
	var colon := text.find(": ")
	return text.substr(colon + 2) if colon >= 0 else text
