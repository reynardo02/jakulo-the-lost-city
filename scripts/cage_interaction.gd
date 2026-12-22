extends Node3D
## Käfig mit dem gefangenen Dorfbewohner (Begegnung in Level 2).
## Steht der Spieler davor, erscheint ein Hinweis. Der Käfig ist verschlossen: Erst mit dem
## Schlüssel der Wachen (Item "village_key") fragt "interact", ob man ihn befreit. Derselbe
## Schlüssel öffnet auch die Truhe der Wachen (guard_chest.gd), aber nur eins von beiden
## (Entscheidung in Level 2, scripts/decisions.gd).
## Befreit tritt er aus dem Käfig (Marker FreedSpot) und läuft nach dem Gespräch in Deckung.
## Das Flag "villager_freed" merkt sich das, "l2_key_used" öffnet das Portal. Wurde die Truhe
## gewählt, bleibt er im Käfig und spricht nur noch kühl mit dem Spieler.
##
## Ist `cutscene` gesetzt, läuft die Befreiung als Cutscene: Deren Zeitleiste ruft step_out()
## und complete() selbst auf. Ohne Cutscene passiert beides sofort, mit einer kurzen Meldung.

@export_multiline var freed_message: String = "„Danke, Fremder!\nDas Portal ist offen. Die Trinkflasche liegt auf dem Podest.“"
@export var freed_flag: String = "villager_freed"
@export var locked_hint: String = "Der Käfig ist verschlossen.\nDen Schlüssel haben die Wachen am Lagerfeuer."
@export var key_hint: String = "%s: den Käfig aufschließen"   ## mit Schlüssel
@export_multiline var left_lines: PackedStringArray = [
	"„Die Truhe war dir also wichtiger. Geh nur, Fremder.“",
	"„Ich komme hier auch ohne dich heraus.“",
]
@export var cutscene: NodePath   ## Knoten mit scripts/cutscene.gd, der die Befreiung zeigt (optional)

@onready var _area: Area3D = $Area
@onready var _prisoner: Node3D = $Prisoner
@onready var _freed_spot: Marker3D = $FreedSpot

var _player_near := false
var _busy := false   # Cutscene läuft
var _step_tween: Tween
var _dialog: CanvasLayer
var _left_line := 0


func _ready() -> void:
	_area.body_entered.connect(_on_body_entered)
	_area.body_exited.connect(_on_body_exited)
	GameState.input_device_changed.connect(func(_gamepad: bool) -> void: _show_hint())
	if GameState.has_flag(freed_flag):
		_prisoner.transform = _freed_transform()
		_prisoner.hide()
	var player := _prisoner.find_children("*", "AnimationPlayer", true, false)
	if not player.is_empty() and (player[0] as AnimationPlayer).has_animation(&"Idle"):
		(player[0] as AnimationPlayer).get_animation(&"Idle").loop_mode = Animation.LOOP_LINEAR
		(player[0] as AnimationPlayer).play(&"Idle")


func _unhandled_input(event: InputEvent) -> void:
	if _busy or not _player_near or GameState.has_flag(freed_flag) or not event.is_action_pressed("interact"):
		return
	if GameState.ui_just_closed():
		return
	get_viewport().set_input_as_handled()
	if Decisions.villager_left():
		GameState.flash_message("Gefangener: " + left_lines[_left_line % left_lines.size()], 3.0)
		_left_line += 1
		return
	if not GameState.has_item(Decisions.KEY_ITEM):
		GameState.flash_message(locked_hint, 2.5)
		return
	_ask()


## Der Schlüssel passt nur einmal: Käfig oder Truhe.
func _ask() -> void:
	if _dialog == null:
		_dialog = preload("res://scripts/choice_dialog.gd").new()
		add_child(_dialog)
	_busy = true
	_dialog.ask("Den Gefangenen befreien?",
		"Der Schlüssel der Wachen passt nur einmal. Öffnest du den Käfig, bleibt die Truhe der Wachen zu.",
		"Befreien", "Noch nicht")
	var yes: bool = await _dialog.chosen
	_busy = false
	if yes:
		free_prisoner()
	else:
		_show_hint()


## Befreit den Gefangenen (mit Cutscene, falls gesetzt).
func free_prisoner() -> void:
	if Decisions.villager_decided():
		return
	var scene := get_node_or_null(cutscene)
	if scene and scene.has_method("play"):
		_busy = true
		scene.finished.connect(_on_cutscene_finished, CONNECT_ONE_SHOT)
		scene.play()
	else:
		complete()
		step_out()
		GameState.flash_message(freed_message, 4.5)


func _freed_transform() -> Transform3D:
	return _freed_spot.transform * Transform3D(Basis.from_scale(_prisoner.scale), Vector3.ZERO)


## Der Befreite geht aus dem Käfig an seinen Platz daneben.
func step_out() -> void:
	_step_tween = create_tween()
	_step_tween.tween_property(_prisoner, "transform", _freed_transform(), 1.2) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Merkt sich die Entscheidung: das Portal wird damit verfügbar.
func complete() -> void:
	Decisions.choose_villager(true)


## Auch nach dem Überspringen muss alles im Endzustand sein.
func _on_cutscene_finished() -> void:
	_busy = false
	if _step_tween:
		_step_tween.kill()
	_prisoner.transform = _freed_transform()
	complete()
	# Nach dem Dialog läuft der Befreite hinter der letzten Hütte in Deckung.
	var anim := _prisoner.find_children("*", "AnimationPlayer", true, false)
	if not anim.is_empty() and anim[0].has_animation("Walk"):
		anim[0].play("Walk",0.15,1.65)
	var escape := create_tween()
	for offset in [Vector3(0,0,-1.7),Vector3(-6,0,-2.5),Vector3(-12,0,-2.5)]:
		var target: Vector3 = _prisoner.global_position + offset
		escape.tween_callback(func(): _prisoner.look_at(target,Vector3.UP,true))
		escape.tween_property(_prisoner,"global_position",target,0.55 if offset.x==0 else 1.65)
	escape.tween_callback(_prisoner.hide)


func _show_hint() -> void:
	if not _player_near or _busy or GameState.has_flag(freed_flag):
		return
	if Decisions.villager_left():
		GameState.show_message("%s: mit dem Gefangenen sprechen" % GameState.action_label("interact"))
	elif GameState.has_item(Decisions.KEY_ITEM):
		GameState.show_message(key_hint % GameState.action_label("interact"))
	else:
		GameState.show_message(locked_hint)


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_near = true
		_show_hint()


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_near = false
		if not _busy and not GameState.has_flag(freed_flag):
			GameState.show_message("")
