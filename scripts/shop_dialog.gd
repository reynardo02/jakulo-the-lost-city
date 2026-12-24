extends "res://scripts/page_dialog.gd"
## Laden des Schamanen auf einer Seite aus dem alten Buch. Pausiert das Spiel, zeigt je Angebot eine
## Zeile zum Auswählen und schließt nach einem Kauf oder mit "Gehen".
## Angebote: [{id, label, price, info, enabled, reason}]; reason erscheint, wenn nicht kaufbar.

signal picked(id: String)   # "" = nichts gekauft, gegangen

var _first: Button


func _ready() -> void:
	super()
	add_to_group("shop_dialog")


func open(title: String, greeting: String, offers: Array) -> void:
	if _open:
		return
	_build(_open_page(title, 720), greeting, offers)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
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
	_first = null
	_close_page()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	picked.emit(id)


func _build(box: VBoxContainer, greeting: String, offers: Array) -> void:
	box.add_child(BookPage.label(greeting, 22, BookPage.INK, BookPage.FONT_ITALIC))
	var purse := BookPage.label("Deine Münzen: %d" % GameState.coins, 22, BookPage.SEAL_RED)
	purse.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(purse)
	for offer in offers:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		box.add_child(row)
		var price: int = offer.get("price", 0)
		var button := BookPage.answer("%s\n%s" % [offer.label, "kostenlos" if price == 0 else "%d Münzen" % price], 20)
		button.custom_minimum_size.x = 290
		button.disabled = not offer.get("enabled", true)
		button.pressed.connect(_pick.bind(offer.id))
		row.add_child(button)
		if not button.disabled and _first == null:
			_first = button
		var info := BookPage.label(offer.get("reason", "") if button.disabled else offer.get("info", ""), 19,
			BookPage.INK_FADED if button.disabled else BookPage.INK)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(info)
	var leave := BookPage.answer("Gehen")
	leave.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	leave.pressed.connect(_pick.bind(""))
	box.add_child(leave)
	if _first == null:
		_first = leave
