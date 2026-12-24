extends MarginContainer
## Eine Seite aus dem alten Buch als Hintergrund für alles, was das Spiel einblendet: Hinweise und
## Untertitel (page_note.gd) und die Fenster mit Antworten (page_dialog.gd). Wächst mit dem Inhalt,
## Papier und Risse zeichnet assets/ui/book/old_page.gdshader. Bringt Schriften und Knöpfe mit.

const PAGE_SHADER := preload("res://assets/ui/book/old_page.gdshader")
const BOOK_TEXTURE := preload("res://assets/ui/book/book_spread.png")
const FONT_BODY := preload("res://assets/ui/book/EBGaramond.ttf")
const FONT_ITALIC := preload("res://assets/ui/book/EBGaramond-Italic.ttf")
const FONT_TITLE := preload("res://assets/ui/book/IMFellEnglishSC.ttf")
const INK := Color(0.2, 0.12, 0.06)
const INK_FADED := Color(0.2, 0.12, 0.06, 0.62)
const SEAL_RED := Color(0.5, 0.11, 0.06)
const BLEED := 18.0

static var _shared_theme: Theme


## padding: Abstand Papierrand zu Text (links/rechts, oben/unten). gutter: Schatten vom Falz links.
func setup(padding: Vector2, gutter := 0.0) -> void:
	theme = page_theme()
	for side in ["left", "right"]:
		add_theme_constant_override("margin_" + side, int(padding.x))
	for side in ["top", "bottom"]:
		add_theme_constant_override("margin_" + side, int(padding.y))
	var sheet := ShaderMaterial.new()
	sheet.shader = PAGE_SHADER
	sheet.set_shader_parameter("bleed", BLEED)
	sheet.set_shader_parameter("gutter", gutter)
	sheet.set_shader_parameter("seed", float(get_instance_id() % 17) * 0.37)
	material = sheet


func _draw() -> void:
	var full := size + Vector2.ONE * BLEED * 2.0
	(material as ShaderMaterial).set_shader_parameter("rect_size", full)
	draw_texture_rect(BOOK_TEXTURE, Rect2(Vector2.ONE * -BLEED, full), false)


## Tinte, Buchschriften und Knöpfe, die wie eingerahmte Zeilen auf der Seite stehen.
static func page_theme() -> Theme:
	if _shared_theme:
		return _shared_theme
	var t := Theme.new()
	t.default_font = FONT_BODY
	t.default_font_size = 22
	t.set_color("font_color", "Label", INK)
	var line := StyleBoxFlat.new()
	line.bg_color = Color(0.36, 0.22, 0.1, 0.09)
	line.border_color = Color(0.24, 0.15, 0.08, 0.5)
	line.set_border_width_all(1)
	line.set_corner_radius_all(3)
	line.content_margin_left = 34
	line.content_margin_right = 34
	line.content_margin_top = 6
	line.content_margin_bottom = 6
	var chosen := line.duplicate() as StyleBoxFlat
	chosen.bg_color = Color(0.5, 0.11, 0.06, 0.13)
	chosen.border_color = SEAL_RED
	chosen.set_border_width_all(2)
	var locked := line.duplicate() as StyleBoxFlat
	locked.bg_color = Color(0, 0, 0, 0)
	locked.border_color = Color(0.24, 0.15, 0.08, 0.25)
	t.set_stylebox("normal", "Button", line)
	t.set_stylebox("hover", "Button", line)
	t.set_stylebox("pressed", "Button", chosen)
	t.set_stylebox("focus", "Button", chosen)
	t.set_stylebox("disabled", "Button", locked)
	for state in ["font_color", "font_hover_color"]:
		t.set_color(state, "Button", INK)
	for state in ["font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(state, "Button", SEAL_RED)
	t.set_color("font_disabled_color", "Button", Color(INK, 0.45))
	_shared_theme = t
	return t


static func label(text: String, font_size: int, color := INK, font: Font = FONT_BODY) -> Label:
	var made := Label.new()
	made.text = text
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.add_theme_font_override("font", font)
	made.add_theme_font_size_override("font_size", font_size)
	made.add_theme_color_override("font_color", color)
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


## Eine Antwort zum Auswählen. Die gewählte ist rot umrandet und hat links und rechts eine Marke,
## egal ob sie mit Steuerkreuz, Tastatur oder Maus gewählt wurde.
static func answer(text: String, font_size := 22) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", font_size)
	button.mouse_entered.connect(func() -> void:
		if not button.disabled:
			button.grab_focus())
	button.draw.connect(func() -> void:
		if not button.has_focus():
			return
		for x in [18.0, button.size.x - 18.0]:
			var c := Vector2(x, button.size.y * 0.5)
			button.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -6), c + Vector2(5, 0),
				c + Vector2(0, 6), c + Vector2(-5, 0)]), SEAL_RED))
	return button


## Zierlinie mit Raute in der Mitte, wie unter einer Kapitelüberschrift.
class Flourish extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(0, 14)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var ink := Color(0.24, 0.15, 0.08, 0.65)
		var c := size * 0.5
		var reach := minf(c.x, 190.0)
		for side in [-1.0, 1.0]:
			draw_line(c + Vector2(side * 14.0, 0), c + Vector2(side * reach, 0), ink, 1.2, true)
			draw_line(c + Vector2(side * 14.0, 3), c + Vector2(side * reach * 0.7, 3), Color(ink, 0.35), 1.0, true)
			draw_circle(c + Vector2(side * reach, 0), 1.8, ink)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -5), c + Vector2(7, 0),
			c + Vector2(0, 5), c + Vector2(-7, 0)]), ink)
