extends Label
## Erst ein neuer Tastendruck während der Szene startet den Balken.
signal requested

const HOLD_TIME := 1.0
var _source := ""
var _held := 0.0


func _ready() -> void:
	text = "X halten zum Überspringen"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_font_size_override("font_size", 18)
	add_theme_color_override("font_color", Color(1, 1, 1, 0.72))
	add_theme_color_override("font_outline_color", Color.BLACK)
	add_theme_constant_override("outline_size", 6)
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 24)
	set_process(false)


func _input(event: InputEvent) -> void:
	var source := ""
	if event is InputEventKey and event.keycode == KEY_X:
		source = "keyboard"
	elif event is InputEventJoypadButton:
		# Auf PlayStation ist Kreuz der untere Knopf, auf Xbox liegt X links.
		var pad := Input.get_joy_name(event.device).to_lower()
		var button := JOY_BUTTON_X if "xbox" in pad or "xinput" in pad else JOY_BUTTON_A
		if event.button_index == button:
			source = "pad%d" % event.device
	if source.is_empty():
		return
	get_viewport().set_input_as_handled()
	if event.is_pressed() and not event.is_echo() and _source.is_empty():
		_source = source
		set_process(true)
	elif not event.is_pressed() and _source == source:
		_reset_hold()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_reset_hold()


func _reset_hold() -> void:
	_source = ""
	_held = 0.0
	set_process(false)
	queue_redraw()


func _process(delta: float) -> void:
	_held += delta
	queue_redraw()
	if _held >= HOLD_TIME:
		set_process(false)
		set_process_input(false)
		requested.emit()


func _draw() -> void:
	if _held > 0.0:
		draw_rect(Rect2(0, size.y + 3, size.x, 3), Color(1, 1, 1, 0.24))
		draw_rect(Rect2(0, size.y + 3, size.x * minf(_held / HOLD_TIME, 1.0), 3), Color("ffda85"))
