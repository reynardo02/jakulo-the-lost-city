extends Area3D
## Heiltrank aus der Trinkflasche von Level 2 (Lederflasche mit Korken).
## Läuft der Spieler hinein, füllt sie Leben auf, höchstens bis GameState.MAX_LIVES,
## und verschwindet. Bei vollem Leben bleibt sie liegen.

@export_range(1, 3, 1) var heal_amount: int = 1   ## Leben, die sie auffüllt (ein Herz)
@export var bob_height: float = 0.08
@export var bob_speed: float = 2.2   ## rad/s der Auf-und-ab-Bewegung
@export var spin_speed: float = 0.9   ## rad/s
@export var message: String = "Leben aufgefüllt!"
@export var full_message: String = "Leben ist schon voll."

var _collected := false
var _bob_time := 0.0
var _full_hint_at := -10.0

@onready var _visual: Node3D = $Visual


func _ready() -> void:
	add_to_group("drink_bottle")
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	if _collected:
		return
	_bob_time += delta
	_visual.position.y = sin(_bob_time * bob_speed) * bob_height
	_visual.rotate_y(spin_speed * delta)


func _on_body_entered(body: Node3D) -> void:
	if _collected or not body.is_in_group("player"):
		return
	if GameState.lives <= 0:
		return
	if GameState.lives >= GameState.MAX_LIVES:
		# Nicht verbrauchen: wer schon voll ist, soll sie später noch finden.
		if full_message != "" and _bob_time - _full_hint_at > 2.0:
			_full_hint_at = _bob_time
			GameState.flash_message(full_message, 1.2)
		return
	_collected = true
	set_deferred("monitoring", false)
	GameState.heal(heal_amount)
	if message != "":
		GameState.flash_message(message, 1.6)
	_visual.visible = false
	$CollisionShape3D.set_deferred("disabled", true)
	var sound := $Sound as AudioStreamPlayer3D
	if sound.stream:
		sound.play()
		var length := sound.stream.get_length()
		if length > 0.05:
			await get_tree().create_timer(minf(length, 1.5)).timeout
	if is_inside_tree():
		queue_free()
