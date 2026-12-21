extends Node3D
## Truhe der Wachen in Level 2 (Gegenstück zum Käfig, Entscheidung in Level 2).
## Der Schlüssel der Wachen öffnet entweder den Käfig oder diese Truhe (scripts/decisions.gd).
## Wer die Truhe wählt, bekommt Münzen und den Portalstein, der das Portal öffnet. Der
## Gefangene bleibt dann im Käfig und hilft später nicht.

@export var coins := Decisions.CHEST_COINS
@export var locked_hint := "Die Truhe der Wachen. Verschlossen."
@export var key_hint := "%s: die Truhe aufschließen"
@export_multiline var opened_message := "%d Münzen und ein Portalstein!\nDas Portal ist offen. Der Gefangene bleibt im Käfig."

const COIN_SOUND := preload("res://assets/music/sounds/coin.wav")

@onready var _area: Area3D = $Bereich
@onready var _lid: Node3D = get_node_or_null("Modell/Deckel")

var _near := false
var _busy := false
var _dialog: CanvasLayer


func _ready() -> void:
	add_to_group("guard_chest")
	_area.body_entered.connect(func(body: Node3D) -> void:
		if body.is_in_group("player"):
			_near = true
			_show_hint())
	_area.body_exited.connect(func(body: Node3D) -> void:
		if body.is_in_group("player"):
			_near = false
			if not _busy:
				GameState.show_message(""))
	if Decisions.villager_left():
		_show_open()


func is_open() -> bool:
	return Decisions.villager_left()


func _unhandled_input(event: InputEvent) -> void:
	if _busy or not _near or is_open() or not event.is_action_pressed("interact"):
		return
	if GameState.ui_just_closed():
		return
	get_viewport().set_input_as_handled()
	if Decisions.villager_freed():
		GameState.flash_message("Der Schlüssel steckt im Käfig. Die Truhe bleibt zu.", 2.5)
	elif not GameState.has_item(Decisions.KEY_ITEM):
		GameState.flash_message(locked_hint + "\nDen Schlüssel haben die Wachen am Lagerfeuer.", 2.5)
	else:
		_ask()


func _ask() -> void:
	if _dialog == null:
		_dialog = preload("res://scripts/choice_dialog.gd").new()
		add_child(_dialog)
	_busy = true
	_dialog.ask("Die Truhe öffnen?",
		"Der Schlüssel der Wachen passt nur einmal. Öffnest du die Truhe, bleibt der Gefangene im Käfig.",
		"Öffnen", "Noch nicht")
	var yes: bool = await _dialog.chosen
	_busy = false
	if yes:
		open_chest()
	else:
		_show_hint()


## Öffnet die Truhe (auch für Tests).
func open_chest() -> bool:
	if not Decisions.choose_villager(false):
		return false
	GameState.add_coin(coins)
	var sound := AudioStreamPlayer.new()
	sound.stream = COIN_SOUND
	sound.bus = &"Sounds"
	add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play()
	_show_open(true)
	GameState.show_message("")
	GameState.flash_message(opened_message % coins if opened_message.contains("%d") else opened_message, 4.5)
	return true


func _show_open(animate := false) -> void:
	if _lid == null:
		return
	if animate:
		create_tween().tween_property(_lid, "rotation:x", deg_to_rad(-105), 0.6) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_lid.rotation.x = deg_to_rad(-105)


func _show_hint() -> void:
	if not _near or _busy or is_open():
		return
	if Decisions.villager_freed():
		GameState.show_message(locked_hint)
	elif GameState.has_item(Decisions.KEY_ITEM):
		GameState.show_message(key_hint % GameState.action_label("interact"))
	else:
		GameState.show_message(locked_hint)
