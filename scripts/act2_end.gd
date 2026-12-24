extends Node
## Vorläufiges Ende: So weit ist die Geschichte gebaut (seit Akt 3 nach Level 7, scenes/level_7_end.tscn). Eine Taste oder der Knopf bringt ins Hauptmenü.
## Der Spielstand bleibt, bis dort „Spiel starten“ reset() ruft.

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
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -360
	box.offset_top = -120
	box.offset_right = 360
	box.offset_bottom = 120
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16)
	layer.add_child(box)
	var title := Label.new()
	title.text = title_text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 42)
	box.add_child(title)
	var body := Label.new()
	body.text = body_text
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(body)
	var button := Button.new()
	button.text = "Zum Hauptmenü  (E)"
	button.pressed.connect(_leave)
	box.add_child(button)
