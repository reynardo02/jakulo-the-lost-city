extends CanvasLayer
## Grundlage für alle Fenster, auf die man antwortet (Auswahl, Laden, Zahlenschloss): eine Seite aus
## dem alten Buch in der Bildmitte. Das Spiel ruht, bis das Fenster wieder zu ist.

const BookPage := preload("res://scripts/book_page.gd")

var _open := false


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func is_open() -> bool:
	return _open


## Baut die leere Seite mit Überschrift und gibt die Spalte für den Inhalt zurück.
func _open_page(title: String, width: float) -> VBoxContainer:
	_open = true
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.01, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var page := BookPage.new()
	page.setup(Vector2(58, 34), 46.0)
	center.add_child(page)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = width
	box.add_theme_constant_override("separation", 12)
	page.add_child(box)
	var heading := BookPage.label(title, 34, BookPage.INK, BookPage.FONT_TITLE)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(heading)
	box.add_child(BookPage.Flourish.new())
	visible = true
	get_tree().paused = true
	return box


func _close_page() -> void:
	_open = false
	visible = false
	get_tree().paused = false
	GameState.note_ui_closed()
	for child in get_children():
		child.queue_free()
