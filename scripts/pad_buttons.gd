extends Node
## PS5-Controller (Paul, 14.12.): Viereck und Dreieck haben je zwei Aktionen.
## Kurz drücken (loslassen vor HOLD_TIME) löst die erste aus, lang halten die zweite, sobald
## HOLD_TIME erreicht ist:
##   Dreieck: kurz "interact" (Benutzen), lang "torch" (Fackel an/aus)
##   Viereck: kurz "kick" (Treten), lang "spin" (Pickel-Wirbel)
## Die Aktionen kommen als InputEventAction in die normale Eingabe (Input.parse_input_event),
## die Spielskripte merken also keinen Unterschied zur Tastatur. Die beiden Tasten selbst
## stehen deshalb in keiner Aktion in project.godot. Autoload "PadButtons".

const HOLD_TIME := 0.35
## Tastennummer -> [kurz, lang]
const BUTTONS := {
	JOY_BUTTON_X: ["kick", "spin"],          # Viereck
	JOY_BUTTON_Y: ["interact", "torch"],     # Dreieck
}

var _held := {}   # Taste -> gehaltene Zeit; -1, wenn die lange Aktion schon ausgelöst wurde


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _input(event: InputEvent) -> void:
	var pad := event as InputEventJoypadButton
	if pad == null or not BUTTONS.has(pad.button_index):
		return
	get_viewport().set_input_as_handled()
	var button := pad.button_index
	if pad.pressed:
		_held[button] = 0.0
	elif _held.has(button):
		if float(_held[button]) >= 0.0:
			fire(BUTTONS[button][0])
		_held.erase(button)


func _process(delta: float) -> void:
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
	var down := InputEventAction.new()
	down.action = action
	down.pressed = true
	Input.parse_input_event(down)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)
