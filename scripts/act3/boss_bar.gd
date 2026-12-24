extends CanvasLayer
## Lebensleiste eines Endgegners oben in der Mitte: Name und ein Feld je Treffer.

const FULL := Color(1.0, 0.72, 0.22)
const EMPTY := Color(0.2, 0.14, 0.09, 0.75)

var _name := Label.new()
var _row := HBoxContainer.new()
var left := 0


func _ready() -> void:
	layer = 8
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	box.offset_left = -240
	box.offset_right = 240
	box.offset_top = 58
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.add_theme_font_size_override("font_size", 24)
	_name.add_theme_color_override("font_color", Color(1.0, 0.86, 0.56))
	_name.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.02))
	_name.add_theme_constant_override("outline_size", 9)
	box.add_child(_name)
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 5)
	box.add_child(_row)
	hide()


func start(title: String, points: int, now := -1) -> void:
	_name.text = title
	for old in _row.get_children():
		_row.remove_child(old)
		old.queue_free()
	for i in points:
		var cell := ColorRect.new()
		cell.custom_minimum_size = Vector2(minf(54.0, 400.0 / points), 12)
		_row.add_child(cell)
	set_left(points if now < 0 else now)
	show()


func set_left(points: int) -> void:
	left = points
	for i in _row.get_child_count():
		(_row.get_child(i) as ColorRect).color = FULL if i < points else EMPTY
