extends Node
## Vorläufiges Ende: So weit ist die Geschichte gebaut (nach Level 8, scenes/level_8_end.tscn). Eine Taste oder der Knopf bringt ins Hauptmenü.
## Der Spielstand bleibt, bis dort „Spiel starten“ reset() ruft.

const BookPage := preload("res://scripts/book_page.gd")
const MENU := "res://scenes/main_menu.tscn"

@export var title_text := "Akt 2 geschafft"
@export_multiline var body_text := "Der Pass liegt hinter dir. Im Tal, hinter dem Nebel, steht Jakulo, die verlorene Stadt."


func _ready() -> void:
	_build()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") \
			or event.is_action_pressed("jump"):
		_leave()


func _leave() -> void:
	get_tree().change_scene_to_file(MENU)


func _build() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.07, 0.1, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var page := BookPage.new()
	page.setup(Vector2(58, 36), 46.0)
	center.add_child(page)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 600
	box.add_theme_constant_override("separation", 16)
	page.add_child(box)
	for line: Label in [BookPage.label(title_text, 42, BookPage.INK, BookPage.FONT_TITLE), BookPage.label(body_text, 24)]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(line)
	var button := BookPage.answer("Zum Hauptmenü  (E)")
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(_leave)
	box.add_child(button)
