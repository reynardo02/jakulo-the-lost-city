extends "res://scripts/page_dialog.gd"
## Eine Frage mit zwei Antworten auf einer Seite aus dem alten Buch. Pausiert, bis eine Antwort da ist.

signal chosen(yes: bool)

var _yes: Button
var _no: Button


func _ready() -> void:
	super()
	add_to_group("choice_dialog")


func ask(title: String, body: String, yes_text: String, no_text: String) -> void:
	if _open:
		return
	var box := _open_page(title, 560)
	var text := BookPage.label(body, 23)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(text)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	box.add_child(row)
	_no = BookPage.answer(no_text)
	_no.pressed.connect(func() -> void: _pick(false))
	row.add_child(_no)
	_yes = BookPage.answer(yes_text)
	_yes.pressed.connect(func() -> void: _pick(true))
	row.add_child(_yes)
	_yes.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if _open and event.is_action_pressed("ui_cancel"):
		_pick(false)


func _pick(yes: bool) -> void:
	if not _open:
		return
	_close_page()
	chosen.emit(yes)
