extends CanvasLayer
## Laden des Schamanen im Papierstil des Buchs (wie choice_dialog.gd). Pausiert das Spiel,
## zeigt je Angebot eine Zeile mit Knopf und schließt nach einem Kauf oder mit "Gehen".
## Angebote: [{id, label, price, info, enabled, reason}]; reason erscheint, wenn nicht kaufbar.

signal picked(id: String)   # "" = nichts gekauft, gegangen

const PAPER := Color(0.93, 0.86, 0.7)
const INK := Color(0.24, 0.15, 0.08)
const DIM_INK := Color(0.45, 0.36, 0.27)

var _open := false
var _first: Button


func _ready() -> void:
	add_to_group("shop_dialog")
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func is_open() -> bool:
	return _open


func open(title: String, greeting: String, offers: Array) -> void:
	if _open:
		return
	_open = true
	_build(title, greeting, offers)
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _first:
		_first.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if _open and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_pick("")


## Wählt ein Angebot wie per Knopfdruck (auch für Tests).
func choose(id: String) -> void:
	_pick(id)


func _pick(id: String) -> void:
	if not _open:
		return
	_open = false
	visible = false
	get_tree().paused = false
	GameState.note_ui_closed()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	for child in get_children():
		child.queue_free()
	_first = null
	picked.emit(id)


func _build(title: String, greeting: String, offers: Array) -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PAPER
	style.set_corner_radius_all(10)
	style.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var heading := Label.new()
	heading.text = title
	heading.add_theme_font_size_override("font_size", 26)
	heading.add_theme_color_override("font_color", INK)
	box.add_child(heading)
	var text := Label.new()
	text.text = greeting
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(620, 0)
	text.add_theme_color_override("font_color", INK)
	box.add_child(text)
	var coins := Label.new()
	coins.text = "Deine Münzen: %d" % GameState.coins
	coins.add_theme_color_override("font_color", INK)
	box.add_child(coins)
	for offer in offers:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		box.add_child(row)
		var button := Button.new()
		var price: int = offer.get("price", 0)
		button.text = "%s  (%s)" % [offer.label, "kostenlos" if price == 0 else "%d Münzen" % price]
		button.custom_minimum_size = Vector2(300, 0)
		button.disabled = not offer.get("enabled", true)
		var id: String = offer.id
		button.pressed.connect(func() -> void: _pick(id))
		row.add_child(button)
		if not button.disabled and _first == null:
			_first = button
		var info := Label.new()
		info.text = offer.get("reason", "") if button.disabled else offer.get("info", "")
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.custom_minimum_size = Vector2(300, 0)
		info.add_theme_color_override("font_color", DIM_INK if button.disabled else INK)
		row.add_child(info)
	var leave := Button.new()
	leave.text = "Gehen"
	leave.pressed.connect(func() -> void: _pick(""))
	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_END
	bottom.add_child(leave)
	box.add_child(bottom)
	if _first == null:
		_first = leave
