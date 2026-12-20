extends Area3D
## Giftgas am Eingang eines Gaswegs (Level 3 Gaspfad, Geheimgang im Dorf): Ohne aufgesetzte
## Gasmaske (scripts/gas_mask_hand.gd, Taste "gas_mask") kommt man nicht hinein. Wer es
## versucht, hustet, wird zurückgestoßen (Richtung lokal +Z, also aus dem Gas heraus) und
## bekommt einen Hinweis. Das kostet kein Leben. Mit aufgesetzter Maske passiert nichts außer
## einer einmaligen Meldung.

@export_multiline var no_mask_text: String = "Giftgas! Ohne Gasmaske kommst du hier nicht durch."
## Hinweis, wenn man die Maske hat, aber nicht aufgesetzt ("%s" = Taste).
@export_multiline var put_on_text: String = "Giftgas! Setz die Gasmaske auf (%s)."
@export_multiline var mask_text: String = "Die Gasmaske filtert das Gas."
@export var push_speed: float = 6.0

const COUGH := preload("res://assets/music/sounds/hurt.wav")   # Husten

var _inside: Node3D
var _next_push := 0
var _mask_told := false
var _sound: AudioStreamPlayer


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body_entered)
	body_exited.connect(func(body: Node3D) -> void:
		if body == _inside:
			var mask := body.get_node_or_null("Gasmaske")
			if mask:
				mask.gas_exit()
			_inside = null)
	_sound = AudioStreamPlayer.new()
	_sound.stream = COUGH
	_sound.pitch_scale = 0.8
	_sound.volume_db = -6.0
	add_child(_sound)


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	_inside = body
	var mask := body.get_node_or_null("Gasmaske")
	if mask:
		mask.gas_enter()
	if _masked(body):
		if not _mask_told:
			_mask_told = true
			GameState.flash_message(mask_text, 2.5)
		return
	_push_out()


func _physics_process(_delta: float) -> void:
	# Wer drin stehen bleibt (z. B. hineingesprungen), wird immer wieder hinausgeschoben.
	if _inside and Time.get_ticks_msec() >= _next_push and not _masked(_inside):
		_push_out()


func _push_out() -> void:
	_next_push = Time.get_ticks_msec() + 700
	var out := global_transform.basis.z
	out.y = 0.0
	out = out.normalized()
	if _inside.has_method("knockback"):
		_inside.call("knockback", out * push_speed)
	_sound.play()
	if GameState.has_item(GameState.GAS_MASK_ITEM):
		GameState.flash_message(put_on_text % GameState.action_label("gas_mask"), 3.0)
	else:
		GameState.flash_message(no_mask_text, 3.0)


func _masked(body: Node) -> bool:
	var mask := body.get_node_or_null("Gasmaske")
	return mask != null and mask.is_masked()
