extends Node
## PS5-Controller (Paul, 14.12.): Viereck und Dreieck haben je zwei Aktionen.
## Kurz drücken (loslassen vor HOLD_TIME) löst die erste aus, lang halten die zweite, sobald
## HOLD_TIME erreicht ist:
##   Dreieck: kurz "interact" (Benutzen), lang "torch" (Fackel an/aus)
##   Viereck: kurz "kick" (Treten), lang "spin" (Pickel-Wirbel)
## Ausnahme: Steht der Spieler an etwas, das man mit Benutzen HALTEN bedient (Seilwinde, Akt 3),
## bleibt "interact" gedrückt, solange Dreieck gedrückt ist, und die Fackel bleibt, wie sie ist.
## Zusammen: R1 und R2 innerhalb von COMBO_TIME (Reihenfolge egal) lösen "lava_boots" aus,
## sobald man die Lavaschuhe hat. Dann gibt es weder einen Schuss noch einen Dynamitwurf.
## So ein Knoten steht in der Gruppe "hold_interact" und sagt mit wants_hold() Bescheid.
## Die Aktionen kommen als InputEventAction in die normale Eingabe (Input.parse_input_event),
## die Spielskripte merken also keinen Unterschied zur Tastatur. Die beiden Tasten selbst
## stehen deshalb in keiner Aktion in project.godot. Autoload "PadButtons".

const HOLD_TIME := 0.35
const COMBO_TIME := 0.3
const TRIGGER_DOWN := 0.5    # R2 ist eine Achse: ab hier gedrückt (wie "sling" in project.godot)
const TRIGGER_UP := 0.35
## Tastennummer -> [kurz, lang]
const BUTTONS := {
	JOY_BUTTON_X: ["kick", "spin"],          # Viereck
	JOY_BUTTON_Y: ["interact", "torch"],     # Dreieck
}

var _held := {}   # Taste -> gehaltene Zeit; -1, wenn die lange Aktion schon ausgelöst wurde

var _clock := 0.0
var _r1_at := -10.0
var _r2_at := -10.0
var _r2_down := false

var _direct := false   # Dreieck hält gerade "interact" (Seilwinde)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _input(event: InputEvent) -> void:
	var axis := event as InputEventJoypadMotion
	if axis and axis.axis == JOY_AXIS_TRIGGER_RIGHT:
		_right_trigger(axis.axis_value)
		return
	var pad := event as InputEventJoypadButton
	if pad and pad.pressed and pad.button_index == JOY_BUTTON_RIGHT_SHOULDER:
		_r1_at = _clock
		if _r2_down and _clock - _r2_at < COMBO_TIME and _has_boots():
			_combo()
	if pad == null or not BUTTONS.has(pad.button_index):
		return
	get_viewport().set_input_as_handled()
	var button := pad.button_index
	if pad.pressed and button == JOY_BUTTON_Y and _wants_hold():
		_direct = true
		_send("interact", true)
	elif _direct and button == JOY_BUTTON_Y and not pad.pressed:
		_direct = false
		_send("interact", false)
	elif pad.pressed:
		_held[button] = 0.0
	elif _held.has(button):
		if float(_held[button]) >= 0.0:
			fire(BUTTONS[button][0])
		_held.erase(button)


func _right_trigger(value: float) -> void:
	if _r2_down:
		_r2_down = value > TRIGGER_UP
	elif value >= TRIGGER_DOWN:
		_r2_down = true
		_r2_at = _clock
		if _clock - _r1_at < COMBO_TIME and _has_boots():
			_combo()


func _has_boots() -> bool:
	return GameState.has_item(GameState.LAVA_BOOTS_ITEM) and not get_tree().paused


func _combo() -> void:
	_r1_at = -10.0
	_r2_at = -10.0
	Dynamite.cancel_aim()
	Sling.cancel_aim()
	fire("lava_boots")


func _process(delta: float) -> void:
	_clock += delta
	for button in _held.keys():
		if float(_held[button]) < 0.0:
			continue
		_held[button] = float(_held[button]) + delta
		if float(_held[button]) >= HOLD_TIME:
			_held[button] = -1.0
			fire(BUTTONS[button][1])


## Drückt eine Aktion kurz (zwei Physik-Bilder lang, damit auch Abfragen in
## _physics_process mit is_action_just_pressed sie sehen).
func fire(action: String) -> void:
	_send(action, true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_send(action, false)


func _send(action: String, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)


func _wants_hold() -> bool:
	for node in get_tree().get_nodes_in_group("hold_interact"):
		if node.has_method("wants_hold") and node.wants_hold():
			return true
	return false
