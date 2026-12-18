extends Node3D
## Baro, der sprechende Puma (Grüner Pfad). Früher ein Mensch, jetzt ein tollpatschiger Puma,
## der dem Spieler den Weg über den See zeigt.
##
## Die Funktionen hier ruft die Zeitleiste der Cutscenes auf (Methoden-Spuren) oder das
## Level-Skript beim Laden. Das Modell (Kind "Model", Kopf nach +z) bringt die Animationen
## aus tools/blender/rig_jaguar.py mit: Idle, Walk, Crouch, Leap, Recover. Fehlt eine, bleibt
## die Figur einfach in ihrer Pose.

const SPLASH := preload("res://assets/music/sounds/land_water.wav")

var _anim: AnimationPlayer
var _tween: Tween
var _sound: AudioStreamPlayer3D


func _ready() -> void:
	var players := find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		_anim = players[0] as AnimationPlayer
		for loop_name in [&"Idle", &"Walk"]:
			if _anim.has_animation(loop_name):
				_anim.get_animation(loop_name).loop_mode = Animation.LOOP_LINEAR
	_sound = AudioStreamPlayer3D.new()
	_sound.stream = SPLASH
	_sound.unit_size = 6.0
	add_child(_sound)
	anim("Idle")


func anim(anim_name: String, speed := 1.0) -> void:
	if _anim and _anim.has_animation(anim_name):
		_anim.play(anim_name, 0.2, speed)


## Sofort an einen Platz stellen (Laden, Überspringen einer Cutscene).
func place(pos: Vector3, look_at_pos: Vector3) -> void:
	_stop()
	visible = true
	global_position = pos
	face(look_at_pos)
	anim("Idle")


func face(target: Vector3) -> void:
	var d := target - global_position
	if Vector2(d.x, d.z).length() > 0.01:
		rotation.y = atan2(d.x, d.z)


## Gehen (oder mit speed > 1 traben) bis `to` in `time` Sekunden.
func walk(to: Vector3, time: float, speed := 1.0) -> void:
	_stop()
	face(to)
	anim("Walk", speed)
	_tween = create_tween()
	_tween.tween_property(self, "global_position", to, time)
	_tween.tween_callback(anim.bind("Idle", 1.0))


## Sprung im Bogen nach `to`: ducken, fliegen, landen.
func leap(to: Vector3, time := 0.8, height := 1.6) -> void:
	_stop()
	face(to)
	var from := global_position
	anim("Crouch", 2.0)
	_tween = create_tween()
	_tween.tween_interval(0.3)
	_tween.tween_callback(anim.bind("Leap", 1.0))
	_tween.tween_method(func(k: float) -> void:
		global_position = from.lerp(to, k) + Vector3.UP * sin(k * PI) * height, 0.0, 1.0, time)
	_tween.tween_callback(anim.bind("Recover", 1.0))
	_tween.tween_interval(0.5)
	_tween.tween_callback(anim.bind("Idle", 1.0))


## Der Tollpatsch: springt zu kurz, plumpst neben `stone` ins Wasser (Oberfläche bei
## `water_y`), taucht wieder auf, rappelt sich zurück auf `back` und schüttelt sich.
func flop(stone: Vector3, back: Vector3, water_y: float) -> void:
	_stop()
	face(stone)
	var from := global_position
	var short := from.lerp(stone, 0.72)
	short.y = water_y - 0.55
	anim("Crouch", 2.0)
	_tween = create_tween()
	_tween.tween_interval(0.3)
	_tween.tween_callback(anim.bind("Leap", 1.0))
	_tween.tween_method(func(k: float) -> void:
		global_position = from.lerp(short, k) + Vector3.UP * sin(k * PI * 0.85) * 1.3, 0.0, 1.0, 0.75)
	_tween.tween_callback(_splash.bind(Vector3(short.x, water_y, short.z)))
	_tween.tween_interval(0.9)
	# auftauchen, Kopf über Wasser
	_tween.tween_property(self, "global_position:y", water_y - 0.3, 0.4)
	_tween.tween_interval(0.5)
	_tween.tween_callback(face.bind(back))
	_tween.tween_callback(anim.bind("Leap", 1.0))
	_tween.tween_method(func(k: float) -> void:
		var start := Vector3(short.x, water_y - 0.3, short.z)
		global_position = start.lerp(back, k) + Vector3.UP * sin(k * PI) * 1.2, 0.0, 1.0, 0.7)
	_tween.tween_callback(anim.bind("Recover", 1.0))
	_tween.tween_interval(0.4)
	_tween.tween_method(func(k: float) -> void:
		rotation.z = sin(k * TAU * 4.0) * 0.18 * (1.0 - k), 0.0, 1.0, 1.0)
	_tween.tween_callback(anim.bind("Idle", 1.0))


## Davonlaufen und verschwinden (Abschied am Ufer).
func run_off(to: Vector3, time: float) -> void:
	_stop()
	face(to)
	anim("Walk", 2.2)
	_tween = create_tween()
	_tween.tween_property(self, "global_position", to, time)
	_tween.tween_callback(hide)


func _splash(at: Vector3) -> void:
	var ring := preload("res://scripts/water_ring.gd").new()
	get_parent().add_child(ring)
	ring.global_position = at + Vector3.UP * 0.04
	_sound.play()


func _stop() -> void:
	if _tween:
		_tween.kill()
		_tween = null
	rotation.z = 0.0
