extends Area3D
## Schwefelgas (Schwefelklamm): dünnes, gelbgrünes Gas über dem Boden. Mit der Gasmaske des
## Häuptlings hält der Spieler sie hier vors Gesicht (scripts/gas_mask_hand.gd) und atmet
## ruhig. Ohne Maske hustet er, und alle COUGH_DAMAGE_TIME Sekunden kostet es ein Leben.
## Die Wolken selbst zeichnet der Builder (FogVolume und Schwaden); dieser Bereich zählt nur,
## ob der Spieler drin ist.

const COUGH := preload("res://assets/music/sounds/hurt.wav")
const COUGH_DAMAGE_TIME := 2.5

@export_multiline var no_mask_text := "Schwefelgas! Ohne Gasmaske hältst du das nicht lange aus."

var _inside: Node3D
var _air := 0.0
var _sound: AudioStreamPlayer


func _ready() -> void:
	add_to_group("sulfur_gas")
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)
	_sound = AudioStreamPlayer.new()
	_sound.stream = COUGH
	_sound.pitch_scale = 0.8
	_sound.volume_db = -6.0
	add_child(_sound)


func _on_enter(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	_inside = body
	_air = COUGH_DAMAGE_TIME
	var mask := body.get_node_or_null("Gasmaske")
	if mask:
		mask.gas_enter()
	if not GameState.has_item(GameState.GAS_MASK_ITEM):
		GameState.flash_message(no_mask_text, 3.0)


func _on_exit(body: Node3D) -> void:
	if body != _inside:
		return
	var mask := body.get_node_or_null("Gasmaske")
	if mask:
		mask.gas_exit()
	_inside = null


func _physics_process(delta: float) -> void:
	if _inside == null or not is_instance_valid(_inside):
		return
	var mask := _inside.get_node_or_null("Gasmaske")
	if mask and mask.is_masked():
		_air = COUGH_DAMAGE_TIME
		return
	if GameState.has_item(GameState.GAS_MASK_ITEM):
		return   # hebt sie gerade
	_air -= delta
	if _air <= 0.0:
		_air = COUGH_DAMAGE_TIME
		_sound.play()
		GameState.hurt(_inside, "*hust* Das Gas brennt!")
