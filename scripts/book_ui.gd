extends CanvasLayer
## Das alte Buch (Autoload "Book").
## In spielbaren Levels mit B verfügbar. Der Ruinenfund bleibt ein eigenes Missionsziel.
## Kapitel: Mission, Karte, Wissen, Notizen, Erfolge & Inventar, Steuerung.
## Das Buch liegt aufgeschlagen da: der Text fließt von der linken auf die rechte Seite,
## Blättern schiebt ihn zeilenweise weiter (Stick, Steuerkreuz, W/S, Mausrad).
## Solange das Buch offen ist, ist das Spiel pausiert.

signal opened
signal closed

const JewelSpots := preload("res://scripts/jewel_spots.gd")
const PAPER := Color(0.93, 0.86, 0.7)
const PAPER_DARK := Color(0.83, 0.74, 0.56)
const INK := Color(0.24, 0.15, 0.08)
const INK_FADED := Color(0.24, 0.15, 0.08, 0.45)
const GOLD := Color(0.85, 0.62, 0.15)

## Anzeigenamen für Items im Inventar (Fallback: die Item-ID)
const ITEM_NAMES := {
	"water_bottle": "Trinkflasche",
	"sling": "Schlinge",
	"jewel": "Juwel",
	"dynamite": "Dynamit",
	"mine_map": "Grubenkarte",
	"ice_axe": "Eispickel",
	"super_jump": "Supersprung",
	"lava_boots": "Lavaschuhe",
	"city_map": "Stadtkarte von Jakulo",
	"shrine_water": "Schale mit Schreinwasser",
}

const MISSION_TEXT := """[font_size=26][b]Die Lost City[/b][/font_size]
Wer dieses Buch findet, ist weiter gekommen als die meisten. Tief im Dschungel, jenseits der Dörfer, unter den Höhlen und hinter den Tempeln, liegt [b]Jakulo[/b], die verlorene Stadt. Seit Jahrhunderten hat sie niemand mehr betreten.
Das Portal in dieser Ruine öffnet den Weg. Jeder Abschnitt der Reise ist gefährlicher als der vorige.

[font_size=22][b]Missionsziele[/b][/font_size]
"""

const CONTROLS_TEXT := """[font_size=22][b]Tastatur und Maus[/b][/font_size]
Laufen: W A S D und Pfeiltasten
Kamera: Maus
Springen, Liane loslassen, aus dem Maul befreien: Leertaste
Weiter Sprung: im Laufen zweimal Leertaste
Supersprung (nach der Schwefelklamm): beim Schleichen Leertaste
An der Liane klettern: Pfeil runter / W
Schleichen an/aus: Strg          Schild (sobald man es hat): X halten
Sprinten: Alt (bis man stehen bleibt)          Gasmaske auf/ab: M
Trinken: Q          Fackel an/aus: T
Benutzen (Hebel, Käfig, Brunnen, Wandfackel): E          Buch: B          Menü: Esc
Schlinge: F oder linke Maustaste halten = zielen, loslassen = schießen
Dynamit: G oder rechte Maustaste halten = zielen, loslassen = werfen
Eispickel: vor der Eiswand R drücken, jeder Druck ein Zug nach oben, Leertaste lässt los
Tritt: C          Ausweichrolle: V (mit Bewegungstasten lenken)          Pickel-Wirbel: R halten und loslassen
Lavaschuhe (aus dem Tempel in Level 7): H, dann schnell über die Lava
Im Buch: A / D Kapitel wechseln, W / S oder Mausrad blättern, E schließen

[font_size=22][b]PS5-Controller[/b][/font_size]
Laufen: linker Stick oder Steuerkreuz links/rechts
Kamera: rechter Stick
Springen, Liane loslassen, aus dem Maul befreien: Kreuz
Weiter Sprung: im Laufen zweimal Kreuz
Supersprung (nach der Schwefelklamm): beim Schleichen Kreuz
An der Liane klettern: linker Stick runter / hoch
Sprinten: L3 (linken Stick drücken, bis man stehen bleibt)          Gasmaske auf/ab: Steuerkreuz oben
Schleichen an/aus: L1 + R1 zusammen          Schild (sobald man es hat): L1 halten
Trinken: L2          Fackel an/aus: Dreieck lang halten
Benutzen (Hebel, Käfig, Brunnen, Wandfackel, Schamane): Dreieck kurz          Buch: Touchpad oder Create          Menü: Options
Im Menü: Kreuz wählt, Kreis zurück ins Spiel
Schlinge: R2 halten = zielen, loslassen = schießen
Dynamit: R1 halten = zielen, loslassen = werfen
Eispickel: vor der Eiswand R3 (rechten Stick drücken), jeder Druck ein Zug nach oben, Kreuz lässt los
Tritt: Viereck kurz          Pickel-Wirbel: Viereck lang halten          Ausweichrolle: Kreis (mit linkem Stick lenken)
Lavaschuhe (aus dem Tempel in Level 7): Steuerkreuz unten, dann schnell über die Lava
Im Buch: L1 / R1 Kapitel wechseln, linker oder rechter Stick oder Steuerkreuz blättern, Kreis schließen
"""


const BOOK_TEXTURE := "res://assets/ui/book/book_spread.png"
const FONT_BODY := preload("res://assets/ui/book/EBGaramond.ttf")
const FONT_ITALIC := preload("res://assets/ui/book/EBGaramond-Italic.ttf")
const FONT_TITLE := preload("res://assets/ui/book/IMFellEnglishSC.ttf")
## Schreibflächen der beiden Seiten als Anteil der Buchtextur (x, y, Breite, Höhe).
const LEFT_PAGE := Rect2(0.133, 0.075, 0.34, 0.755)
const RIGHT_PAGE := Rect2(0.537, 0.075, 0.34, 0.755)
## Seitenverhältnis des aufgeschlagenen Buchs (Breite / Höhe der Textur)
const BOOK_ASPECT := 1.5356
## Zeilen pro Sekunde beim Blättern mit vollem Stickausschlag
const LINES_PER_SECOND := 12.0
const HEADER_HEIGHT := 0.085

enum { CH_MISSION, CH_MAP, CH_KNOWLEDGE, CH_NOTES, CH_INVENTORY, CH_CONTROLS }
## Kapitel: Titel auf der Seite und kurzer Name auf dem Register
const CHAPTERS := [
	["Mission", "Mission"],
	["Karte der Reise", "Karte"],
	["Wissen", "Wissen"],
	["Notizen", "Notizen"],
	["Erfolge & Inventar", "Erfolge"],
	["Steuerung", "Steuerung"],
]

var is_open := false
var chapter := CH_MISSION
## Erste Zeile der linken Seite im aktuellen Kapitel
var first_line := 0

var _root: Control
var _book: Control
var _book_image: TextureRect
var _register: Register
var _left_clip: Control
var _right_clip: Control
var _left_text: RichTextLabel
var _right_text: RichTextLabel
var _left_title: Label
var _right_title: Label
var _left_folio: Label
var _right_folio: Label
var _more_hint: Label
var _map_page: Control
var _map: MapView
var _close_button: Button
var _footer: Label
var _texts: Array[String] = []
var _scroll_carry := 0.0
var _mouse_mode_before := Input.MOUSE_MODE_CAPTURED


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.hide()


func _unhandled_input(event: InputEvent) -> void:
	if is_open:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("book_close") \
				or event.is_action_pressed("open_book") \
				or event.is_action_pressed("interact"):
			# Kreis ist im Spiel die Ausweichrolle: das verhindert GameState.ui_just_closed().
			close()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("move_left") or event.is_action_pressed("book_prev"):
			show_chapter(wrapi(chapter - 1, 0, CHAPTERS.size()))
		elif event.is_action_pressed("move_right") or event.is_action_pressed("book_next"):
			show_chapter(wrapi(chapter + 1, 0, CHAPTERS.size()))
		elif event is InputEventMouseButton and event.pressed:
			var wheel := (event as InputEventMouseButton).button_index
			if wheel == MOUSE_BUTTON_WHEEL_DOWN:
				scroll_lines(3)
			elif wheel == MOUSE_BUTTON_WHEEL_UP:
				scroll_lines(-3)
	elif event.is_action_pressed("open_book") and GameState.current_level_index() >= 0 \
			and GameState.has_flag("book_found") and not get_tree().paused:
		# Erst nach dem Fund in der Ruine von Level 1 (scripts/book_interaction.gd)
		open()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("open_book") and GameState.current_level_index() >= 0 \
			and not get_tree().paused:
		# Sonst wirkt die Taste kaputt, wenn man das Buch in einem neuen Spiel noch nicht hat.
		GameState.flash_event("Das Buch habe ich noch nicht. Es muss in der Ruine in Level 1 liegen.", 2.5)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not is_open:
		return
	var amount := scroll_input()
	if absf(amount) < 0.2:
		_scroll_carry = 0.0
		return
	_scroll_carry += amount * LINES_PER_SECOND * delta
	var lines := int(_scroll_carry)
	if lines != 0:
		_scroll_carry -= lines
		scroll_lines(lines)


## -1 nach oben, +1 nach unten: linker oder rechter Stick, Steuerkreuz, W/S und Pfeiltasten.
## Steuerkreuz oben ist im Spiel die Gasmaske, im Buch blättert es zurück.
func scroll_input() -> float:
	var amount := Input.get_axis("move_forward", "move_backward")
	var stick := Input.get_axis("camera_up", "camera_down")
	if absf(stick) > absf(amount):
		amount = stick
	if Input.is_action_pressed("gas_mask") or Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_UP):
		amount = -1.0
	elif Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_DOWN):
		amount = 1.0
	return amount


func open(tab: int = -1) -> void:
	if is_open:
		return
	is_open = true
	_root.show()
	# Im Vollbild ändert sich die Fenstergröße nie, "resized" kommt dann nicht: Ohne das hier
	# bliebe das Buch 0 x 0 groß und man sähe nur den dunklen Hintergrund (Paul, 23.12.).
	_layout_book()
	_refresh()
	show_chapter(tab if tab >= 0 else chapter, tab < 0)
	_mouse_mode_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	opened.emit()


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.hide()
	GameState.note_ui_closed()
	get_tree().paused = false
	Input.mouse_mode = _mouse_mode_before
	closed.emit()


## Schlägt ein Kapitel auf. keep_line: an derselben Stelle weiterlesen (beim erneuten Öffnen).
func show_chapter(index: int, keep_line := false) -> void:
	if index != chapter or not keep_line:
		first_line = 0
	chapter = index
	_scroll_carry = 0.0
	_register.current = chapter
	_register.queue_redraw()
	var is_map := chapter == CH_MAP
	_map_page.visible = is_map
	_left_clip.visible = not is_map
	_right_clip.visible = not is_map
	_left_text.text = "" if is_map else _texts[chapter]
	_right_text.text = _left_text.text
	_left_title.text = CHAPTERS[chapter][0]
	_right_title.text = _map_info_text() if is_map else "Leo Hunter"
	_right_title.add_theme_font_size_override("font_size", 16 if is_map else 20)
	_layout_pages()
	if is_map:
		_map.queue_redraw()
	_mark_page_read(chapter)


## Blättert um so viele Zeilen weiter (negativ: zurück).
func scroll_lines(lines: int) -> void:
	if chapter == CH_MAP:
		return
	var last := _last_first_line()
	var target := clampi(first_line + lines, 0, last)
	if target != first_line:
		first_line = target
		_layout_pages()


## Text des Kapitels als BBCode (auch für Tests).
func chapter_text(index: int) -> String:
	return _texts[index]


# ---------- Inhalt ----------

func _refresh() -> void:
	_update_key_hints()
	_texts.assign(["", "", "", "", "", ""])
	_texts[CH_MISSION] = _goals_text()
	_texts[CH_KNOWLEDGE] = _notes_bbcode(false)
	_texts[CH_NOTES] = _notes_bbcode(true)
	_texts[CH_INVENTORY] = _inventory_bbcode()
	_texts[CH_CONTROLS] = _controls_bbcode()
	_register.unread = [false, false, _has_unread(false), _has_unread(true), false, false]
	_map.queue_redraw()


## Steuerung für die schmalen Buchseiten: eine Angabe pro Zeile, das benutzte Gerät zuerst.
func _controls_bbcode() -> String:
	var spaced := RegEx.create_from_string(" {3,}")
	var text := spaced.sub(CONTROLS_TEXT.strip_edges(), "\n", true)
	var split := text.find("[font_size=22][b]PS5")
	if GameState.using_gamepad and split > 0:
		text = text.substr(split) + "\n\n" + text.substr(0, split)
	return text


func _has_unread(journal: bool) -> bool:
	for id in GameState.notes:
		if GameState.is_journal_entry(id) == journal and GameState.is_note_unread(id):
			return true
	return false


func _mark_page_read(index: int) -> void:
	if is_open and (index == CH_KNOWLEDGE or index == CH_NOTES):
		GameState.mark_notes_read(index == CH_NOTES)
		_register.unread[index] = false
		_register.queue_redraw()


func _goals_text() -> String:
	var level_1_done := GameState.is_level_unlocked("level_2")
	var goals := [
		["Den Dschungelpfad durchqueren", GameState.has_flag("book_found") or level_1_done],
		["Das alte Buch in der Ruine finden", GameState.has_flag("book_found")],
		["Durch das Portal reisen", level_1_done],
		["Die Lost City erreichen", GameState.is_level_unlocked("level_8")],
	]
	if GameState.is_level_unlocked("level_8"):
		goals.append(["Drei Sonnensiegel für das Pyramidentor finden", GameState.is_level_unlocked("level_9")])
	if GameState.is_level_unlocked("level_9"):
		goals.append(["Das goldene Auge vor James erreichen", GameState.has_flag("game_completed")])
	var text := ""
	for g in goals:
		text += "%s  %s\n" % ["[color=#2f6b1f]☑[/color]" if g[1] else "☐", g[0]]
	return MISSION_TEXT + text


func _map_info_text() -> String:
	var current := GameState.current_level_index()
	if current < 0:
		return ""
	return "Du bist hier: %s" % GameState.LEVELS[current].name


func _notes_bbcode(journal: bool) -> String:
	var text := ""
	for id in GameState.notes:
		if GameState.is_journal_entry(id) != journal:
			continue
		var note: Dictionary = GameState.NOTES[id]
		var badge := "  [color=#b8860b][b]NEU[/b][/color]" if GameState.is_note_unread(id) else ""
		text += "[font_size=22][b]%s[/b][/font_size]%s\n%s\n\n" % [note.title, badge, note.text]
	if text.is_empty():
		if journal:
			return "[i]Hier sammelst du Logbuchblätter des Kapitäns und Spuren der vergessenen Stadt.[/i]"
		return "[i]Hier erfährst du mehr über Tiere, Pflanzen und Ausrüstung, die du unterwegs entdeckst.[/i]"
	return text


func _inventory_bbcode() -> String:
	var text := "[font_size=22][b]Ausrüstung[/b][/font_size]\n"
	text += "Leben: %d / %d\nMünzen: %d\nPunkte: %d\n" % [
		GameState.lives, GameState.max_lives, GameState.coins, GameState.score]
	if not GameState.has_bottle:
		text += "Brunnen: hineinspringen füllt alle Leben auf\nTrinkflasche: noch nicht (Podest am Ende von Level 2)\n"
	else:
		text += "Trinkflasche: %s\nTrinken: %s    Am Brunnen auffüllen: %s\nIn den Brunnen springen: alle Leben voll\n" % [
			"voll" if GameState.bottle_full else "leer",
			GameState.action_label("use_item"), GameState.action_label("interact")]
	if not GameState.has_torch:
		text += "Fackel: noch nicht (der Dorfbewohner gibt sie dir am Anfang von Level 4)\n"
	else:
		var torch_state := "an" if GameState.is_torch_lit() else "aus"
		text += "Fackel: %s\nAn / aus: %s    Nass? An einer brennenden Fackel anzünden\n" % [
			torch_state, GameState.action_label("torch")]
	if GameState.items.is_empty():
		text += "[i]Noch keine Gegenstände.[/i]\n"
	else:
		for id in GameState.items:
			text += "%s × %d\n" % [ITEM_NAMES.get(id, id), GameState.items[id]]
	text += "\n" + _achievements_bbcode()
	return text


## Juwelen pro Level, Bestzeiten und Juwel-Belohnungen.
func _achievements_bbcode() -> String:
	var text := "[font_size=22][b]Erfolge[/b][/font_size]\n"
	text += "Juwelen gefunden: [b]%d[/b]\n\n" % GameState.jewel_count()
	var compass := "jewel_compass" in GameState.jewel_rewards
	var any := false
	for level: Dictionary in GameState.LEVELS:
		var id: String = level.id
		if not GameState.is_level_unlocked(id) or not JewelSpots.LEVEL_JEWELS.has(id):
			continue
		any = true
		var n := GameState.level_jewels(id)
		var gems := ""
		for i in n.y:
			gems += "[color=#c0303a]◆[/color]" if i < n.x else "[color=#00000055]◇[/color]"
		var time := ""
		if GameState.best_times.has(id):
			time = "   Bestzeit %s" % GameState.format_time(float(GameState.best_times[id]))
		text += "%s  %s  %d/%d%s\n" % [gems, level.name, n.x, n.y, time]
		if compass:
			for f: String in JewelSpots.LEVEL_JEWELS[id]:
				var hint: String = JewelSpots.hint_for(f)
				if not GameState.has_flag(f) and hint != "":
					text += "      [i]%s[/i]\n" % hint
	if not any:
		text += "[i]Noch keine Level.[/i]\n"
	text += "\n[b]Belohnungen[/b]\n"
	var total := GameState.jewel_count()
	for reward: Dictionary in GameState.JEWEL_REWARDS:
		var done := str(reward.id) in GameState.jewel_rewards
		text += "%s  %d Juwelen: %s\n" % ["[color=#2f6b1f]☑[/color]" if done else "☐", reward.count, reward.text]
	if total < int(GameState.JEWEL_REWARDS[-1].count):
		text += "[i]Noch %d bis zur nächsten Belohnung.[/i]\n" % _next_reward_gap(total)
	return text


func _next_reward_gap(total: int) -> int:
	for reward: Dictionary in GameState.JEWEL_REWARDS:
		if total < int(reward.count):
			return int(reward.count) - total
	return 0


# ---------- Aufbau ----------

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = _make_theme()
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.01, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	_book = Control.new()
	_root.add_child(_book)

	# Register (Lesezeichen-Reiter) stecken hinter dem Buch und schauen oben heraus.
	_register = Register.new()
	_register.selected.connect(func(i: int) -> void: show_chapter(i))
	_book.add_child(_register)

	_book_image = TextureRect.new()
	_book_image.texture = load(BOOK_TEXTURE)
	_book_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_book_image.stretch_mode = TextureRect.STRETCH_SCALE
	_book_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_book.add_child(_book_image)

	_left_title = _make_title(30)
	_right_title = _make_title(20)
	_right_title.modulate = Color(1, 1, 1, 0.55)
	_left_clip = _make_clip()
	_right_clip = _make_clip()
	_left_text = _make_page_text(_left_clip)
	_right_text = _make_page_text(_right_clip)
	_left_folio = _make_folio()
	_right_folio = _make_folio()

	_map_page = Control.new()
	_map_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_book.add_child(_map_page)
	_map = MapView.new()
	_map_page.add_child(_map)

	_close_button = Button.new()
	_close_button.focus_mode = Control.FOCUS_NONE
	_close_button.flat = true
	_close_button.pressed.connect(close)
	_book.add_child(_close_button)

	_footer = Label.new()
	_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footer.add_theme_color_override("font_color", Color(0.95, 0.88, 0.72, 0.85))
	_footer.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_footer.add_theme_font_size_override("font_size", 18)
	_root.add_child(_footer)

	_texts.assign(["", "", "", "", "", ""])
	_root.resized.connect(_layout_book)
	_update_key_hints()
	GameState.input_device_changed.connect(func(_gamepad: bool) -> void: _update_key_hints())


func _make_title(font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", FONT_TITLE)
	label.add_theme_font_size_override("font_size", font_size)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	_book.add_child(label)
	return label


func _make_clip() -> Control:
	var clip := Control.new()
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_book.add_child(clip)
	return clip


func _make_page_text(clip: Control) -> RichTextLabel:
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(label)
	return label


func _make_folio() -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", FONT_ITALIC)
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", INK_FADED)
	_book.add_child(label)
	return label


## Beschriftungen passend zum zuletzt benutzten Eingabegerät (Tastatur oder Controller).
func _update_key_hints() -> void:
	_close_button.text = "✕"
	_close_button.tooltip_text = "Schließen (%s)" % GameState.action_label("close")
	var scroll := "linker Stick" if GameState.using_gamepad else "W / S, Mausrad"
	_footer.text = "%s: Kapitel     %s: blättern     %s: schließen" % [
		GameState.action_label("pages"), scroll, GameState.action_label("close")]


## Buch mittig auf den Bildschirm legen, so groß wie es passt.
func _layout_book() -> void:
	var view := _root.size
	var width := minf(view.x * 0.94, (view.y - 90.0) * BOOK_ASPECT)
	var size := Vector2(width, width / BOOK_ASPECT)
	_book.size = size
	_book.position = Vector2((view.x - size.x) * 0.5, maxf(40.0, (view.y - size.y) * 0.5 + 8.0))
	_book_image.size = size
	_register.position = Vector2(0, -size.y * 0.075)
	_register.size = Vector2(size.x, size.y * 0.12)
	_register.overlap = size.y * 0.045
	_close_button.position = Vector2(size.x * 0.95, -size.y * 0.08)
	_close_button.add_theme_font_size_override("font_size", int(size.y * 0.045))
	_footer.position = Vector2(0, _book.position.y + size.y + 4.0)
	_footer.size = Vector2(view.x, 30)
	_layout_pages()


func _page_rect(page: Rect2) -> Rect2:
	return Rect2(page.position * _book.size, page.size * _book.size)


## Verteilt den Text des Kapitels ab first_line auf die linke und rechte Seite.
func _layout_pages() -> void:
	if _book.size.x <= 0.0:
		return
	var left := _page_rect(LEFT_PAGE)
	var right := _page_rect(RIGHT_PAGE)
	var header := _book.size.y * HEADER_HEIGHT
	var folio := _book.size.y * 0.05
	_left_title.position = left.position
	_left_title.size = Vector2(left.size.x, header)
	_right_title.position = right.position
	_right_title.size = Vector2(right.size.x, header)
	_left_folio.position = Vector2(left.position.x, left.end.y - folio)
	_left_folio.size = Vector2(left.size.x, folio)
	_right_folio.position = Vector2(right.position.x, right.end.y - folio)
	_right_folio.size = Vector2(right.size.x, folio)

	_map_page.position = Vector2.ZERO
	_map_page.size = _book.size
	_map.position = Vector2.ZERO
	_map.size = _book.size
	var map_height := left.size.y - header - folio * 0.5
	_map.pages = [Rect2(left.position + Vector2(0, header), Vector2(left.size.x, map_height)),
		Rect2(right.position + Vector2(0, header), Vector2(right.size.x, map_height))]
	_map.queue_redraw()
	if chapter == CH_MAP:
		_left_folio.text = ""
		_right_folio.text = ""
		return

	var page_height := _text_height()
	for label: RichTextLabel in [_left_text, _right_text]:
		label.size = Vector2(left.size.x, 0)
		label.custom_minimum_size.x = left.size.x
	_left_clip.position = left.position + Vector2(0, header)
	_right_clip.position = right.position + Vector2(0, header)
	var total := _left_text.get_line_count()
	first_line = clampi(first_line, 0, _last_first_line(page_height))
	var mid := _fill(first_line, page_height)
	var end := _fill(mid, page_height)
	_left_clip.size = Vector2(left.size.x, _offset(mid) - _offset(first_line))
	_right_clip.size = Vector2(right.size.x, _offset(end) - _offset(mid))
	_left_text.position.y = -_offset(first_line)
	_right_text.position.y = -_offset(mid)
	_left_folio.text = "▲ zurückblättern" if first_line > 0 else "❦"
	_right_folio.text = "weiterblättern ▼" if end < total else "❦"


## Platz für Text auf einer Seite (ohne Kopfzeile und Seitenfuß)
func _text_height() -> float:
	return _book.size.y * (LEFT_PAGE.size.y - HEADER_HEIGHT - 0.05)


## Vertikale Lage einer Zeile; hinter der letzten Zeile die ganze Texthöhe.
func _offset(line: int) -> float:
	if line >= _left_text.get_line_count():
		return float(_left_text.get_content_height())
	return _left_text.get_line_offset(line)


## Erste Zeile, die nicht mehr auf eine Seite ab Zeile start passt.
func _fill(start: int, page_height: float) -> int:
	var total := _left_text.get_line_count()
	var line := start
	while line < total and _offset(line + 1) - _offset(start) <= page_height:
		line += 1
	if line == start and start < total:
		line += 1  # Eine einzelne zu hohe Zeile trotzdem zeigen
	return line


## Weiter als bis hier muss man nicht blättern: dann steht das Ende auf der rechten Seite.
func _last_first_line(page_height := _text_height()) -> int:
	var total := _left_text.get_line_count()
	var start := 0
	while start < total and _fill(_fill(start, page_height), page_height) < total:
		start += 1
	return start


func _make_theme() -> Theme:
	var theme := Theme.new()
	var body := FontVariation.new()
	body.base_font = FONT_BODY
	body.fallbacks = [ThemeDB.fallback_font]
	var bold := FontVariation.new()
	bold.base_font = FONT_BODY
	bold.fallbacks = [ThemeDB.fallback_font]
	bold.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 650}
	var italic := FontVariation.new()
	italic.base_font = FONT_ITALIC
	italic.fallbacks = [ThemeDB.fallback_font]
	theme.default_font = body
	theme.default_font_size = 20
	theme.set_font("normal_font", "RichTextLabel", body)
	theme.set_font("bold_font", "RichTextLabel", bold)
	theme.set_font("italics_font", "RichTextLabel", italic)
	theme.set_font("bold_italics_font", "RichTextLabel", italic)
	theme.set_constant("line_separation", "RichTextLabel", 1)
	theme.set_color("font_color", "Label", INK)
	theme.set_color("default_color", "RichTextLabel", INK)
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "focus"]:
		theme.set_stylebox(state, "Button", empty)
	theme.set_color("font_color", "Button", Color(0.95, 0.88, 0.72))
	theme.set_color("font_hover_color", "Button", Color(1, 0.8, 0.4))
	return theme


## Stoff-Reiter oben am Buch, einer pro Kapitel. Der aufgeschlagene steht weiter heraus.
class Register extends Control:
	signal selected(index: int)
	const COLORS := [
		Color(0.55, 0.16, 0.12), Color(0.2, 0.36, 0.22), Color(0.16, 0.26, 0.42),
		Color(0.45, 0.3, 0.1), Color(0.38, 0.18, 0.36), Color(0.28, 0.24, 0.2),
	]
	var current := 0
	var overlap := 30.0
	var unread: Array = []

	func _tab_rect(i: int) -> Rect2:
		var count := CHAPTERS.size()
		var span := size.x * 0.7
		var w := span / count - 6.0
		var x := size.x * 0.15 + i * span / count + 3.0
		var lift := size.y * 0.22 if i == current else 0.0
		return Rect2(x, size.y * 0.22 - lift, w, size.y * 0.78 + lift)

	func _draw() -> void:
		var font := FONT_TITLE
		var font_size := int(size.y * 0.24)
		for i in CHAPTERS.size():
			var r := _tab_rect(i)
			var color: Color = COLORS[i]
			if i != current:
				color = color.darkened(0.35)
			var radius := r.size.y * 0.22
			var box := StyleBoxFlat.new()
			box.bg_color = color
			box.set_corner_radius_all(int(radius))
			box.corner_radius_bottom_left = 0
			box.corner_radius_bottom_right = 0
			box.border_color = color.darkened(0.45)
			box.set_border_width_all(2)
			box.shadow_color = Color(0, 0, 0, 0.35)
			box.shadow_size = 4
			draw_style_box(box, r)
			# Feiner Glanz oben wie bei Leinen
			draw_line(r.position + Vector2(radius * 0.6, 3), Vector2(r.end.x - radius * 0.6, r.position.y + 3),
				Color(1, 1, 1, 0.18), 2.0)
			var text: String = CHAPTERS[i][1]
			var text_color := Color(0.98, 0.9, 0.7) if i == current else Color(0.9, 0.82, 0.66, 0.75)
			draw_string(font, Vector2(r.position.x, r.position.y + r.size.y * 0.42 + font_size * 0.35), text,
				HORIZONTAL_ALIGNMENT_CENTER, r.size.x, font_size, text_color)
			if i < unread.size() and unread[i]:
				draw_circle(Vector2(r.end.x - 9, r.position.y + 9), 5.0, GOLD)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed \
				and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			for i in CHAPTERS.size():
				var r := _tab_rect(i)
				r.size.y -= overlap
				if r.has_point(event.position):
					selected.emit(i)
					accept_event()
					return


## Karte der Reise: auf jeder Seite ein gewundener Pfad, eine Station pro Level mit Namen daneben.
class MapView extends Control:
	## Die beiden Seiten in lokalen Koordinaten
	var pages: Array[Rect2] = []

	func _draw() -> void:
		var levels := GameState.LEVELS
		if pages.size() < 2 or levels.is_empty():
			return
		var current := GameState.current_level_index()
		if current >= 0 and levels[current].id == "level_8" and GameState.has_item("city_map"):
			_draw_city()
			return
		var per_page := ceili(levels.size() / 2.0)
		var row := pages[0].size.y / per_page
		var radius := minf(row * 0.36, 18.0)
		var font_size := int(clampf(row * 0.36, 12.0, 22.0))
		var points: Array[Vector2] = []
		for i in levels.size():
			var page := pages[i / per_page]
			var k := i % per_page
			var x := page.position.x + page.size.x * (0.1 if k % 2 == 0 else 0.2)
			points.append(Vector2(x, page.position.y + row * (k + 0.5)))

		# Pfad gestrichelt, bis zum letzten freigeschalteten Level durchgezogen.
		for i in points.size() - 1:
			var a := points[i]
			var b := points[i + 1]
			var unlocked := GameState.is_level_unlocked(levels[i + 1].id)
			var segments := [PackedVector2Array([a, b])]
			if (i + 1) % per_page == 0:
				# Über den Falz: unten links hinaus, oben rechts wieder herein
				var below := a.y + row * 0.45
				var above := b.y - row * 0.45
				segments = [PackedVector2Array([a, Vector2(a.x, below), Vector2(pages[0].end.x, below)]),
					PackedVector2Array([Vector2(pages[1].position.x - 10.0, above), Vector2(b.x, above), b])]
			for segment_part: PackedVector2Array in segments:
				_draw_path(segment_part, unlocked)
		_draw_stations(points, per_page, radius, font_size, current)

	## Stadtkarte des Priesters (Level 8): links die Stadt von oben (Norden oben), rechts die Legende.
	func _draw_city() -> void:
		var font := get_theme_default_font()
		var page := pages[0]
		# Weltausschnitt: x -96..96, z -68..32
		var k := minf(page.size.x / 192.0, page.size.y / 130.0)
		var mid := page.get_center()
		var at := func(x: float, z: float) -> Vector2: return mid + Vector2(x, z + 18.0) * k
		var box := func(x0: float, z0: float, x1: float, z1: float, fill: Color) -> void:
			var a: Vector2 = at.call(x0, z0)
			var b: Vector2 = at.call(x1, z1)
			draw_rect(Rect2(a, b - a), fill)
			draw_rect(Rect2(a, b - a), INK, false, 1.5, true)
		box.call(-92, -56, -34, 9, Color(0.2, 0.55, 0.55, 0.35))
		box.call(34, -37, 84, 10, Color(0.35, 0.5, 0.2, 0.3))
		box.call(38, -66, 93, -38, Color(0.3, 0.24, 0.2, 0.3))
		box.call(-24, -46, 24, 4, Color(0.85, 0.7, 0.4, 0.35))
		box.call(-6, 4, 6, 28, Color(0.85, 0.7, 0.4, 0.2))
		var tip: Vector2 = at.call(0, -66)
		var left: Vector2 = at.call(-18, -47)
		var right: Vector2 = at.call(18, -47)
		draw_colored_polygon(PackedVector2Array([left, tip, right]), Color(GOLD, 0.6))
		draw_polyline(PackedVector2Array([left, tip, right, left]), INK, 1.5, true)
		for way: Array in [[-24, -12.5, -34, -12.5], [24, -8.5, 34, -8.5], [24, -34, 38, -40]]:
			draw_line(at.call(way[0], way[1]), at.call(way[2], way[3]), INK, 3.0, true)
		# Abkürzungen: gestrichelt, bis Leo sie von innen geöffnet hat
		for way: Array in [[-24, -44, -59, -44, "l8_door_water"], [24, -42, 40, -52, "l8_door_tomb"], [24, -28, 34, -28, "l8_lift"]]:
			if GameState.has_flag(way[4]):
				draw_line(at.call(way[0], way[1]), at.call(way[2], way[3]), GOLD, 3.0, true)
			else:
				draw_dashed_line(at.call(way[0], way[1]), at.call(way[2], way[3]), INK_FADED, 2.0, 5.0)
		var seals := [["Wasserviertel", -82, -45, "l8_seal_water"], ["Grabviertel (unten)", 84, -61, "l8_seal_tomb"], ["Hohe Terrassen (oben)", 40, -28, "l8_seal_terrace"]]
		for i in seals.size():
			var p: Vector2 = at.call(seals[i][1], seals[i][2])
			draw_circle(p, 8.0, GOLD if GameState.has_flag(seals[i][3]) else PAPER)
			draw_circle(p, 8.0, INK, false, 1.5, true)
			draw_string(font, p + Vector2(-3.5, 5.0), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, INK)
		var player := get_tree().get_first_node_in_group("player") as Node3D
		if player:
			var me: Vector2 = at.call(clampf(player.global_position.x, -94, 94), clampf(player.global_position.z, -68, 32))
			draw_circle(me, 5.0, Color(0.75, 0.12, 0.08))
			draw_arc(me, 9.0, 0.0, TAU, 20, Color(0.75, 0.12, 0.08), 1.5, true)
		var y := pages[1].position.y + 30.0
		for line: Array in [["Jakulo", 26], ["", 10], ["1  Wasserviertel", 18], ["2  Grabviertel, unter den Terrassen", 18], ["3  Hohe Terrassen und Aquädukt", 18], ["", 10],
				["Goldene Kreise: Siegel gefunden", 16], ["Gestrichelt: Abkürzung, öffnet sich von innen", 16], ["Roter Punkt: hier bist du", 16]]:
			draw_string(font, Vector2(pages[1].position.x + 6.0, y), line[0], HORIZONTAL_ALIGNMENT_LEFT, pages[1].size.x - 6.0, line[1], INK)
			y += line[1] * 1.7

	func _draw_path(segment: PackedVector2Array, unlocked: bool) -> void:
		for j in segment.size() - 1:
			if unlocked:
				draw_line(segment[j], segment[j + 1], INK, 3.0, true)
			else:
				draw_dashed_line(segment[j], segment[j + 1], INK_FADED, 2.0, 8.0)

	func _draw_stations(points: Array[Vector2], per_page: int, radius: float, font_size: int, current: int) -> void:
		var levels := GameState.LEVELS
		var font := get_theme_default_font()
		for i in points.size():
			var unlocked := GameState.is_level_unlocked(levels[i].id)
			var p := points[i]
			if i == current:
				draw_circle(p, radius + 6.0, Color(GOLD, 0.35))
				draw_circle(p, radius + 6.0, GOLD, false, 2.5, true)
			draw_circle(p, radius, GOLD if unlocked else PAPER)
			draw_circle(p, radius, INK, false, 1.5, true)
			var number := str(i + 1)
			var num_size := font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
			draw_string(font, p + Vector2(-num_size.x / 2.0, font_size * 0.35), number,
				HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, INK)

			var label: String = levels[i].name if unlocked else "???"
			var text_x := p.x + radius + 12.0
			var page := pages[i / per_page]
			var width := page.end.x - text_x
			draw_string(font, Vector2(text_x, p.y + font_size * 0.35), label, HORIZONTAL_ALIGNMENT_LEFT,
				width, font_size, INK if unlocked else INK_FADED)
			# Juwelen dieses Levels als kleine Rauten hinter dem Namen
			var n := GameState.level_jewels(levels[i].id)
			if unlocked and n.y > 0:
				var name_width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, width, font_size).x
				for j in n.y:
					var c := Vector2(text_x + name_width + 12.0 + j * 11.0, p.y)
					var diamond := PackedVector2Array([c + Vector2(0, -5), c + Vector2(4, 0), c + Vector2(0, 5), c + Vector2(-4, 0)])
					if j < n.x:
						draw_colored_polygon(diamond, Color(0.75, 0.18, 0.22))
					else:
						diamond.append(diamond[0])
						draw_polyline(diamond, INK_FADED, 1.0, true)
