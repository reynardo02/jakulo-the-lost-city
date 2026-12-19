@tool
extends AnimatableBody3D
## Schwebende Steinplattform (Vergessener Tempel). Schwebt ruhig auf und ab und kann
## zusätzlich zwischen Start und `travel` (relativ, im Elternraum) hin und her gleiten.
## Wer darauf steht, fährt mit (AnimatableBody3D mit sync_to_physics).
##
## Bewegung hängt nur an der Zeit seit Levelstart plus `phase`: nach einem Tod stehen alle
## Plattformen also wieder an derselben Stelle wie beim ersten Versuch.

## Auf und ab (m) und Dauer einer Schwebe-Periode (s).
@export var bob_height: float = 0.25
@export var bob_period: float = 3.2
## Gleitweg relativ zur Startstellung, Vector3.ZERO = bleibt an seinem Platz.
@export var travel: Vector3 = Vector3.ZERO
## Dauer für einmal hin und zurück (s).
@export var travel_period: float = 6.0
## Versatz in Sekunden, damit nicht alle Plattformen im Gleichtakt schwingen.
@export var phase: float = 0.0
## Leichte Drehung um die Hochachse (Grad pro Sekunde), nur fürs Auge.
@export var spin_deg: float = 0.0

var _home := Vector3.ZERO
var _home_yaw := 0.0
var _t := 0.0


func _ready() -> void:
	_home = position
	_home_yaw = rotation.y
	sync_to_physics = true
	if Engine.is_editor_hint():
		set_physics_process(false)


func _physics_process(delta: float) -> void:
	_t += delta
	position = offset_at(_t) + _home
	if spin_deg != 0.0:
		rotation.y = _home_yaw + deg_to_rad(spin_deg) * _t


## Verschiebung gegenüber der Startstellung zur Zeit t (s). Auch für Tests.
func offset_at(t: float) -> Vector3:
	var time := t + phase
	var off := Vector3.ZERO
	if bob_period > 0.0:
		off.y = sin(time * TAU / bob_period) * bob_height
	if travel != Vector3.ZERO and travel_period > 0.0:
		# 0 → 1 → 0, weich an den Enden
		off += travel * (0.5 - 0.5 * cos(time * TAU / travel_period))
	return off
