extends "res://scripts/book_page.gd"
## Kurzer Text auf einem Stück Buchseite: Hinweise, Zurufe und Untertitel. So breit wie der Text,
## höchstens `max_width`, dann bricht er um. Ohne Text ist die Seite weg.
## Gehört in einen Container, der ihre Größe setzt, siehe bottom_stack().

var max_width := 780.0
var speaker_label: Label
var text_label: Label

var speaker: String:
	get:
		return speaker_label.text
	set(value):
		speaker_label.text = value
		speaker_label.visible = value != ""

var text: String:
	get:
		return text_label.text
	set(value):
		visible = value != ""
		if text_label.text != value:
			text_label.text = value
			_fit()


func _init(font_size := 24) -> void:
	setup(Vector2(30, 13))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", -2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	speaker_label = label("", 23, SEAL_RED, FONT_TITLE)
	text_label = label("", font_size)
	for line: Label in [speaker_label, text_label]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(line)
	speaker_label.hide()
	hide()


## Untertitel: wer spricht und was. Leerer Text blendet aus.
func show_line(who: String, line: String) -> void:
	speaker = who
	text = line


## Große Schrift für "Game Over" und "Level geschafft", sonst Fließtext.
func set_font(font: Font, font_size: int) -> void:
	text_label.add_theme_font_override("font", font)
	text_label.add_theme_font_size_override("font_size", font_size)
	_fit()


func _fit() -> void:
	var font := text_label.get_theme_font("font")
	var wide := font.get_multiline_string_size(text_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		text_label.get_theme_font_size("font_size")).x
	text_label.custom_minimum_size.x = minf(ceilf(wide) + 4.0, max_width)


## Stapel am unteren Bildrand für Seiten, `above` Bildpunkte über der Kante.
static func bottom_stack(above: float) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.offset_top = -above
	box.offset_bottom = -above
	box.alignment = BoxContainer.ALIGNMENT_END
	box.add_theme_constant_override("separation", 10)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return box
