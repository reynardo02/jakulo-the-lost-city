extends RefCounted
## Das Labyrinth von Level 5, gemeinsam für build_act2.gd (Kollision, Gegner, Items) und
## build_cave_shells.gd (Felsoptik). Ein Raster aus 6 × 8 Zellen zu je PITCH Metern.
##
## MAP: ungerade Zeilen sind Zellreihen, gerade Zeilen die Kanten dazwischen.
##   '#' Felswand   ' ' offen   '.' Zelle
##   '1'..'9' Sprengwand mit Nummer (blast_wall.gd), 'A' Ausgang zur Portalhalle
## Zelle (c, r): c = Spalte 0..5 von West nach Ost, r = Reihe 0..7 von Nord (Höhle) nach Süd.
##
## Ablauf: '1' trennt die Kapitänshöhle vom Labyrinth. Bereich A (Skorpion, Sackgassen),
## '2' nach Bereich B (Checkpoint, Skorpion, Juwel), '3' nach Bereich C (Skorpion, Juwel,
## Ausgang). '4' ist freiwillig: dahinter die versteckte Kammer mit dem dritten Juwel.

const MAP := [
	"#######1#####",
	"#. . . .#. .#",
	"# ##### ### #",
	"#.#. .#. . .#",
	"# ### # #####",
	"#. . .#. . .#",
	"# ######### #",
	"#.#.4. .#. .#",
	"# ### ###2###",
	"#.#.#. . . .#",
	"### # ##### #",
	"#. . . . .#.#",
	"# ######### #",
	"#.#. . .#. .#",
	"#3# ### #####",
	"#. . .#. . .#",
	"#######A#####",
]

const COLS := 6
const ROWS := 8
const PITCH := 4.5
## Nordrand (Rückwand der Kapitänshöhle) und Westrand des Rasters.
const Z_NORTH := -30.0
const X_WEST := -15.75
## Felswand: Kollisionsdicke. Die Felsoptik ist dünner und wölbt sich in den Gang.
const WALL_THICK := 1.0
const CEILING := 3.0


## Mitte einer Zelle (Boden).
static func cell(c: int, r: int) -> Vector3:
	return Vector3(X_WEST + PITCH * (c + 0.5), 0.0, Z_NORTH - PITCH * (r + 0.5))


static func z_south() -> float:
	return Z_NORTH - PITCH * ROWS


static func x_east() -> float:
	return X_WEST + PITCH * COLS


## Alle Kanten: [{"kind": "#"|"1".."9"|"A", "center": Vector3, "along_x": bool}]
## along_x: die Wand läuft entlang X (trennt Reihen), sonst entlang Z (trennt Spalten).
static func edges() -> Array:
	var result := []
	for row in MAP.size():
		var line: String = MAP[row]
		for col in line.length():
			var ch := line[col]
			if ch == "." or ch == " ":
				continue
			var even_row := row % 2 == 0
			var even_col := col % 2 == 0
			if even_row and even_col:
				continue   # Eckpfosten: von den Wänden daneben mit abgedeckt
			if not even_row and not even_col:
				continue
			var x := X_WEST + PITCH * col * 0.5
			var z := Z_NORTH - PITCH * row * 0.5
			result.append({"kind": ch, "center": Vector3(x, 0.0, z), "along_x": even_row})
	return result


## Nur die festen Felswände.
static func rock_edges() -> Array:
	return edges().filter(func(e: Dictionary) -> bool: return e["kind"] == "#")


## Feste Felswände, gerade Stücke zu durchgehenden Läufen zusammengefasst (keine Fugen):
## [{"from": Vector3, "to": Vector3, "along_x": bool}], from/to = Mitte der Endpfosten.
static func rock_runs() -> Array:
	var lines := {}
	for e in rock_edges():
		var c: Vector3 = e["center"]
		var key := "x%.2f" % c.z if e["along_x"] else "z%.2f" % c.x
		if not lines.has(key):
			lines[key] = []
		lines[key].append(c)
	var runs := []
	for key in lines:
		var along_x: bool = (key as String).begins_with("x")
		var centers: Array = lines[key]
		centers.sort_custom(func(a: Vector3, b: Vector3) -> bool: return (a.x < b.x) if along_x else (a.z > b.z))
		var axis := Vector3(PITCH * 0.5, 0, 0) if along_x else Vector3(0, 0, -PITCH * 0.5)
		var start: Vector3 = centers[0] - axis
		var last: Vector3 = centers[0]
		for i in range(1, centers.size()):
			var c: Vector3 = centers[i]
			if c.distance_to(last) > PITCH * 1.01:
				runs.append({"from": start, "to": last + axis, "along_x": along_x})
				start = c - axis
			last = c
		runs.append({"from": start, "to": last + axis, "along_x": along_x})
	return runs


## Sprengwände nach Nummer: {"1": edge, ...}
static func blast_edges() -> Dictionary:
	var result := {}
	for e in edges():
		var kind: String = e["kind"]
		if kind.is_valid_int():
			result[kind] = e
	return result


static func exit_edge() -> Dictionary:
	for e in edges():
		if e["kind"] == "A":
			return e
	return {}
