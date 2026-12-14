extends CanvasLayer
## Zwei Buttons im Papierstil des Buchs. Pausiert, bis eine Antwort da ist.

signal chosen(yes: bool)

const PAPER := Color(0.93, 0.86, 0.7)
const INK := Color(0.24, 0.15, 0.08)

var _yes: Button
var _no: Button
var _open := false


func _ready() -> void:
	add_to_group("choice_dialog")
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func ask(title: String, body: String, yes_text: String, no_text: String) -> void:
	if _open:
		return
	_open = true
	_build(title, body, yes_text, no_text)
	visible = true
	get_tree().paused = true
	_yes.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not _open:
		return
	if event.is_action_pressed("ui_cancel"):
		_pick(false)


func _pick(yes: bool) -> void:
	if not _open:
		return
	_open = false
	visible = false
	get_tree().paused = false
	GameState.note_ui_closed()
	for child in get_children():
		child.queue_free()
	chosen.emit(yes)


func _build(title: String, body: String, yes_text: String, no_text: String) -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -280
	panel.offset_top = -140
	panel.offset_right = 280
	panel.offset_bottom = 140
	var style := StyleBoxFlat.new()
	style.bg_color = PAPER
	style.set_corner_radius_all(10)
	style.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", style)
	root.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var heading := Label.new()
	heading.text = title
	heading.add_theme_font_size_override("font_size", 26)
	heading.add_theme_color_override("font_color", INK)
	box.add_child(heading)
	var text := Label.new()
	text.text = body
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(500, 0)
	text.add_theme_color_override("font_color", INK)
	box.add_child(text)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	_no = Button.new()
	_no.text = no_text
	_no.pressed.connect(func() -> void: _pick(false))
	row.add_child(_no)
	_yes = Button.new()
	_yes.text = yes_text
	_yes.pressed.connect(func() -> void: _pick(true))
	row.add_child(_yes)
