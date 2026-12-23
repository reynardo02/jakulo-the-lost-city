extends Node
## Blendet die Figur aus, wenn die Kamera ihr zu nahe kommt. Mit dem Rücken zur Wand schiebt der
## Federarm die Kamera bis in den Kopf, dann sah man das Gesicht von innen (Paul, 23.12.).
## Hängt als Kind "KameraNah" am Spieler. Nur die Darstellung ändert sich, nicht `visible`:
## Das setzen Szenen selbst.

## Näher als HIDE_AT (m) ist die Figur ganz weg, weiter als SHOW_AT ganz da.
const HIDE_AT := 0.8
const SHOW_AT := 1.0

var fade := 0.0
@onready var _player := get_parent() as Node3D
@onready var _arm := _player.get_node("CameraPivot/SpringArm3D") as SpringArm3D
@onready var _camera := _arm.get_node("Camera3D") as Camera3D


func _ready() -> void:
	process_priority = 100   # nach der Kamerasteuerung


func _process(_delta: float) -> void:
	var want := 0.0
	if _camera.is_current():
		var distance := _camera.global_position.distance_to(_arm.global_position)
		want = 1.0 - smoothstep(HIDE_AT, SHOW_AT, distance)
	if want == 0.0 and fade == 0.0:
		return
	fade = want
	# Jedes Mal neu suchen: Fackel, Schild und Maske kommen und gehen.
	for mesh: GeometryInstance3D in _player.find_children("*", "GeometryInstance3D", true, false):
		mesh.transparency = fade
