extends CanvasLayer
## Zahlenschloss der Truhe in der Schaltkammer, im Papierstil des Buchs (wie choice_dialog.gd).
## Drei Ringe mit 0–9. Links/rechts wählt den Ring, hoch/runter dreht ihn, Bestätigen prüft,
## Zurück schließt. Pausiert das Spiel, solange es offen ist.

signal closed(opened: bool)

const PAPER := Color(0.93, 0.86, 0.7)
const INK := Color(0.24, 0.15, 0.08)
const MARK := Color(0.66, 0.28, 0.08)

var code: Array[int] = [0, 0, 0]
var digits: Array[int] = [0, 0, 0]
var selected := 0
var _labels: Array[Label] = []
var _hint: Label
var _open := false
## Eigene Antworten auf bestimmte falsche Codes: {[3, 9, 1]: "Text"}.
var wrong_hints := {}


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func ask(solution: Array[int]) -> void:
	if _open:
		return
	code = solution
	_open = true
	_build()
	_refresh()
	visible = true
	get_tree().paused = true


func _unhandled_input(event: InputEvent) -> void:
	if not _open or event.is_echo():
		return
	if event.is_action_pressed("ui_cancel"):
		_close(false)
	elif event.is_action_pressed("ui_accept"):
		_try()
	elif event.is_action_pressed("ui_left"):
		selected = posmod(selected - 1, 3)
	elif event.is_action_pressed("ui_right"):
		selected = posmod(selected + 1, 3)
	elif event.is_action_pressed("ui_up"):
		digits[selected] = posmod(digits[selected] + 1, 10)
	elif event.is_action_pressed("ui_down"):
		digits[selected] = posmod(digits[selected] - 1, 10)
	else:
		return
	get_viewport().set_input_as_handled()
	_refresh()


## Für Tests und Maus: einen Ring direkt stellen.
func set_digit(ring: int, value: int) -> void:
	digits[ring] = posmod(value, 10)
	_refresh()


func _try() -> void:
	if digits == code:
		_close(true)
	elif _hint:
		_hint.text = str(wrong_hints.get(digits, "Das Schloss klemmt. Falsche Zahl."))


func _close(opened: bool) -> void:
	if not _open:
		return
	_open = false
	visible = false
	get_tree().paused = false
	GameState.note_ui_closed()
	for child in get_children():
		child.queue_free()
	_labels.clear()
	closed.emit(opened)


func _refresh() -> void:
	for i in _labels.size():
		_labels[i].text = "▲\n%d\n▼" % digits[i]
		_labels[i].add_theme_color_override("font_color", MARK if i == selected else INK)


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -230
	panel.offset_top = -150
	panel.offset_right = 230
	panel.offset_bottom = 150
	var style := StyleBoxFlat.new()
	style.bg_color = PAPER
	style.set_corner_radius_all(10)
	style.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", style)
	root.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var heading := Label.new()
	heading.text = "Zahlenschloss"
	heading.add_theme_font_size_override("font_size", 26)
	heading.add_theme_color_override("font_color", INK)
	box.add_child(heading)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 34)
	box.add_child(row)
	for i in 3:
		var ring := Label.new()
		ring.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ring.add_theme_font_size_override("font_size", 36)
		row.add_child(ring)
		_labels.append(ring)
	_hint = Label.new()
	_hint.text = "Links/rechts: Ring wählen · hoch/runter: drehen\nBestätigen: öffnen · Zurück: abbrechen"
	_hint.add_theme_font_size_override("font_size", 15)
	_hint.add_theme_color_override("font_color", INK)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_hint)
