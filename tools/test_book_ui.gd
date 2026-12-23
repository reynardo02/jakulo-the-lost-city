extends SceneTree
## Altes Buch als aufgeschlagene Doppelseite: Text fließt von links nach rechts,
## der Controller blättert mit linkem oder rechtem Stick und dem Steuerkreuz.
## Aufruf: godot --headless --path . -s res://tools/test_book_ui.gd

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FAIL ") + text)
	if not ok:
		_failed = true


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _axis(axis: JoyAxis, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.device = 0
	ev.axis = axis
	ev.axis_value = value
	Input.parse_input_event(ev)


func _button(button: JoyButton, pressed: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.device = 0
	ev.button_index = button
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _run() -> void:
	var state := root.get_node("GameState")
	var book := root.get_node("Book")
	# Zuerst ohne Änderung der Fenstergröße öffnen, wie im Vollbild (root.size setzen löst
	# "resized" aus und verdeckte den Fehler, dass das Buch 0 x 0 groß war).
	await _frames(3)
	book.open(0)
	await _frames(3)
	_check(book._book.size.x > 300.0 and book._book.size.y > 200.0, "Buch hat ohne Größenänderung des Fensters eine Größe: %s" % book._book.size)
	_check(book._left_clip.size.y > 50.0, "Seite zeigt Text")
	_check(book._footer.position.y > book._book.size.y, "Fußzeile unter dem Buch")
	book.close()
	root.size = Vector2i(1152, 648)
	# Touchpad (20) und Create (4) schlagen das Buch im Level auf und wieder zu.
	state.saving_enabled = false
	state.set_flag("book_found")
	change_scene_to_file("res://scenes/switch_chamber.tscn")
	await _frames(20)
	for button in [JOY_BUTTON_TOUCHPAD, JOY_BUTTON_BACK]:
		for want in [true, false]:
			_button(button, true)
			await _frames(3)
			_button(button, false)
			await _frames(3)
			_check(book.is_open == want, "Taste %d: Buch %s" % [button, "auf" if want else "zu"])
	book.open(book.CH_CONTROLS)
	await _frames(3)
	_check(book.is_open and get_root().get_tree().paused, "Buch offen, Spiel pausiert")
	_check(book._left_text.get_line_count() > 20, "Steuerung hat mehr Zeilen als auf eine Doppelseite passen")
	_check(book._left_clip.size.y > 100.0 and book._right_clip.size.y > 100.0, "Text steht auf beiden Seiten")
	_check(is_equal_approx(-book._right_text.position.y, book._left_clip.size.y), "Rechte Seite setzt genau dort fort, wo die linke endet")

	for axis_name in ["linker Stick", "rechter Stick"]:
		var axis := JOY_AXIS_LEFT_Y if axis_name == "linker Stick" else JOY_AXIS_RIGHT_Y
		book.first_line = 0
		book._layout_pages()
		_axis(axis, 1.0)
		await _frames(20)
		_axis(axis, 0.0)
		await _frames(2)
		_check(book.first_line > 0, "%s nach unten blättert weiter (Zeile %d)" % [axis_name, book.first_line])
		var line: int = book.first_line
		_axis(axis, -1.0)
		await _frames(20)
		_axis(axis, 0.0)
		await _frames(2)
		_check(book.first_line < line, "%s nach oben blättert zurück" % axis_name)

	book.first_line = 0
	book._layout_pages()
	_button(JOY_BUTTON_DPAD_DOWN, true)
	await _frames(20)
	_button(JOY_BUTTON_DPAD_DOWN, false)
	await _frames(2)
	var after_dpad: int = book.first_line
	_check(after_dpad > 0, "Steuerkreuz unten blättert weiter")
	_button(JOY_BUTTON_DPAD_UP, true)
	await _frames(20)
	_button(JOY_BUTTON_DPAD_UP, false)
	await _frames(2)
	_check(book.first_line < after_dpad, "Steuerkreuz oben blättert zurück")

	book.scroll_lines(10000)
	var last: int = book.first_line
	_check(last == book._last_first_line(), "Ganz unten hört das Blättern auf")
	_check(book._right_folio.text == "❦", "Am Ende kein Weiterblättern-Hinweis")
	book.scroll_lines(5)
	_check(book.first_line == last, "Über das Ende hinaus passiert nichts")

	_button(JOY_BUTTON_RIGHT_SHOULDER, true)
	await _frames(2)
	_button(JOY_BUTTON_RIGHT_SHOULDER, false)
	await _frames(2)
	_check(book.chapter == book.CH_MISSION, "R1 schlägt das nächste Kapitel auf (nach Steuerung wieder Mission)")
	_check(book.first_line == 0, "Neues Kapitel beginnt oben")
	book.show_chapter(book.CH_MAP)
	_check(book._map_page.visible and not book._left_clip.visible, "Karte über beide Seiten")
	book.close()
	_check(not book.is_open, "Buch geschlossen")
	print("FERTIG: " + ("Fehler" if _failed else "alles OK"))
	quit(1 if _failed else 0)
