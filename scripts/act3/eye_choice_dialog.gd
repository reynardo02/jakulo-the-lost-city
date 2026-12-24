extends CanvasLayer
## Die Entscheidung am goldenen Auge: drei Wege untereinander im Papierstil des Buchs. Der dritte
## ist grau, solange etwas fehlt, und sagt, was. Pausiert, bis eine Antwort da ist. Aufbau wie
## choice_dialog.gd, nur mit drei Antworten. Abbrechen heißt: noch einmal überlegen ("").

signal chosen(id: String)

const PAPER := Color(0.93, 0.86, 0.7)
const INK := Color(0.24, 0.15, 0.08)
const FADED := Color(0.45, 0.38, 0.3)

var buttons := {}
var _open := false


func _ready() -> void:
	add_to_group("choice_dialog")
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


## options: [{id, title, text, locked}]. `locked` nicht leer = grau, mit diesem Hinweis.
func ask(title: String, body: String, options: Array) -> void:
	if _open:
		return
	_open = true
	_build(title, body, options)
	visible = true
	get_tree().paused = true
	(buttons[options[0].id] as Button).grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if _open and event.is_action_pressed("ui_cancel"):
		pick("")


func pick(id: String) -> void:
	if not _open or (id != "" and buttons[id].disabled):
		return
	_open = false
	visible = false
	get_tree().paused = false
	GameState.note_ui_closed()
	buttons.clear()
	for child in get_children():
		child.queue_free()
	chosen.emit(id)


func _build(title: String, body: String, options: Array) -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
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
	style.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(680, 0)
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	box.add_child(_label(title, 28, INK))
	box.add_child(_label(body, 18, INK))
	for option: Dictionary in options:
		var locked: String = option.locked
		var button := Button.new()
		button.text = option.title
		button.add_theme_font_size_override("font_size", 21)
		button.custom_minimum_size.y = 46
		button.disabled = locked != ""
		button.pressed.connect(pick.bind(option.id))
		box.add_child(button)
		buttons[option.id] = button
		box.add_child(_label(option.text if locked == "" else locked, 16, INK if locked == "" else FADED))


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(680, 0)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label
