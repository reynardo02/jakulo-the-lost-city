extends Node3D
## Grundgerüst für Cutscenes.
## Eine Cutscene ist eine Szene mit diesem Script, einer eigenen Kamera ("Camera") und einem
## AnimationPlayer als Zeitleiste. Die Animation `animation` bewegt die Kamera und ruft über
## Methoden-Spuren Funktionen auf – hier z. B. say() für Untertitel oder Methoden anderer
## Knoten im Level (Pfad relativ zu diesem Knoten).
##
## play() sperrt die Steuerung des Spielers, blendet schwarze Balken ein, spielt die Zeitleiste
## ab und gibt danach alles wieder frei. Mit Halten von X lässt sie sich überspringen.
## Wer auf das Ende reagieren muss (auch beim Überspringen), hängt sich an `finished`.

signal started
signal finished

@export var animation: StringName = &"cutscene"
@export var skippable: bool = true
@export var bar_height: float = 90.0   ## Höhe der schwarzen Balken oben und unten

@onready var _camera: Camera3D = $Camera
const PageNote := preload("res://scripts/page_note.gd")

@onready var _anim: AnimationPlayer = $AnimationPlayer

var is_playing := false

var _player: Node3D
var _previous_camera: Camera3D
var _ui: CanvasLayer
var _caption: PageNote


## Startet die Cutscene. Kehrt sofort zurück; das Ende meldet das Signal `finished`.
func play() -> void:
	if is_playing:
		return
	is_playing = true
	_player = get_tree().get_first_node_in_group("player")
	if is_instance_valid(_player):
		_player.set_physics_process(false)   # keine Steuerung; Wachen ignorieren ihn so lange
		if _player is CharacterBody3D:
			(_player as CharacterBody3D).velocity = Vector3.ZERO
		if _player.has_method("reset_to_idle"):
			_player.call("reset_to_idle")
	GameState.show_message("")
	_previous_camera = get_viewport().get_camera_3d()
	_camera.make_current()
	_build_ui()
	started.emit()
	VoiceOver.stop()   # ein Zuruf von vorher soll die erste Zeile nicht aufhalten
	_anim.speed_scale = 1.0
	_anim.play(animation)
	await _anim.animation_finished
	await _finish_line()   # die letzte Zeile ausreden lassen
	_end()


func _skip() -> void:
	if is_playing and skippable:
		_anim.stop()
		_end()


func _end() -> void:
	if not is_playing:
		return
	is_playing = false
	VoiceOver.stop()
	if is_instance_valid(_previous_camera):
		_previous_camera.make_current()
	if is_instance_valid(_player):
		_player.set_physics_process(true)
	if _ui:
		_ui.queue_free()
		_ui = null
	finished.emit()


# ---------- für Methoden-Spuren der Zeitleiste ----------

## Zeigt eine Zeile Untertitel und spricht sie. Leerer Sprecher = Erzähltext.
## Ist die Aufnahme zu lang für ihren Platz, läuft die Zeitleiste langsamer; reicht auch das nicht,
## wartet sie, bis die Figur fertig ist.
func say(speaker: String, text: String) -> void:
	if VoiceOver.left() > 0.05 and _anim.is_playing():
		_anim.pause()
		await _finish_line()
		if not is_playing:
			return   # inzwischen übersprungen
		_anim.play()
	if _ui:
		_caption.show_line(speaker, text)
		VoiceOver.play_on_timeline(text, _anim)


func _finish_line() -> void:
	while is_playing and VoiceOver.left() > 0.0:
		await get_tree().process_frame


func clear_text() -> void:
	say("", "")


# ---------- Balken und Untertitel ----------

func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 15
	add_child(_ui)
	for top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		bar.custom_minimum_size = Vector2(0, bar_height)
		if not top:
			bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
		bar.size.y = bar_height
		_ui.add_child(bar)

	var box := PageNote.bottom_stack(56)
	_ui.add_child(box)
	_caption = PageNote.new(27)
	box.add_child(_caption)

	if skippable:
		var skip := preload("res://scripts/cutscene_skip.gd").new()
		skip.requested.connect(_skip)
		_ui.add_child(skip)
