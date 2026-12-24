extends "res://scripts/page_dialog.gd"
## Zahlenschloss der Truhe in der Schaltkammer auf einer Seite aus dem alten Buch.
## Drei Ringe mit 0–9. Links/rechts wählt den Ring, hoch/runter dreht ihn, Bestätigen prüft,
## Zurück schließt. Pausiert das Spiel, solange es offen ist.

signal closed(opened: bool)

var code: Array[int] = [0, 0, 0]
var digits: Array[int] = [0, 0, 0]
var selected := 0
var _labels: Array[Label] = []
var _hint: Label
## Eigene Antworten auf bestimmte falsche Codes: {[3, 9, 1]: "Text"}.
var wrong_hints := {}


func ask(solution: Array[int]) -> void:
	if _open:
		return
	code = solution
	_build()
	_refresh()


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
	_labels.clear()
	_close_page()
	closed.emit(opened)


func _refresh() -> void:
	for i in _labels.size():
		_labels[i].text = "▲\n%d\n▼" % digits[i]
		_labels[i].add_theme_color_override("font_color", BookPage.SEAL_RED if i == selected else BookPage.INK)


func _build() -> void:
	var box := _open_page("Zahlenschloss", 440)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 34)
	box.add_child(row)
	for i in 3:
		var ring := BookPage.label("", 36)
		ring.autowrap_mode = TextServer.AUTOWRAP_OFF
		ring.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(ring)
		_labels.append(ring)
	_hint = BookPage.label("Links/rechts: Ring wählen · hoch/runter: drehen\nBestätigen: öffnen · Zurück: abbrechen",
		19, BookPage.INK, BookPage.FONT_ITALIC)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_hint)
