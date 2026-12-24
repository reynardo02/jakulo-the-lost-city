extends "res://scripts/page_dialog.gd"
## Die Entscheidung am goldenen Auge: drei Wege untereinander auf einer Seite aus dem alten Buch.
## Der dritte ist blass, solange etwas fehlt, und sagt, was. Pausiert, bis eine Antwort da ist.
## Wie choice_dialog.gd, nur mit mehr Antworten. Abbrechen heißt: noch einmal überlegen ("").

signal chosen(id: String)

var buttons := {}


func _ready() -> void:
	super()
	add_to_group("choice_dialog")


## options: [{id, title, text, locked}]. `locked` nicht leer = blass, mit diesem Hinweis.
func ask(title: String, body: String, options: Array) -> void:
	if _open:
		return
	var box := _open_page(title, 680)
	box.add_theme_constant_override("separation", 9)
	var text := BookPage.label(body, 21)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(text)
	for option: Dictionary in options:
		var locked: String = option.locked
		var button := BookPage.answer(option.title, 23)
		button.disabled = locked != ""
		button.pressed.connect(pick.bind(option.id))
		box.add_child(button)
		buttons[option.id] = button
		var note := BookPage.label(option.text if locked == "" else locked, 18,
			BookPage.INK if locked == "" else BookPage.INK_FADED, BookPage.FONT_ITALIC)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(note)
	(buttons[options[0].id] as Button).grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if _open and event.is_action_pressed("ui_cancel"):
		pick("")


func pick(id: String) -> void:
	if not _open or (id != "" and buttons[id].disabled):
		return
	buttons.clear()
	_close_page()
	chosen.emit(id)
