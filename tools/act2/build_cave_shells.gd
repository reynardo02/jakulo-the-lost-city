extends SceneTree
## Baut die Fels-Schalen für Level 4 bis 6 und die Dressing-Szenen.
## Aufruf: godot --headless --path . -s res://tools/act2/build_cave_shells.gd
## Die Level-Dateien selbst bleiben unangetastet. Ein Lauf überschreibt nur
## assets/cave/meshes und scenes/level4|5|6/*_dressing.tscn.

const STEP := 0.52
const CAVE_MAT := "res://assets/cave/cave_rock.tres"
const MOUNTAIN_MAT := "res://assets/cave/mountain_rock.tres"

## So weit läuft der Tunnelboden unter die Wände (m).
const FLOOR_SKIRT := 0.75

var _noise := FastNoiseLite.new()
var _spec: Dictionary = {}
var _tris := 0
var _vertex_cursor := 0
var _outward := Vector3.ZERO
var _prefix := "l4"
## Nur Level 4: Decke breiter als der Gang, Rampenboden breiter, Rampenwände tiefer
## (deckt die nach außen gewölbten Wände ab). Level 5/6 bleiben unverändert.
var _ceil_pad := 0.0
## Felsrelief (Level 4 und 5): Wände bekommen tiefe Wölbungen, Bänke und Risse, damit sie
## nicht wie flache Platten wirken. 0 = altes, flaches Relief (Level 6).
var _relief := 0.0
## Stärke des Reliefs am aktuellen Gitterpunkt (0 an Rändern, wo andere Flächen anschließen).
var _env := 0.0
## Feineres Raster für Wände mit Relief, sonst sind Bänke und Risse nicht zu sehen.
const RELIEF_STEP := 0.3


func _initialize() -> void:
	_build.call_deferred()


func _build() -> void:
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.23
	_noise.fractal_octaves = 3
	_noise.seed = 1406
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/cave/meshes"))
	# CAVE_SHELLS_ONLY=6 baut nur ein Level neu (4, 5 oder 6), die anderen bleiben unberührt.
	var only := OS.get_environment("CAVE_SHELLS_ONLY")
	if only in ["", "4"]:
		_save_scene(_level_4(), "res://scenes/level4/cave_dressing.tscn")
	if only in ["", "5"]:
		_save_scene(_level_5(), "res://scenes/level5/mine_dressing.tscn")
	if only in ["", "6"]:
		_save_scene(_level_6(), "res://scenes/level6/pass_dressing.tscn")
	print("cave shells: fertig, dreiecke ", _tris)
	quit()


func _level_4() -> Node3D:
	_prefix = "l4"
	_ceil_pad = 0.45
	_relief = 1.0
	var root := _root("HoehlenFels", [
		"Mund", "LehreVorne", "LehreHinten", "LehreLinks", "LehreRechts", "LehreWaende",
		"Quelle", "Dunkelgang", "VorSchacht", "NachSchacht", "SchachtWaendeOben",
		"SchachtPflicht", "Geruell", "UntereSohle", "Rampe", "Stollenmund",
		"Stirnwaende", "SchachtPflichtBoden", "SchachtPflichtWangen",
	])
	var shells := Node3D.new()
	shells.name = "Schalen"
	root.add_child(shells)
	# Übungsschacht bei z=-32 ist von LehreVorne überdeckt. Boden bleibt geschlossen.
	# Stirnseiten (_cap) zeigen zum Spieler (+1: Spieler bei größerem z) und lassen nur eine
	# Tür frei, die etwas kleiner ist als der anschließende Gang: so überdecken sie dessen Rand.
	# Hallen ragen hinter ihre Stirnseiten in den Fels (ext), damit an den Ecken keine Fuge bleibt.
	_tunnel(shells, "Mund", -3.0, 3.0, 8.0, -14.0, 0.0, 4.0, false, false, 9999.0, 9999.0, [], 0.6, 0.6)
	_cap(shells, "MundAnfang", 8.0, -1, -3.0, 3.0, -0.4, 4.3, AABB(), 0.0)
	_cap(shells, "MundBlend", -14.0, 1, -3.0, 3.0, -0.4, 4.3, _door(1.68, 0.0, 2.4), 0.0, 1.5)
	_tunnel(shells, "Lehre", -2.0, 2.0, -14.0, -36.0, 0.0, 3.4, false, false)
	_tunnel(shells, "Quelle", -8.0, 8.0, -36.0, -52.0, 0.0, 6.0, false, false, 9999.0, 9999.0, [], 0.6, 0.6)
	_cap(shells, "QuelleNord", -36.0, -1, -8.0, 8.0, -0.4, 6.3, _door(1.68, 0.0, 2.4), 0.0, 1.5)
	_cap(shells, "QuelleSued", -52.0, 1, -8.0, 8.0, -0.4, 6.3, _door(1.43, 0.0, 2.4), 0.0, 1.5)
	_tunnel(shells, "Dunkelgang", -1.75, 1.75, -52.0, -78.0, 0.0, 3.2, false, false, -63.0, -65.0)
	# Pflichtschacht ist offen (Strahl bei z=-84 trifft nichts).
	# Ein Stück über den Schacht hinweg, mit Loch im Boden: sonst klafften neben der
	# schmaleren Schachtöffnung zwei schwarze Spalten. Das Loch ist kleiner als der Schacht,
	# der Boden ragt ein wenig über den Rand (sonst sah man neben den Schachtwänden hinab).
	_tunnel(shells, "VorSchacht", -2.0, 2.0, -78.0, -90.0, 0.0, 3.4, false, false, 9999.0, 9999.0,
		[_aabb(-0.8, -1.0, -84.8, 0.8, 1.0, -83.2)], 0.4, 0.0)
	_cap(shells, "DunkelEnde", -78.0, -1, -2.0, 2.0, -0.4, 3.7, _door(1.43, 0.0, 2.4), 0.0, 1.5)
	_shaft(shells, "SchachtPflicht", 0.0, -84.0, 0.0, -6.0, 1.12, 3.2)
	_rockfall(shells, "Geruell", _aabb(-2.1, 0.0, -89.8, 2.1, 3.35, -88.2))
	# Boden läuft unter den Rampenanfang (unter der Rampenkante sah man sonst durch).
	_tunnel(shells, "UntereSohle", -2.0, 2.0, -85.0, -108.8, -6.0, 3.2, true, false, 9999.0, 9999.0, [], 0.5, 0.0, 0.0, 1.5)
	# Wand am Schachtfuß um die Öffnung herum (von der Sohle aus sah man dort ins Leere).
	_cap(shells, "SohleNord", -85.0, -1, -2.0, 2.0, -6.4, -2.5, _door(1.0, -6.4, -2.95))
	_ramp(shells, "Rampe", -2.0, 2.0, -108.0, -6.0, -120.0, 0.0, 3.2, 5.0, true)
	# Stollen höher als früher: Platz für das große Portal aus Level 1–3.
	# Der Boden reicht unter die Rampenkante (sonst klaffte dort ein Spalt).
	_tunnel(shells, "Stollenmund", -6.0, 6.0, -120.0, -134.0, 0.0, 6.5, false, false, 9999.0, 9999.0, [], 0.6, 0.6, 0.7)
	# Stirnseite zur Rampe: sonst sah man neben der Rampenöffnung ins Schwarze.
	_cap(shells, "StollenNord", -120.0, -1, -6.0, 6.0, -0.6, 6.8, _door(1.85, -0.6, 4.55), NAN, 1.0)
	# Tür zur Verlängerung (Lehmgang, Lehmhalle, Kluft, Portalkammer; level4_extension.gd).
	_cap(shells, "StollenEnde", -134.0, 1, -6.0, 6.0, -0.4, 6.8, _door(1.43, 0.0, 2.4), 0.0, 1.5)
	_extension_level_4(shells, root)
	_puddles(root)
	# Tropfstellen: Wasser fällt aus einer Tropfsteinspitze in eine Pfütze (keine "Steine").
	_drips(root, Vector3(0.2, 3.0, -64.0), 3.0)
	_drips(root, Vector3(-4.4, 5.25, -47.4), 5.25)
	_drips(root, Vector3(0.3, -3.1, -100.0), 2.9)
	_props_level_4(root)
	return root


func _level_5() -> Node3D:
	_ceil_pad = 0.0
	_prefix = "l5"
	_relief = 1.0
	var root := _root("MinenFels", [
		"Einfahrt", "Kreuzung", "KreuzungStirn", "Labyrinth", "Portalhalle", "PortalhalleEnde",
	])
	var shells := Node3D.new()
	shells.name = "Schalen"
	root.add_child(shells)
	_tunnel(shells, "Einfahrt", -2.5, 2.5, 8.0, -16.0, 0.0, 2.6, false, true)
	# Anfang der Einfahrt: war offen, hinter dem Startpunkt sah man ins Leere und konnte
	# rückwärts aus dem Level laufen. Stirnseite plus feste Rückwand.
	_cap(shells, "EinfahrtAnfang", 8.0, -1, -2.5, 2.5, -0.4, 2.9, AABB(), 0.0)
	var back := StaticBody3D.new()
	back.name = "EinfahrtRueckwand"
	back.position = Vector3(0, 1.4, 8.3)
	var back_shape := CollisionShape3D.new()
	var back_box := BoxShape3D.new()
	back_box.size = Vector3(5.6, 3.2, 0.6)
	back_shape.shape = back_box
	back.add_child(back_shape)
	root.add_child(back)
	# Kapitänshöhle: Stirnseite zur Einfahrt mit Tür; die Rückwand ist der Nordrand des
	# Labyrinths (dessen Felswände zeigen auch in die Höhle).
	_tunnel(shells, "Kreuzung", -12.0, 6.0, -16.0, -30.0, 0.0, 3.0, false, false, 9999.0, 9999.0, [], 0.6, 0.4)
	_cap(shells, "KreuzungStirn", -16.0, -1, -12.0, 6.0, -0.4, 3.3, _door(2.28, 0.0, 2.45), 0.0, 1.5)
	_maze(shells)
	# Portalhalle: hoch genug für das große Portal aus Level 1–3.
	var maze = load("res://tools/act2/level5_maze.gd")
	var hall_z0: float = maze.z_south() - 0.7
	_tunnel(shells, "Portalhalle", -6.0, 6.0, hall_z0, -80.0, 0.0, 6.5, false, false, 9999.0, 9999.0, [], 0.6, 0.6, 0.6)
	var exit_x: float = (maze.exit_edge()["center"] as Vector3).x
	_cap(shells, "HalleNord", hall_z0, -1, -6.0, 6.0, -0.6, 6.8, _aabb(exit_x - 1.7, -0.6, -1.0, exit_x + 1.7, 2.6, 1.0))
	_cap(shells, "HalleEnde", -80.0, 1, -6.0, 6.0, -0.4, 6.8, AABB(), 0.0)
	_blast_plug()
	_props_level_5(root)
	return root


## Verlängerung von Level 4 (tools/act2/level4_extension.gd): Lehmgang, Lehmhalle mit
## Treibsand und Steininseln, Kluft mit Felspfeilern, Portalkammer. Die Kollision setzt
## tools/act2/extend_level_4.gd in scenes/level_4.tscn.
func _extension_level_4(shells: Node, root: Node) -> void:
	var ext = load("res://tools/act2/level4_extension.gd")
	var g: float = ext.GANG_HALF
	var h: float = ext.HALL_HALF
	var c: float = ext.CHAMBER_HALF
	var kf: float = ext.KLUFT_FLOOR
	_tunnel(shells, "Lehmgang", -g, g, ext.STOLLEN_END, ext.GANG_END, 0.0, 3.4, false, false)
	var sand := _aabb(-h + 0.25, -1.0, ext.SAND_Z1, h - 0.25, 1.0, ext.SAND_Z0)
	_tunnel(shells, "Lehmhalle", -h, h, ext.GANG_END, ext.HALL_END, 0.0, ext.HALL_CEIL, false, false, 9999.0, 9999.0, [sand], 0.6, 0.6)
	_cap(shells, "LehmhalleNord", ext.GANG_END, -1, -h, h, -0.4, ext.HALL_CEIL + 0.3, _door(ext.DOOR_HALF, 0.0, ext.DOOR_TOP), 0.0, 1.5)
	# Kluft: Boden 10 m tiefer, Wände und Decke schließen an die Halle an.
	_tunnel(shells, "Kluft", -h, h, ext.HALL_END, ext.KLUFT_END, kf, ext.HALL_CEIL - kf, false, false, 9999.0, 9999.0, [], 0.6, 0.6, 0.8, 0.8)
	_tunnel(shells, "Portalkammer", -c, c, ext.KLUFT_END, ext.CHAMBER_END, 0.0, ext.CHAMBER_CEIL, false, false, 9999.0, 9999.0, [], 0.0, 0.6)
	_cap(shells, "KammerEnde", ext.CHAMBER_END, 1, -c, c, -0.4, ext.CHAMBER_CEIL + 0.3, AABB(), 0.0)
	# Abbruchkanten der Kluft und die Stufe zur höheren, schmaleren Portalkammer.
	_panels(shells, "KluftKanten", kf - 0.4, ext.CHAMBER_CEIL + 0.3, [
		[ext.HALL_END, -1.0, -h - 0.5, h + 0.5, kf - 0.4, 0.05],
		[ext.KLUFT_END, 1.0, -h - 0.5, h + 0.5, kf - 0.4, 0.05],
		[ext.KLUFT_END, 1.0, -h - 0.5, -c + 0.05, 0.0, ext.CHAMBER_CEIL + 0.3],
		[ext.KLUFT_END, 1.0, c - 0.05, h + 0.5, 0.0, ext.CHAMBER_CEIL + 0.3],
		# Sturz über dem Durchgang: die Portalkammer ist höher als die Kluft, man sieht ihn von der Kammer aus.
		[ext.KLUFT_END, -1.0, -h - 0.5, h + 0.5, ext.HALL_CEIL - 0.4, ext.CHAMBER_CEIL + 0.3],
	])
	# Treibsand: eine Fläche knapp unter dem Felsboden, im Loch des Hallenbodens.
	var sand_mesh := PlaneMesh.new()
	sand_mesh.size = Vector2(2.0 * h, ext.SAND_Z0 - ext.SAND_Z1 + 0.6)
	var sand_inst := MeshInstance3D.new()
	sand_inst.name = "Treibsand"
	sand_inst.mesh = sand_mesh
	var sand_mat := ShaderMaterial.new()
	sand_mat.shader = load("res://assets/cave/quicksand.gdshader")
	sand_inst.material_override = sand_mat
	sand_inst.position = Vector3(0, ext.SAND_Y, (ext.SAND_Z0 + ext.SAND_Z1) * 0.5)
	sand_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sand_inst)
	# Steininseln und Felspfeiler
	_spec = {"wet": true, "timber": false, "wet_hi": 9999.0, "wet_lo": 9999.0, "floor_y": ext.SAND_Y - 0.5, "ceil_y": 2.5, "amp": 1.0, "x0": -h, "x1": h}
	var st := _new_tool()
	for isl in ext.ISLANDS:
		_slab(st, Vector2(isl[0], isl[1]), ext.SAND_Y - 0.45, ext.ISLAND_TOP, isl[2], false)
	_add_mesh(shells, "Steininseln", st, CAVE_MAT, 46.0, false)
	_spec = {"wet": false, "timber": false, "wet_hi": 9999.0, "wet_lo": 9999.0, "floor_y": kf, "ceil_y": 1.0, "amp": 1.0, "x0": -h, "x1": h}
	st = _new_tool()
	for pil in ext.PILLARS:
		_slab(st, Vector2(pil[0], pil[1]), kf - 0.2, pil[2], pil[3], false)
	_add_mesh(shells, "Felspfeiler", st, CAVE_MAT, 46.0, false)
	# Schwebender Stein: eigenes Mesh, extend_level_4.gd hängt es an die bewegte Plattform.
	_spec = {"wet": false, "timber": false, "wet_hi": 9999.0, "wet_lo": 9999.0, "floor_y": -0.5, "ceil_y": 0.2, "amp": 1.0, "x0": -2.0, "x1": 2.0}
	st = _new_tool()
	_slab(st, Vector2.ZERO, -0.55, 0.0, (ext.FLOAT_SIZE as Vector3).x * 0.53, true)
	st.generate_normals()
	var float_mesh := st.commit()
	print("res://assets/cave/meshes/l4_schwebestein.res ", ResourceSaver.save(float_mesh, "res://assets/cave/meshes/l4_schwebestein.res"))


## Mehrere Stirnflächen in einem Mesh: [z, facing, xa, xb, ya, yb] wie _cap_panel.
func _panels(parent: Node, node_name: String, y0: float, y1: float, panels: Array) -> void:
	_spec = {"wet": false, "timber": false, "wet_hi": 9999.0, "wet_lo": 9999.0, "floor_y": y0, "ceil_y": y1, "amp": 1.0, "x0": -20.0, "x1": 20.0, "relief": _relief * 0.6, "fade_u": 0.8}
	var st := _new_tool()
	for p in panels:
		_cap_panel(st, p[0], p[1], p[2], p[3], p[4], p[5])
	_add_mesh(parent, node_name, st, CAVE_MAT, 46.0, false)


## Felsplatte oder Pfeiler: rauer Rand wie _rock_post, oben flach geschlossen, auf Wunsch
## auch unten (schwebender Stein).
func _slab(st: SurfaceTool, at: Vector2, y0: float, y1: float, radius: float, bottom: bool) -> void:
	_rock_post(st, at, y0, y1, radius)
	var segments := 18
	for cap in ([y1, y0] if bottom else [y1]):
		var y: float = cap
		var up := y == y1
		var base_index := _vertex_cursor
		var centre := Vector3(at.x, y + (0.03 if up else -0.03), at.y)
		st.set_color(_color(centre, "floor"))
		st.add_vertex(centre)
		_vertex_cursor += 1
		for i in segments + 1:
			var angle := TAU * float(i % segments) / float(segments)
			st.set_color(_color(centre, "floor"))
			st.add_vertex(_post_point(at, y, angle, radius))
			_vertex_cursor += 1
		for i in segments:
			st.add_index(base_index)
			if up:
				st.add_index(base_index + 1 + i)
				st.add_index(base_index + 2 + i)
			else:
				st.add_index(base_index + 2 + i)
				st.add_index(base_index + 1 + i)
			_tris += 1


## Randpunkt von _rock_post bei Höhe y und Winkel angle.
func _post_point(at: Vector2, y: float, angle: float, radius: float) -> Vector3:
	var dir := Vector3(cos(angle), 0.0, sin(angle))
	var base := Vector3(at.x, y, at.y) + dir * radius
	var band := y / 1.1 + _n(base * 0.45 + Vector3(5.0, 0.0, -9.0)) * 0.8
	var r := radius + _n(base * 0.9 + Vector3(3.0, 0.0, 8.0)) * 0.16 - smoothstep(0.4, 0.75, band - floorf(band)) * 0.09
	return Vector3(at.x, y, at.y) + dir * r


## Labyrinth: Boden und Decke über das ganze Raster, jede feste Kante ein Felsblock.
## Durchgehende Felsläufe (level5_maze.gd rock_runs), etwas dünner als die Kollision.
func _maze(parent: Node) -> void:
	var maze = load("res://tools/act2/level5_maze.gd")
	var p: float = maze.PITCH
	var west: float = maze.X_WEST
	var east: float = maze.x_east()
	var north: float = maze.Z_NORTH
	var south: float = maze.z_south() - 0.7
	var ceiling: float = maze.CEILING
	_spec = {"wet": false, "timber": false, "wet_hi": -50.0, "wet_lo": -58.0, "floor_y": 0.0, "ceil_y": ceiling - 0.12, "amp": 1.0, "x0": west - 20.0, "x1": east + 20.0}
	var st := _new_tool()
	_grid(st, Vector3(west - 0.5, 0.0, south), Vector3(east - west + 1.0, 0, 0), Vector3(0, 0, north + 0.3 - south), "floor", [], Vector3.UP)
	_grid(st, Vector3(west - 0.5, ceiling - 0.12, north + 0.3), Vector3(east - west + 1.0, 0, 0), Vector3(0, 0, south - north - 0.3), "ceil", [], Vector3.DOWN)
	_add_mesh(parent, "LabyrinthBoden", st, CAVE_MAT, 46.0, false)
	# Durchgehende Läufe statt einzelner Kanten: keine Fugen zwischen geraden Stücken.
	# Die Blöcke sind etwas dünner als die Kollision (1.0 m) und wölben sich bis zu ihr.
	# Relief schwächer als in den Gängen: die Läufe stehen frei im Gang, einzelne Buckel ragen
	# etwas über die Kollision (1.0 m dick) hinaus.
	_spec = {"wet": false, "timber": false, "wet_hi": 9999.0, "wet_lo": 9999.0, "floor_y": 0.0, "ceil_y": ceiling, "amp": 0.35, "x0": west, "x1": east, "relief": _relief * 0.25, "fade_u": 0.6}
	# An Enden, Ecken und Abzweigen bleibt das Relief flach: dort stößt ein Lauf an die Seite
	# eines anderen, und eine Wölbung ließe neben dem Stoß einen Schlitz offen.
	# Knoten: Enden der Läufe und Pfosten, an denen Läufe beider Richtungen zusammenkommen.
	var nodes: Array[Vector2] = []
	var posts := {true: {}, false: {}}
	for run in maze.rock_runs():
		var a: Vector3 = run["from"]
		var b: Vector3 = run["to"]
		nodes.append(Vector2(a.x, a.z))
		nodes.append(Vector2(b.x, b.z))
		var count := int(round(a.distance_to(b) / p))
		for k in count + 1:
			var at := a.lerp(b, float(k) / float(maxi(count, 1)))
			posts[run["along_x"]]["%.2f/%.2f" % [at.x, at.z]] = Vector2(at.x, at.z)
	for key in posts[true]:
		if posts[false].has(key):
			nodes.append(posts[true][key])
	_spec["nodes"] = nodes
	st = _new_tool()
	# Seit die Flächen nach außen zeigen, sieht man die nahe Seite: dünner Kern, flache
	# Wölbung, damit der Fels kaum über die Kollision (0,5 m ab Mitte) in den Gang ragt.
	var half := 0.22
	for run in maze.rock_runs():
		var a: Vector3 = run["from"]
		var b: Vector3 = run["to"]
		var mn := Vector3(minf(a.x, b.x), -0.2, minf(a.z, b.z)) - Vector3(half, 0, half)
		var mx := Vector3(maxf(a.x, b.x), ceiling + 0.2, maxf(a.z, b.z)) + Vector3(half, 0, half)
		_rock_faces(st, AABB(mn, mx - mn), 0.12)
	# Runde Felspfeiler an Enden, Ecken und Abzweigen: sonst endeten die Wände als glatte
	# Scheiben mit scharfen Kanten.
	if _relief > 0.0:
		var done := {}
		for node: Vector2 in nodes:
			var key := "%.2f/%.2f" % [node.x, node.y]
			if done.has(key):
				continue
			done[key] = true
			_rock_post(st, node, -0.2, ceiling + 0.2, 0.7)
	_add_mesh(parent, "LabyrinthWaende", st, CAVE_MAT, 46.0, false)


## Unregelmäßiger, senkrechter Felspfeiler um (x, z): Radius schwankt mit Rauschen, waagerechte
## Bänke wie bei den Wänden. Die Fläche zeigt nach außen.
func _rock_post(st: SurfaceTool, at: Vector2, y0: float, y1: float, radius: float) -> void:
	var segments := 18
	var rows := maxi(2, int(round((y1 - y0) / RELIEF_STEP)))
	var positions := PackedVector3Array()
	var colors := PackedColorArray()
	positions.resize((segments + 1) * (rows + 1))
	colors.resize(positions.size())
	for j in rows + 1:
		var y := lerpf(y0, y1, float(j) / float(rows))
		for i in segments + 1:
			var angle := TAU * float(i % segments) / float(segments)
			var dir := Vector3(cos(angle), 0.0, sin(angle))
			var base := Vector3(at.x, y, at.y) + dir * radius
			var band := y / 1.1 + _n(base * 0.45 + Vector3(5.0, 0.0, -9.0)) * 0.8
			var r := radius + _n(base * 0.9 + Vector3(3.0, 0.0, 8.0)) * 0.16 - smoothstep(0.4, 0.75, band - floorf(band)) * 0.09
			var idx := j * (segments + 1) + i
			positions[idx] = Vector3(at.x, y, at.y) + dir * r
			colors[idx] = _color(base, "wall")
	_commit_grid(st, positions, colors, segments, rows, [])


## Vier Seitenflächen eines Felsblocks (oben deckt die Decke ab).
## o: jede Fläche reicht so weit über die Ecken hinaus. Jede wölbt sich in ihre eigene
## Richtung; ohne Überstand klafften an den Kanten senkrechte Schlitze.
func _rock_faces(st: SurfaceTool, box: AABB, o: float = 0.0) -> void:
	var p: Vector3 = box.position
	var s: Vector3 = box.size
	# Vorderseite ist V×U (siehe _commit_grid): jede Fläche zeigt aus dem Block heraus.
	# Früher liefen die U-Achsen andersherum: die Flächen zeigten in den Block, man sah von
	# außen nur die Innenseite der gegenüberliegenden Fläche (halb unsichtbare Wände, dunkle
	# Schlitze neben den Pfeilern).
	_grid(st, Vector3(p.x, p.y, p.z + s.z + o), Vector3(0, 0, -s.z - 2.0 * o), Vector3(0, s.y, 0), "wall", [], Vector3(-1, 0, 0))
	_grid(st, Vector3(p.x + s.x, p.y, p.z - o), Vector3(0, 0, s.z + 2.0 * o), Vector3(0, s.y, 0), "wall", [], Vector3(1, 0, 0))
	_grid(st, Vector3(p.x + s.x + o, p.y, p.z + s.z), Vector3(-s.x - 2.0 * o, 0, 0), Vector3(0, s.y, 0), "wall", [], Vector3(0, 0, 1))
	_grid(st, Vector3(p.x - o, p.y, p.z), Vector3(s.x + 2.0 * o, 0, 0), Vector3(0, s.y, 0), "wall", [], Vector3(0, 0, -1))


## Geröllpfropfen der Sprengwände (blast_wall.gd), um den Ursprung, Unterkante knapp im Boden.
## Liegt nur als Mesh vor; build_act2.gd hängt ihn in jede Sprengwand.
func _blast_plug() -> void:
	_spec = {"wet": false, "timber": false, "wet_hi": 9999.0, "wet_lo": 9999.0, "floor_y": 0.0, "ceil_y": 3.0, "amp": 1.0, "x0": -2.15, "x1": 2.15}
	var st := _new_tool()
	var box := _aabb(-2.15, -0.1, -0.3, 2.15, 3.2, 0.3)
	_rock_faces(st, box)
	st.generate_normals()
	var mesh := _with_lods(st.commit())
	var path := "res://assets/cave/meshes/l5_sprengpfropfen.res"
	print(path, " ", ResourceSaver.save(mesh, path))


func _level_6() -> Node3D:
	_prefix = "l6"
	_relief = 0.0
	var root := _root("PassFels", ["Windfels1"])
	root.set("solid_shells", true)
	var shells := Node3D.new()
	shells.name = "Schalen"
	root.add_child(shells)
	# Eine durchgehende Felswand je Seite vom Stollenausgang bis hinter das Portal. Früher waren
	# es getrennte Bänder je Abschnitt; an Rampen, Wand 2 und dem Schneebrett klafften Lücken.
	_pass_wall(shells, "WandL", -1.0)
	_pass_wall(shells, "WandR", 1.0)
	_pass_back(shells)
	_pass_ground(shells)
	_crevasse_beds(shells)
	_pass_limits(root)
	# Die Windfelsen reichen bis in die Passwand und über Kopfhöhe (früher dünne Finnen mit Spalt
	# dahinter und flacher Moosplatte oben).
	_crag(shells, "Windfels1", _aabb(2.7, 1.05, -19.7, 4.6, 6.5, -14.3))
	_side_cave(shells)
	_props_level_6(root)
	return root


# ---------- Level 6: durchgehende Passwände ----------

## Begehbare Fläche je z (aus build_act2.gd _level_6): [z, Rand links, Rand rechts, Boden unten, Boden oben].
## Rand = Abstand der Bodenkante von x = 0. Zwischen zwei Zeilen wird linear gemischt.
const PASS_PROFILE := [
	[10.0, 3.0, 3.0, 0.0, 0.0],
	[2.0, 3.0, 3.0, 0.0, 0.0],
	[-6.0, 3.0, 3.0, 1.0, 1.0],
	[-8.0, 3.0, 3.0, 1.0, 1.0],
	[-16.0, 3.0, 3.0, 2.0, 2.0],
	[-28.6, 3.0, 3.0, 2.0, 2.0],
	[-29.4, 3.3, 3.3, 2.0, 7.0],     # Wand 1: Fels weitet sich langsam (keine sonnige Stufe)
	[-30.5, 3.6, 3.6, 7.0, 7.0],
	[-32.0, 4.0, 4.0, 7.0, 7.0],
	[-41.5, 4.0, 4.0, 7.0, 7.0],
	[-43.0, 3.0, 3.4, 3.8, 8.0],     # Grat: unten das Schneebrett, oben Brücke und Rampen
	[-57.0, 3.0, 3.4, 3.8, 8.5],
	[-59.5, 2.2, 2.2, 8.5, 8.5],     # Engstelle sanft (früher 1,2 m Versatz auf 1,5 m)
	[-62.0, 2.2, 2.2, 8.5, 9.0],
	[-62.8, 6.3, 2.2, 8.5, 9.2],     # Nische mit dem Brunnen (links bei x = -5)
	[-69.2, 6.3, 2.2, 9.0, 10.0],
	[-70.0, 2.2, 2.2, 10.0, 10.0],
	[-73.0, 2.2, 2.2, 10.0, 16.0],
	[-74.0, 2.8, 2.8, 16.0, 16.0],     # hinter Wand 2 weitet sich der Pass schräg (keine Stufe)
	[-76.0, 4.0, 4.0, 16.0, 16.0],
	[-86.5, 4.0, 4.0, 16.0, 16.0],
	[-88.5, 9.0, 9.0, 16.0, 16.0],     # Gletscherfeld (zwei Spalten, siehe build_act2.gd)
	[-145.5, 9.0, 9.0, 16.0, 16.0],
	[-147.2, 4.4, 4.4, 16.0, 16.0],    # Eisfall: Wand 3 (bis y 20,5), Absatz, Wand 4 (bis y 25)
	[-147.8, 4.4, 4.4, 16.0, 20.5],
	[-150.1, 4.4, 4.4, 20.5, 25.0],
	[-154.3, 4.4, 4.4, 25.0, 25.0],
	[-156.0, 8.0, 8.0, 25.0, 25.0],    # Aussicht mit Portal
	[-180.0, 8.0, 8.0, 25.0, 25.0],
]
const PASS_Z_END := -180.0
## Durchgang in der linken Passwand zum Seitenweg (Schamane), als AABB in Weltkoordinaten.
const SIDE_DOOR := AABB(Vector3(-8.5, 9.3, -65.4), Vector3(3.0, 3.3, 2.4))
## Lücken in den unsichtbaren Passgrenzen: [Seite, z oben, z unten].
const LIMIT_GAPS := [[-1.0, -62.75, -65.65]]   # Boxen ragen 0,25 m über ihr Ende
## Abstand Bodenkante -> Felsfuß und Höhe der Wand über dem höchsten Boden.
const PASS_GAP := 0.75
const PASS_RISE := 7.5


## Oberseite des Wegs entlang z: [z, y]. Zwei Punkte mit gleichem z sind eine senkrechte Stufe,
## sie liegt jeweils im Inneren der Eiswand. Ein Teilstück endet an jeder Gletscherspalte.
const GROUND_LINES := [
	[[10.2, 0.0], [2.0, 0.0], [-6.0, 1.0], [-8.0, 1.0], [-16.0, 2.0], [-29.9, 2.0], [-29.9, 7.0], [-42.0, 7.0],
		[-56.0, 8.5], [-58.0, 8.5], [-68.0, 10.0], [-73.8, 10.0], [-73.8, 16.0], [-104.3, 16.0]],
	[[-107.2, 16.0], [-124.3, 16.0]],
	[[-127.2, 16.0], [-150.4, 16.0], [-150.4, 20.5], [-153.9, 20.5], [-153.9, 25.0], [-178.2, 25.0]],
]
const GROUND_DROP := 0.03      ## so weit liegt der Firn unter den Bodenplatten
const GROUND_SKIRT := 1.9      ## so weit reicht er seitlich unter die Felswand
const CREVASSE_FLOOR := 8.3
const SNOW_FILL := "res://assets/level6/snow_fill.tres"
const ICE_DEEP := "res://assets/level6/ice_deep.tres"


## Durchgehender Firn dicht unter den Bodenplatten, breiter als der Weg. Zwischen den Platten,
## an den Übergängen verschieden breiter Stücke und vor den Eiswänden blieben sonst Lücken, durch
## die man auf die grüne Ebene unter dem Pass sah. Fest wie die Felsschalen (solid_shells).
func _pass_ground(parent: Node) -> void:
	var st := _new_tool()
	for line: Array in GROUND_LINES:
		for i in line.size() - 1:
			var a: Array = line[i]
			var b: Array = line[i + 1]
			var count := maxi(1, ceili((float(a[0]) - float(b[0])) / 0.5))
			for k in count:
				_ground_strip(st, lerpf(a[0], b[0], float(k) / count), lerpf(a[1], b[1], float(k) / count),
						lerpf(a[0], b[0], float(k + 1) / count), lerpf(a[1], b[1], float(k + 1) / count))
	_add_mesh(parent, "Firnboden", st, SNOW_FILL, 140.0, false)


## Ein Querstreifen von z0 (Süden) nach z1, vier Felder breit.
func _ground_strip(st: SurfaceTool, z0: float, y0: float, z1: float, y1: float) -> void:
	var row0 := _pass_row(z0)
	var row1 := _pass_row(z1)
	var from := [-float(row0[1]) - GROUND_SKIRT, float(row0[2]) + GROUND_SKIRT]
	var to := [-float(row1[1]) - GROUND_SKIRT, float(row1[2]) + GROUND_SKIRT]
	for k in 4:
		var a := Vector3(lerpf(from[0], from[1], k / 4.0), y0 - GROUND_DROP, z0)
		var b := Vector3(lerpf(from[0], from[1], (k + 1) / 4.0), y0 - GROUND_DROP, z0)
		var c := Vector3(lerpf(to[0], to[1], (k + 1) / 4.0), y1 - GROUND_DROP, z1)
		var d := Vector3(lerpf(to[0], to[1], k / 4.0), y1 - GROUND_DROP, z1)
		_quad(st, a, b, c, d)


## Viereck, von oben bzw. von Süden gesehen im Uhrzeigersinn: d c / a b.
func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for p: Vector3 in [a, d, c, a, c, b]:
		st.set_smooth_group(-1)
		st.add_vertex(p)


## Grund und Seiten der beiden Gletscherspalten: tiefes Eis statt Blick ins Tal.
func _crevasse_beds(parent: Node) -> void:
	var st := _new_tool()
	for span: Array in [[-104.0, -107.5], [-124.0, -127.5]]:
		var z0: float = span[0] + 0.2
		var z1: float = span[1] - 0.2
		var low := CREVASSE_FLOOR
		_quad(st, Vector3(-9.8, low, z0), Vector3(9.8, low, z0), Vector3(9.8, low, z1), Vector3(-9.8, low, z1))
		# Seiten bis unter den Felsfuß
		_quad(st, Vector3(-9.5, low, z0), Vector3(-9.5, low, z1), Vector3(-9.5, 16.4, z1), Vector3(-9.5, 16.4, z0))
		_quad(st, Vector3(9.5, low, z1), Vector3(9.5, low, z0), Vector3(9.5, 16.4, z0), Vector3(9.5, 16.4, z1))
	_add_mesh(parent, "Spaltengrund", st, ICE_DEEP, 140.0, false)


## Unsichtbare senkrechte Grenzen knapp hinter der Bodenkante, je Seite entlang PASS_PROFILE.
## Ohne sie sprang man über die niedrigen Randsteine in den Spalt vor der Felswand oder
## hüpfte die unteren, flacheren Felsreihen hinauf.
func _pass_limits(parent: Node) -> void:
	var body := StaticBody3D.new()
	body.name = "Passgrenze"
	body.collision_layer = 1
	body.collision_mask = 0
	parent.add_child(body)
	var rows: Array = PASS_PROFILE
	for side in [-1.0, 1.0]:
		for i in range(1, rows.size()):
			var a: Array = rows[i - 1]
			var b: Array = rows[i]
			var col := 1 if side < 0.0 else 2
			var lo := minf(float(a[3]), float(b[3])) - 1.0
			var hi := maxf(float(a[4]), float(b[4])) + 12.0
			var pa_full := Vector2(side * (float(a[col]) + 0.3), float(a[0]))
			var pb_full := Vector2(side * (float(b[col]) + 0.3), float(b[0]))
			for piece in _limit_pieces(side, pa_full, pb_full):
				_limit_box(body, side, piece[0], piece[1], lo, hi)


## Teilstücke einer Grenze ohne die Lücken aus LIMIT_GAPS.
func _limit_pieces(side: float, pa: Vector2, pb: Vector2) -> Array:
	var pieces := [[pa, pb]]
	for gap in LIMIT_GAPS:
		if float(gap[0]) != side:
			continue
		var g_hi := float(gap[1])
		var g_lo := float(gap[2])
		var out := []
		for p in pieces:
			var a: Vector2 = p[0]
			var b: Vector2 = p[1]
			var z_hi := maxf(a.y, b.y)
			var z_lo := minf(a.y, b.y)
			if g_lo >= z_hi or g_hi <= z_lo:
				out.append(p)
				continue
			var at := func(z: float) -> Vector2: return a.lerp(b, (z - a.y) / (b.y - a.y))
			if z_hi > g_hi:
				out.append([at.call(z_hi), at.call(g_hi)])
			if z_lo < g_lo:
				out.append([at.call(g_lo), at.call(z_lo)])
		pieces = out
	return pieces


func _limit_box(body: Node3D, side: float, pa: Vector2, pb: Vector2, lo: float, hi: float) -> void:
	var length := pa.distance_to(pb)
	if length < 0.01:
		return
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, hi - lo, length + 0.5)
	shape.shape = box
	var mid := (pa + pb) * 0.5
	var dir := (pb - pa).normalized()
	# Box liegt mit der Innenseite auf der Linie (0,3 m hinter der Bodenkante)
	var outward := Vector2(side, 0.0)
	var center := mid + outward * 0.25
	shape.position = Vector3(center.x, (lo + hi) * 0.5, center.y)
	shape.rotation.y = atan2(dir.x, dir.y)
	body.add_child(shape)


func _pass_row(z: float) -> Array:
	var rows: Array = PASS_PROFILE
	if z >= rows[0][0]:
		return rows[0]
	for i in range(1, rows.size()):
		var a: Array = rows[i - 1]
		var b: Array = rows[i]
		if z >= b[0]:
			var t: float = (z - float(a[0])) / (float(b[0]) - float(a[0]))
			var out := [z]
			for k in range(1, 5):
				out.append(lerpf(a[k], b[k], t))
			return out
	return rows[rows.size() - 1]


## Wandhöhe: höchster Boden in der Nähe, damit die Oberkante ruhig läuft und nicht springt.
func _pass_top(z: float) -> float:
	var top := -INF
	var dz := -8.0
	while dz <= 8.0:
		top = maxf(top, float(_pass_row(z + dz)[4]))
		dz += 1.0
	return top + PASS_RISE


func _pass_floor(z: float) -> float:
	var low := INF
	var dz := -2.0
	while dz <= 2.0:
		low = minf(low, float(_pass_row(z + dz)[3]))
		dz += 0.5
	return low


## Eine Seite als Band entlang z. Unten setzt der Fels knapp unter der Bodenkante an (kein Blick
## in den Abgrund zwischen Weg und Wand), läuft schräg zum Wandfuß und dann senkrecht hoch.
func _pass_wall(parent: Node, node_name: String, side: float) -> void:
	var z_start := 9.6
	var z_end := PASS_Z_END
	var nu := _steps(z_start - z_end)
	var rows_wall := 24
	var nv := rows_wall + 2
	var cols := nu + 1
	var positions := PackedVector3Array()
	var colors := PackedColorArray()
	positions.resize(cols * (nv + 1))
	colors.resize(positions.size())
	var outward := Vector3(side, 0, 0)
	for i in cols:
		var u := float(i) / float(nu)
		# Links läuft u mit z, rechts gegen z: so zeigen beide Flächen in den Gang.
		var z: float = lerpf(z_end, z_start, u) if side < 0.0 else lerpf(z_start, z_end, u)
		var row := _pass_row(z)
		var edge: float = row[1] if side < 0.0 else row[2]
		var floor_lo := _pass_floor(z)
		var top := _pass_top(z)
		_spec = {"wet": false, "timber": false, "wet_hi": 9999.0, "wet_lo": 9999.0, "floor_y": floor_lo, "ceil_y": top, "amp": 1.7, "x0": -edge, "x1": edge}
		var wall_x := edge + PASS_GAP
		for j in nv + 1:
			var base: Vector3
			var damp := 1.0
			if j == 0:
				# Unter der Bodenkante, damit kein Spalt zwischen Weg und Fels bleibt
				base = Vector3(side * (edge - 0.15), floor_lo - 0.6, z)
				damp = 0.15
			elif j == 1:
				base = Vector3(side * (edge + PASS_GAP * 0.55), floor_lo + 0.15, z)
				damp = 0.5
			else:
				var v := float(j - 2) / float(rows_wall)
				base = Vector3(side * wall_x, lerpf(floor_lo + 0.7, top, v), z)
			_outward = outward
			var idx := j * cols + i
			positions[idx] = base + _displace(base, "wall") * damp
			colors[idx] = _color(base, "wall")
	var st := _new_tool()
	_commit_grid(st, positions, colors, nu, nv, [SIDE_DOOR] if side < 0.0 else [])
	_add_mesh(parent, node_name, st, MOUNTAIN_MAT, 140.0, true)


## Seitenweg zum Schamanen: Spalte nach Westen und Höhle (Maße wie in build_act2.gd _seitenweg).
## Die Röhren laufen im Builder entlang z; der Knoten ist um 90° gedreht (lokal z = Welt x).
func _side_cave(parent: Node) -> void:
	var side := Node3D.new()
	side.name = "Seitenweg"
	side.position = Vector3(-6.4, 0.0, -64.2)
	side.rotation_degrees.y = 90.0
	parent.add_child(side)
	var floor_y := 9.7
	# Decke breiter als der Gang, und an der Höhlentür eine Laibung, die etwas enger ist als die
	# Spalte und über deren Ende greift. Sonst sieht man an den Fugen hinaus.
	_ceil_pad = 0.6
	_tunnel(side, "Spalte", -1.15, 1.15, -0.5, -11.0, floor_y, 2.9, false, false, 9999.0, 9999.0, [], 0.0, 0.0, 0.0, 0.6)
	_tunnel(side, "Schamanenhoehle", -4.0, 4.0, -11.6, -21.6, floor_y, 5.0, false, false, 9999.0, 9999.0, [], 0.6, 0.6)
	_ceil_pad = 0.0
	_cap(side, "HoehleNord", -11.6, -1, -4.0, 4.0, floor_y - 0.4, floor_y + 5.3, _door(0.88, floor_y, floor_y + 2.3), floor_y, 1.2)
	_cap(side, "HoehleEnde", -21.6, 1, -4.0, 4.0, floor_y - 0.4, floor_y + 5.3, AABB(), floor_y)


## Rückwand hinter dem Start: Fels quer über den Pass, damit man nicht ins Leere schaut.
func _pass_back(parent: Node) -> void:
	_spec = {"wet": false, "timber": false, "wet_hi": 9999.0, "wet_lo": 9999.0, "floor_y": 0.0, "ceil_y": 9.0, "amp": 1.4, "x0": -4.5, "x1": 4.5}
	var st := _new_tool()
	_cap_panel(st, 9.4, -1.0, -4.6, 4.6, -1.0, 9.0)
	_add_mesh(parent, "Rueckwand", st, MOUNTAIN_MAT, 140.0, true)


func _root(node_name: String, hide: Array) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	root.set_script(load("res://scripts/cave_dressing.gd"))
	var names := PackedStringArray()
	for entry in hide:
		names.append(str(entry))
	root.set("hide_bodies", names)
	return root


## floor_holes: Löcher im Boden (AABB), z. B. die Schachtöffnung.
func _tunnel(parent: Node, node_name: String, x0: float, x1: float, z_pos: float, z_neg: float, floor_y: float, ceiling: float, wet: bool, timber: bool, wet_hi: float = 9999.0, wet_lo: float = 9999.0, floor_holes: Array = [], ext_pos: float = 0.0, ext_neg: float = 0.0, floor_ext_pos: float = 0.0, floor_ext_neg: float = 0.0) -> void:
	_spec = {
		"wet": wet, "timber": timber, "wet_hi": wet_hi, "wet_lo": wet_lo,
		"floor_y": floor_y, "ceil_y": floor_y + ceiling - 0.12, "amp": 1.0,
		"x0": x0 + 0.22, "x1": x1 - 0.22,
		"relief": _relief, "fade_u": 1.2, "fade_v": 0.7, "z_ends": [minf(z_pos, z_neg), maxf(z_pos, z_neg)],
	}
	var st := _new_tool()
	var ix0: float = _spec["x0"]
	var ix1: float = _spec["x1"]
	var y0: float = floor_y
	var y1: float = _spec["ceil_y"]
	var z0: float = minf(z_pos, z_neg)
	var z1: float = maxf(z_pos, z_neg)
	# Der Boden reicht unter die Wände: die Wände sind nach außen versetzt, sonst bleibt
	# an der Fuge ein Spalt, durch den man ins Schwarze sieht.
	var skirt := 0.0 if ceiling < 1.2 else FLOOR_SKIRT
	_grid(st, Vector3(ix0 - skirt, y0, z0 - floor_ext_neg), Vector3(ix1 - ix0 + 2.0 * skirt, 0, 0), Vector3(0, 0, z1 + floor_ext_pos - z0 + floor_ext_neg), "floor", floor_holes, Vector3.UP)
	if ceiling < 1.2:
		_add_mesh(parent, node_name, st, CAVE_MAT, 46.0, false)
		return
	# Wände und Decke dürfen über die Enden hinaus in den Fels hinter einer Stirnseite reichen.
	var wz0 := z0 - ext_neg
	var wz1 := z1 + ext_pos
	_grid(st, Vector3(ix0, y0 - 0.18, wz0), Vector3(0, 0, wz1 - wz0), Vector3(0, y1 - y0 + 0.36, 0), "wall", [], Vector3(-1, 0, 0))
	_grid(st, Vector3(ix1, y0 - 0.18, wz1), Vector3(0, 0, wz0 - wz1), Vector3(0, y1 - y0 + 0.36, 0), "wall", [], Vector3(1, 0, 0))
	# U = +X, V = -Z, Normale -Y: die Decke zeigt zum Spieler. Etwas breiter als der Gang,
	# damit sie über die nach außen gewölbten Wände reicht.
	var pad := maxf(_ceil_pad, 0.35 if _relief > 0.0 else 0.0)
	_grid(st, Vector3(ix0 - pad, y1, wz1), Vector3(ix1 - ix0 + 2.0 * pad, 0, 0), Vector3(0, 0, wz0 - wz1), "ceil", [], Vector3.DOWN)
	_add_mesh(parent, node_name, st, CAVE_MAT, 46.0, false)


## Tür in einer Stirnseite: halbe Breite, Unterkante, Oberkante (x um 0).
func _door(half: float, y_bottom: float, y_top: float) -> AABB:
	return _aabb(-half, y_bottom, -1.0, half, y_top, 1.0)


## Stirnseite bei z. facing +1: der Spieler steht bei größerem z (Fläche zeigt nach +z),
## -1: bei kleinerem z. Sie reicht 0.5 m über x0/x1 hinaus in die Seitenwände.
## Mit Tür besteht sie aus drei Platten (links, rechts, darüber) mit genauen Türkanten;
## ein Loch im Raster wäre auf 0.5 m genau gerundet und ließe Fugen offen.
## sill_y: Boden der Halle. Darunter liegt ein schmaler Streifen über die Fuge zwischen den
## Böden der Halle und des Gangs (dort blieb ein feiner Schlitz).
## reveal: Tiefe der Türlaibung (m). Dann bekommt die Tür Seiten- und Deckenflächen und
## dahinter eine zweite Stirnseite zum Gang hin: die Wand wirkt so dick wie Fels, nicht wie
## eine Platte mit Loch. 0 = keine Laibung (z. B. wenn dahinter ein Schacht liegt).
func _cap(parent: Node, node_name: String, z: float, facing: float, x0: float, x1: float, y0: float, y1: float, door: AABB, sill_y: float = NAN, reveal: float = 0.0) -> void:
	_spec = {"wet": false, "timber": false, "wet_hi": 9999.0, "wet_lo": 9999.0, "floor_y": y0, "ceil_y": y1, "amp": 1.0, "x0": x0, "x1": x1, "relief": _relief * 0.8, "fade_u": 1.2, "y_band": [y0 + 0.5, y1 - 0.5]}
	var st := _new_tool()
	var ax0 := x0 - 0.5
	var ax1 := x1 + 0.5
	if door.size == Vector3.ZERO:
		_cap_panel(st, z, facing, ax0, ax1, y0, y1)
	else:
		var dx0 := door.position.x
		var dx1 := door.position.x + door.size.x
		var dy1 := door.position.y + door.size.y
		_cap_panel(st, z, facing, ax0, dx0, y0, dy1 + 0.05)
		_cap_panel(st, z, facing, dx1, ax1, y0, dy1 + 0.05)
		_cap_panel(st, z, facing, ax0, ax1, dy1, y1)
		if reveal > 0.0:
			_door_reveal(st, z, facing, ax0, ax1, y0, y1, dx0, dx1, dy1, reveal)
	if not is_nan(sill_y):
		_grid(st, Vector3(ax0, sill_y - 0.1, z - 0.6), Vector3(ax1 - ax0, 0, 0), Vector3(0, 0, 1.2), "floor", [], Vector3.UP)
	_add_mesh(parent, node_name, st, CAVE_MAT, 46.0, false)


## Laibung einer Tür: links, rechts und oben je eine Felsfläche in die Öffnung hinein, und
## in der Tiefe der Laibung eine zweite Stirnseite, die zum Gang hinter der Tür zeigt.
func _door_reveal(st: SurfaceTool, z: float, facing: float, ax0: float, ax1: float, y0: float, y1: float,
		dx0: float, dx1: float, dy1: float, depth: float) -> void:
	var zb := z - facing * depth
	var za := minf(z, zb) - 0.05
	var zc := maxf(z, zb) + 0.05
	var len := zc - za
	var keep: float = _spec["relief"]
	var keep_amp: float = _spec["amp"]
	_spec["relief"] = 0.0
	_spec["amp"] = 0.4
	# Seiten zeigen in die Öffnung, die Decke nach unten. Alle greifen 0,25 m übereinander,
	# weil die Felsflächen nach außen versetzt sind (sonst offene Ecken).
	_grid(st, Vector3(dx0, y0, za), Vector3(0, 0, len), Vector3(0, dy1 + 0.25 - y0, 0), "wall", [], Vector3(-1, 0, 0))
	_grid(st, Vector3(dx1, y0, zc), Vector3(0, 0, -len), Vector3(0, dy1 + 0.25 - y0, 0), "wall", [], Vector3(1, 0, 0))
	_grid(st, Vector3(dx0 - 0.25, dy1, zc), Vector3(dx1 - dx0 + 0.5, 0, 0), Vector3(0, 0, -len), "wall", [], Vector3.UP)
	# Rückseite zum Gang hin (zeigt entgegengesetzt zur Stirnseite).
	_cap_panel(st, zb, -facing, ax0, dx0, y0, dy1 + 0.05)
	_cap_panel(st, zb, -facing, dx1, ax1, y0, dy1 + 0.05)
	_cap_panel(st, zb, -facing, ax0, ax1, dy1, y1)
	_spec["relief"] = keep
	_spec["amp"] = keep_amp


func _cap_panel(st: SurfaceTool, z: float, facing: float, xa: float, xb: float, ya: float, yb: float) -> void:
	if xb - xa < 0.01 or yb - ya < 0.01:
		return
	if facing > 0.0:
		# Fläche zeigt nach +Z, Fels dahinter nach -Z.
		_grid(st, Vector3(xb, ya, z), Vector3(xa - xb, 0, 0), Vector3(0, yb - ya, 0), "wall", [], Vector3(0, 0, -1))
	else:
		_grid(st, Vector3(xa, ya, z), Vector3(xb - xa, 0, 0), Vector3(0, yb - ya, 0), "wall", [], Vector3(0, 0, 1))


## exit_height > 0: die Wand nach -z bleibt unten so hoch offen (Ausgang zur unteren Ebene).
func _shaft(parent: Node, node_name: String, x: float, z: float, y_top: float, y_bottom: float, half: float, exit_height := 0.0) -> void:
	_spec = {"wet": true, "timber": false, "wet_hi": 9999.0, "wet_lo": 9999.0, "floor_y": y_bottom, "ceil_y": y_top, "amp": 0.7, "x0": x - half, "x1": x + half}
	var st := _new_tool()
	var y0 := y_bottom
	var y1 := y_top
	var x0 := x - half
	var x1 := x + half
	var z0 := z - half
	var z1 := z + half
	# Wände etwas über Ober- und Unterkante hinaus, Boden unten (vorher eine flache Kiste).
	var wy0 := y0 - 0.25
	var wy1 := y1 + 0.25
	# Jede Wand wölbt sich in ihre eigene Richtung nach außen: an den Ecken klafften
	# senkrechte Schlitze. Darum reicht jede Wand 0.4 m über die Ecke hinaus.
	var o := 0.4
	_grid(st, Vector3(x0, wy0, z0 - o), Vector3(0, 0, z1 - z0 + 2.0 * o), Vector3(0, wy1 - wy0, 0), "wall", [], Vector3(-1, 0, 0))
	_grid(st, Vector3(x1, wy0, z1 + o), Vector3(0, 0, z0 - z1 - 2.0 * o), Vector3(0, wy1 - wy0, 0), "wall", [], Vector3(1, 0, 0))
	_grid(st, Vector3(x0 - o, wy0, z1), Vector3(x1 - x0 + 2.0 * o, 0, 0), Vector3(0, wy1 - wy0, 0), "wall", [], Vector3(0, 0, 1))
	var back_y0 := y0 + exit_height
	_grid(st, Vector3(x1 + o, back_y0, z0), Vector3(x0 - x1 - 2.0 * o, 0, 0), Vector3(0, wy1 - back_y0, 0), "wall", [], Vector3(0, 0, -1))
	_grid(st, Vector3(x0 - 0.35, y0, z0 + 0.1), Vector3(x1 - x0 + 0.7, 0, 0), Vector3(0, 0, z1 - z0 + 0.25), "floor", [], Vector3.UP)
	_add_mesh(parent, node_name, st, CAVE_MAT, 40.0, false)


func _rockfall(parent: Node, node_name: String, box: AABB) -> void:
	_spec = {"wet": false, "timber": false, "wet_hi": 9999.0, "wet_lo": 9999.0, "floor_y": box.position.y, "ceil_y": box.position.y + box.size.y, "amp": 0.55, "x0": box.position.x, "x1": box.position.x + box.size.x}
	var st := _new_tool()
	var p: Vector3 = box.position
	var s: Vector3 = box.size
	_grid(st, Vector3(p.x, p.y, p.z), Vector3(0, 0, s.z), Vector3(0, s.y, 0), "wall", [], Vector3(-1, 0, 0))
	_grid(st, Vector3(p.x + s.x, p.y, p.z + s.z), Vector3(0, 0, -s.z), Vector3(0, s.y, 0), "wall", [], Vector3(1, 0, 0))
	_grid(st, Vector3(p.x, p.y, p.z + s.z), Vector3(s.x, 0, 0), Vector3(0, s.y, 0), "wall", [], Vector3(0, 0, 1))
	_grid(st, Vector3(p.x + s.x, p.y, p.z), Vector3(-s.x, 0, 0), Vector3(0, s.y, 0), "wall", [], Vector3(0, 0, -1))
	_grid(st, Vector3(p.x, p.y + s.y, p.z + s.z), Vector3(s.x, 0, 0), Vector3(0, 0, -s.z), "ceil", [], Vector3.DOWN)
	_add_mesh(parent, node_name, st, CAVE_MAT, 40.0, false)


func _ramp(parent: Node, node_name: String, x0: float, x1: float, z_low: float, y_low: float, z_high: float, y_high: float, ceil_low: float, ceil_high: float, wet: bool) -> void:
	_spec = {"wet": wet, "timber": false, "wet_hi": 9999.0, "wet_lo": 9999.0, "floor_y": minf(y_low, y_high), "ceil_y": maxf(y_low, y_high) + maxf(ceil_low, ceil_high), "amp": 0.65, "x0": x0, "x1": x1}
	var st := _new_tool()
	var run := absf(z_high - z_low)
	var rise := y_high - y_low
	var theta := atan2(rise, run)
	if z_high > z_low:
		theta = -theta
	var normal := Vector3(0, cos(theta), sin(theta))
	var nu := _steps(absf(x1 - x0))
	var nv := _steps(sqrt(run * run + rise * rise))
	var cols := nu + 1
	var positions := PackedVector3Array()
	var colors := PackedColorArray()
	positions.resize((nu + 1) * (nv + 1))
	colors.resize(positions.size())
	for j in nv + 1:
		var t := float(j) / float(nv)
		var z := lerpf(z_low, z_high, t)
		var y := lerpf(y_low, y_high, t)
		var ceil := lerpf(y_low + ceil_low, y_high + ceil_high, t)
		for i in nu + 1:
			var u := float(i) / float(nu)
			# Etwas breiter als der Gang: reicht unter die nach außen gewölbten Wände.
			var x := lerpf(x0 - 0.3, x1 + 0.3, u) if _ceil_pad > 0.0 else lerpf(x0, x1, u)
			var base := Vector3(x, y, z) + normal * 0.225
			var edge := clampf(minf(u, 1.0 - u) / 0.28, 0.0, 1.0)
			var n := _n(base)
			var dy := lerpf(-0.05, 0.012 * n, edge)
			var p := base + Vector3(0, dy, 0)
			var idx := j * cols + i
			positions[idx] = p
			colors[idx] = _color(p, "floor")
			if i == 0 or i == nu:
				# Seitenwand als Dreiecke direkt, unten an der Fläche, oben an der Decke.
				pass
	# Läuft die Rampe nach -z, ist das Gitter gespiegelt und die Fläche zeigte nach unten
	# (von oben unsichtbar: man sah ins Schwarze). Dann die Reihenfolge umdrehen.
	var descending_z := z_high < z_low
	if descending_z:
		_commit_grid_flipped_u(st, positions, colors, nu, nv)
	else:
		_commit_grid(st, positions, colors, nu, nv, [])
	# Decke über der Rampe (fehlte: vom Stollen aus sah man über der Rampe ins Schwarze).
	var cpos := PackedVector3Array()
	var ccol := PackedColorArray()
	cpos.resize(positions.size())
	ccol.resize(positions.size())
	for j in nv + 1:
		var t := float(j) / float(nv)
		var z := lerpf(z_low, z_high, t)
		var top := lerpf(y_low + ceil_low, y_high + ceil_high, t)
		for i in nu + 1:
			var x := lerpf(x0 - 0.3, x1 + 0.3, float(i) / float(nu))
			var base := Vector3(x, top, z)
			var hang := (0.15 + 0.35 * (0.5 + 0.5 * _n(base))) * 0.65
			var p := base + Vector3(0, -hang, 0)
			cpos[j * cols + i] = p
			ccol[j * cols + i] = _color(p, "ceil")
	if descending_z:
		_commit_grid(st, cpos, ccol, nu, nv, [])
	else:
		_commit_grid_flipped_u(st, cpos, ccol, nu, nv)
	# Seitenwände entlang der Rampe.
	for side_v in [-1.0, 1.0]:
		var side: float = side_v
		var wall_x: float = (x0 + 0.02) if side < 0.0 else (x1 - 0.02)
		var outward := Vector3(-1, 0, 0) if side < 0.0 else Vector3(1, 0, 0)
		var wpos := PackedVector3Array()
		var wcol := PackedColorArray()
		var rows := nv + 1
		var wall_nv := maxi(2, _steps(ceil_low) * (2 if _relief > 0.0 else 1))
		wpos.resize(rows * (wall_nv + 1))
		wcol.resize(wpos.size())
		for j in rows:
			var t := float(j) / float(maxi(nv, 1))
			var z := lerpf(z_low, z_high, t)
			var y := lerpf(y_low, y_high, t) + (-0.2 if _ceil_pad > 0.0 else 0.05)
			var top := lerpf(y_low + ceil_low, y_high + ceil_high, t)
			for k in wall_nv + 1:
				var v := float(k) / float(wall_nv)
				var base := Vector3(wall_x, lerpf(y, top, v), z)
				var depth := 0.02 + 0.2 * (0.5 + 0.5 * _n(base))
				if _relief > 0.0:
					var along_m := minf(t, 1.0 - t) * sqrt(run * run + rise * rise)
					var env := smoothstep(0.0, 1.2, along_m) * smoothstep(0.0, 0.7, minf(v, 1.0 - v) * (top - y))
					depth += env * _relief * _relief_depth(base)
				var p := base + outward * depth
				# U läuft die Steigung (j), V die Höhe (k).
				var idx := k * rows + j
				wpos[idx] = p
				wcol[idx] = _color(p, "wall")
		# Ungeflippt zeigt die Normale nach -X. Links muss nach +X schauen.
		if side < 0.0:
			_commit_grid_flipped_u(st, wpos, wcol, nv, wall_nv)
		else:
			_commit_grid(st, wpos, wcol, nv, wall_nv, [])
	_add_mesh(parent, node_name, st, CAVE_MAT, 46.0, false)


func _cliff_band(parent: Node, node_name: String, z_pos: float, z_neg: float, half_width: float, floor_y: float) -> void:
	_spec = {"wet": false, "timber": false, "wet_hi": 9999.0, "wet_lo": 9999.0, "floor_y": floor_y, "ceil_y": floor_y + 8.0, "amp": 1.7, "x0": -half_width, "x1": half_width}
	var z0 := minf(z_pos, z_neg)
	var z1 := maxf(z_pos, z_neg)
	var y0 := floor_y - 1.2
	var y1 := floor_y + 7.5
	for side_v in [-1.0, 1.0]:
		var side: float = side_v
		var st := _new_tool()
		var x: float = side * (half_width + 0.7)
		if side < 0.0:
			_grid(st, Vector3(x, y0, z0), Vector3(0, 0, z1 - z0), Vector3(0, y1 - y0, 0), "wall", [], Vector3(-1, 0, 0))
		else:
			_grid(st, Vector3(x, y0, z1), Vector3(0, 0, z0 - z1), Vector3(0, y1 - y0, 0), "wall", [], Vector3(1, 0, 0))
		_add_mesh(parent, node_name + ("L" if side < 0.0 else "R"), st, MOUNTAIN_MAT, 90.0, true)


func _crag(parent: Node, node_name: String, box: AABB) -> void:
	_spec = {"wet": false, "timber": false, "wet_hi": 9999.0, "wet_lo": 9999.0, "floor_y": box.position.y, "ceil_y": box.position.y + box.size.y, "amp": 1.15, "x0": box.position.x, "x1": box.position.x + box.size.x}
	var st := _new_tool()
	var p: Vector3 = box.position
	var s: Vector3 = box.size
	_grid(st, Vector3(p.x, p.y, p.z), Vector3(0, 0, s.z), Vector3(0, s.y, 0), "wall", [], Vector3(-1, 0, 0))
	_grid(st, Vector3(p.x + s.x, p.y, p.z + s.z), Vector3(0, 0, -s.z), Vector3(0, s.y, 0), "wall", [], Vector3(1, 0, 0))
	_grid(st, Vector3(p.x, p.y, p.z + s.z), Vector3(s.x, 0, 0), Vector3(0, s.y, 0), "wall", [], Vector3(0, 0, 1))
	_grid(st, Vector3(p.x + s.x, p.y, p.z), Vector3(-s.x, 0, 0), Vector3(0, s.y, 0), "wall", [], Vector3(0, 0, -1))
	_grid(st, Vector3(p.x + s.x, p.y + s.y, p.z + s.z), Vector3(-s.x, 0, 0), Vector3(0, 0, -s.z), "ceil", [], Vector3.UP)
	_add_mesh(parent, node_name, st, MOUNTAIN_MAT, 80.0, true)


func _new_tool() -> SurfaceTool:
	_vertex_cursor = 0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


func _grid(st: SurfaceTool, origin: Vector3, axis_u: Vector3, axis_v: Vector3, kind: String, holes: Array, outward: Vector3) -> void:
	_outward = outward
	var relief: float = _spec.get("relief", 0.0) if kind == "wall" else 0.0
	var step := RELIEF_STEP if relief > 0.0 else STEP
	var nu := maxi(1, int(round(axis_u.length() / step)))
	var nv := maxi(1, int(round(axis_v.length() / step)))
	var fade_u: float = _spec.get("fade_u", 1.0)
	var fade_v: float = _spec.get("fade_v", 0.0)
	var z_ends: Array = _spec.get("z_ends", [])
	var nodes: Array = _spec.get("nodes", [])
	var y_band: Array = _spec.get("y_band", [])
	var cols := nu + 1
	var positions := PackedVector3Array()
	var colors := PackedColorArray()
	positions.resize((nu + 1) * (nv + 1))
	colors.resize(positions.size())
	for j in nv + 1:
		var v := float(j) / float(nv)
		for i in nu + 1:
			var u := float(i) / float(nu)
			var base: Vector3 = origin + axis_u * u + axis_v * v
			_env = 0.0
			if relief > 0.0:
				# Zu den Rändern hin flach: dort schließen Decke, Boden, Stirnseiten und Nachbarwände
				# an, und tiefe Wölbungen ließen Schlitze offen.
				_env = smoothstep(0.0, fade_u, minf(u, 1.0 - u) * axis_u.length())
				if fade_v > 0.0:
					_env *= smoothstep(0.0, fade_v, minf(v, 1.0 - v) * axis_v.length())
				# Stirnseiten: flach dort, wo Boden und Decke der Halle anstoßen (sonst klaffte über
				# der zurückweichenden Wand ein Schlitz hinter dem Deckenrand).
				if y_band.size() == 2:
					_env *= smoothstep(0.0, 1.0, base.y - y_band[0]) * smoothstep(0.0, 1.0, y_band[1] - base.y)
				if z_ends.size() == 2:
					_env *= smoothstep(0.0, fade_u, minf(absf(base.z - z_ends[0]), absf(base.z - z_ends[1])))
				if not nodes.is_empty() and _env > 0.0:
					var near := INF
					var flat := Vector2(base.x, base.z)
					for node: Vector2 in nodes:
						near = minf(near, flat.distance_squared_to(node))
					_env *= smoothstep(0.6, 1.8, sqrt(near))
				_env *= relief
			var p := base + _displace(base, kind)
			var idx := j * cols + i
			positions[idx] = p
			colors[idx] = _color(base, kind)
	_commit_grid(st, positions, colors, nu, nv, holes)


func _commit_grid(st: SurfaceTool, positions: PackedVector3Array, colors: PackedColorArray, nu: int, nv: int, holes: Array) -> void:
	var base_index := _vertex_cursor
	for i in positions.size():
		st.set_color(colors[i])
		st.add_vertex(positions[i])
		_vertex_cursor += 1
	var cols := nu + 1
	for j in nv:
		for i in nu:
			var a := j * cols + i
			var b := a + 1
			var c := a + cols
			var d := c + 1
			var center: Vector3 = (positions[a] + positions[b] + positions[c] + positions[d]) * 0.25
			if _in_holes(center, holes):
				continue
			# Godot nimmt die entgegengesetzte Seite als Vorderseite zu V×U.
			# So zeigen Boden nach oben, Decke nach unten, Wände in den Gang.
			st.add_index(base_index + a)
			st.add_index(base_index + b)
			st.add_index(base_index + c)
			st.add_index(base_index + b)
			st.add_index(base_index + d)
			st.add_index(base_index + c)
			_tris += 2


func _commit_grid_flipped_u(st: SurfaceTool, positions: PackedVector3Array, colors: PackedColorArray, nu: int, nv: int) -> void:
	# Dieselbe Fläche, U läuft entgegengesetzt, damit die Normale zum Weg zeigt.
	var flipped := PackedVector3Array()
	var fcol := PackedColorArray()
	var cols := nu + 1
	flipped.resize(positions.size())
	fcol.resize(colors.size())
	for j in nv + 1:
		for i in nu + 1:
			var src := j * cols + (nu - i)
			var dst := j * cols + i
			flipped[dst] = positions[src]
			fcol[dst] = colors[src]
	_commit_grid(st, flipped, fcol, nu, nv, [])


func _displace(base: Vector3, kind: String) -> Vector3:
	var n := _n(base)
	var n2 := _n(base * 2.15 + Vector3(9.0, 0.0, -4.0))
	var amp: float = _spec.get("amp", 1.0)
	var floor_y: float = _spec["floor_y"]
	var ceil_y: float = _spec["ceil_y"]
	var x0: float = _spec["x0"]
	var x1: float = _spec["x1"]
	if kind == "floor":
		var edge := clampf(minf(base.x - x0, x1 - base.x) / 0.55, 0.0, 1.0)
		var dy := lerpf(-0.075 * amp, 0.014 * n2, edge)
		var side := signf(base.x - (x0 + x1) * 0.5)
		if side == 0.0:
			side = 1.0
		var scallop := (1.0 - edge) * (0.45 + 0.55 * n) * 0.14 * side
		return Vector3(scallop, dy, 0.0)
	if kind == "ceil":
		var room := maxf(0.2, ceil_y - floor_y - 2.45)
		var hang := minf(room, (0.25 + 0.75 * (n * 0.5 + 0.5)) * 0.85 * amp)
		return Vector3(n2 * 0.04, -hang, n * 0.04)
	var along := _outward
	if along.length() < 0.5:
		along = Vector3(0, 0, 1)
	var out_amp := (0.05 + (n * 0.5 + 0.5) * 0.34 + n2 * 0.06) * amp
	out_amp += sin(base.y * 2.2) * 0.025 * amp
	var inward := maxf(0.0, -n2) * 0.04
	return along * (out_amp - inward + _env * _relief_depth(base))


## Tiefe des Felsreliefs (m, nach außen): breite Wölbungen, waagerechte Bänke wie Gesteins-
## schichten und senkrechte Risse. Bis etwa 1,2 m.
func _relief_depth(base: Vector3) -> float:
	var big := _n(base * 0.5 + Vector3(31.0, 0.0, 17.0)) * 0.5 + 0.5
	var mid := _n(base * 1.1 + Vector3(-13.0, 4.0, 2.0)) * 0.5 + 0.5
	var band := base.y / 1.1 + _n(base * 0.45 + Vector3(5.0, 0.0, -9.0)) * 0.8
	var ledge := smoothstep(0.4, 0.75, band - floorf(band))
	var crack := 1.0 - absf(_n(Vector3(base.x * 1.3, base.y * 0.3, base.z * 1.3) + Vector3(-7.0, 3.0, 11.0)))
	crack = pow(crack, 6.0)
	return big * 0.5 + mid * 0.2 + ledge * 0.24 + crack * 0.26


func _color(base: Vector3, kind: String) -> Color:
	var floor_y: float = _spec["floor_y"]
	var ceil_y: float = _spec["ceil_y"]
	var span := maxf(0.3, ceil_y - floor_y)
	var h := clampf((base.y - floor_y) / span, 0.0, 1.0)
	var n := _n(base * 0.65)
	var moss := 0.0
	if kind == "wall" and h < 0.5:
		moss = clampf(0.2 + n * 0.55, 0.0, 1.0) * (1.0 - h / 0.5)
	elif kind == "floor":
		moss = clampf(0.12 + n * 0.4, 0.0, 0.6)
	var wet := 0.0
	var wet_all: bool = _spec.get("wet", false)
	var wet_hi: float = _spec.get("wet_hi", 9999.0)
	var wet_lo: float = _spec.get("wet_lo", 9999.0)
	var in_drip := base.z <= wet_hi and base.z >= wet_lo
	if wet_all and kind == "floor":
		wet = clampf(0.45 + n * 0.4, 0.2, 1.0)
	elif wet_all and kind == "wall" and h < 0.4:
		wet = 0.28
	elif in_drip and kind == "floor":
		wet = 0.75
	elif kind == "wall" and _n(Vector3(base.x * 3.0, 0.0, base.z * 3.0)) > 0.35 and h < 0.75:
		wet = 0.22 * (1.0 - h)
	var mineral := 0.0
	if kind == "ceil" or h > 0.62:
		mineral = clampf(0.15 + n * 0.6, 0.0, 0.85)
	var timber := 0.0
	if bool(_spec.get("timber", false)):
		if kind == "floor":
			timber = 0.9
		elif kind == "wall" and h < 0.4:
			timber = 0.62
	return Color(moss, wet, mineral, timber)


func _n(p: Vector3) -> float:
	return _noise.get_noise_3d(p.x, p.y, p.z)


func _in_holes(point: Vector3, holes: Array) -> bool:
	for hole in holes:
		var box: AABB = hole
		if box.size == Vector3.ZERO:
			continue
		if box.has_point(point):
			return true
	return false


func _steps(length: float) -> int:
	return maxi(1, int(round(absf(length) / STEP)))


func _aabb(x0: float, y0: float, z0: float, x1: float, y1: float, z1: float) -> AABB:
	var mn := Vector3(minf(x0, x1), minf(y0, y1), minf(z0, z1))
	var mx := Vector3(maxf(x0, x1), maxf(y0, y1), maxf(z0, z1))
	return AABB(mn, mx - mn)


func _with_lods(mesh: ArrayMesh) -> ArrayMesh:
	if mesh.get_surface_count() == 0:
		return mesh
	var importer := ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(0))
	importer.generate_lods(60.0, 25.0, [])
	var with_lods := importer.get_mesh()
	return with_lods if with_lods != null else mesh


func _add_mesh(parent: Node, node_name: String, st: SurfaceTool, material_path: String, view_end: float, shadows: bool) -> void:
	st.generate_normals()
	var mesh := _with_lods(st.commit())
	if mesh.get_surface_count() == 0:
		return
	var path := "res://assets/cave/meshes/%s_%s.res" % [_prefix, node_name.to_lower()]
	var err := ResourceSaver.save(mesh, path)
	if err != OK:
		push_error("mesh %s -> %s" % [path, err])
		return
	var stored := load(path) as ArrayMesh
	var inst := MeshInstance3D.new()
	inst.name = node_name
	inst.mesh = stored
	inst.material_override = load(material_path)
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.visibility_range_end = view_end
	inst.visibility_range_end_margin = 6.0
	inst.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	inst.extra_cull_margin = 0.6
	parent.add_child(inst)
	print(node_name, " flaechen ", mesh.get_surface_count())


func _puddles(parent: Node) -> void:
	var shader := load("res://assets/cave/puddle.gdshader") as Shader
	var group := Node3D.new()
	group.name = "Pfuetzen"
	parent.add_child(group)
	# Mitte, Halbachsen, Tropfstelle darüber (Weltkoordinaten xz) oder keine.
	for spot in [
		[Vector3(0.1, -5.985, -94.0), Vector2(0.95, 0.7), null],
		[Vector3(0.2, -5.985, -100.2), Vector2(0.85, 0.65), Vector2(0.3, -100.0)],
		[Vector3(0.3, -5.985, -107.0), Vector2(0.65, 0.5), null],
		[Vector3(0.1, 0.012, -64.0), Vector2(0.9, 0.7), Vector2(0.2, -64.0)],
		[Vector3(-4.3, 0.012, -47.5), Vector2(1.1, 0.65), Vector2(-4.4, -47.4)],
	]:
		var mat := ShaderMaterial.new()
		mat.shader = shader
		if spot[2] != null:
			mat.set_shader_parameter("drip_center", spot[2])
		else:
			mat.set_shader_parameter("has_drip", 0.0)
		var inst := MeshInstance3D.new()
		inst.mesh = _puddle_mesh(spot[1], (spot[0] as Vector3).x * 3.1 + (spot[0] as Vector3).z)
		inst.position = spot[0]
		inst.material_override = mat
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		group.add_child(inst)


## Unregelmäßige Pfütze: Fächer mit verrauschtem Rand. Vertexfarbe R = Deckkraft (Rand weich).
func _puddle_mesh(half: Vector2, seed_off: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 28
	var inner: Array[Vector3] = []
	var outer: Array[Vector3] = []
	for i in segs:
		var a := TAU * float(i) / float(segs)
		var wobble := 0.78 + 0.22 * _n(Vector3(cos(a) * 2.0 + seed_off, 0.0, sin(a) * 2.0))
		wobble += 0.08 * sin(a * 3.0 + seed_off)
		var p := Vector3(cos(a) * half.x, 0.0, sin(a) * half.y) * wobble
		outer.append(p)
		inner.append(p * 0.8)
	for i in segs:
		var j := (i + 1) % segs
		# Innenfläche (voll)
		st.set_color(Color(1, 0, 0))
		st.add_vertex(Vector3.ZERO)
		st.set_color(Color(1, 0, 0))
		st.add_vertex(inner[i])
		st.set_color(Color(1, 0, 0))
		st.add_vertex(inner[j])
		# Rand: von voll nach durchsichtig
		st.set_color(Color(1, 0, 0))
		st.add_vertex(inner[i])
		st.set_color(Color(0, 0, 0))
		st.add_vertex(outer[i])
		st.set_color(Color(0, 0, 0))
		st.add_vertex(outer[j])
		st.set_color(Color(1, 0, 0))
		st.add_vertex(inner[i])
		st.set_color(Color(0, 0, 0))
		st.add_vertex(outer[j])
		st.set_color(Color(1, 0, 0))
		st.add_vertex(inner[j])
	st.generate_normals()
	return st.commit()


## Tropfstelle: kleine Tropfsteinspitze an der Decke, dünne Wassertropfen und ein Spritzer
## am Boden. drop: Fallhöhe bis zum Boden (m).
func _drips(parent: Node, pos: Vector3, drop: float) -> void:
	var spot := Node3D.new()
	spot.name = "Tropfstelle"
	spot.position = pos
	parent.add_child(spot)
	var tip := (load("res://assets/props/stalactites.glb") as PackedScene).instantiate() as Node3D
	tip.name = "Tropfstein"
	tip.scale = Vector3.ONE * 0.32
	tip.position = Vector3(0, 0.35, 0)
	spot.add_child(tip)
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.72, 0.85, 0.95, 0.45)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.roughness = 0.05
	water.metallic_specular = 0.9
	water.emission_enabled = true
	water.emission = Color(0.55, 0.65, 0.7)
	water.emission_energy_multiplier = 0.25
	var particles := GPUParticles3D.new()
	particles.name = "Tropfen"
	particles.amount = 3
	particles.lifetime = 1.6
	particles.visibility_aabb = AABB(Vector3(-0.4, -drop - 0.2, -0.4), Vector3(0.8, drop + 0.4, 0.8))
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(0.05, 0.01, 0.05)
	process.direction = Vector3(0, -1, 0)
	process.spread = 1.0
	process.initial_velocity_min = 0.0
	process.initial_velocity_max = 0.2
	process.gravity = Vector3(0, -9.0, 0)
	# Tropfen strecken sich im Fall
	process.particle_flag_align_y = true
	particles.process_material = process
	var drop_mesh := CapsuleMesh.new()
	drop_mesh.radius = 0.011
	drop_mesh.height = 0.085
	drop_mesh.radial_segments = 6
	drop_mesh.rings = 2
	drop_mesh.material = water
	particles.draw_pass_1 = drop_mesh
	spot.add_child(particles)
	var splash := GPUParticles3D.new()
	splash.name = "Spritzer"
	splash.amount = 10
	splash.lifetime = 0.35
	splash.position = Vector3(0, -drop + 0.03, 0)
	splash.visibility_aabb = AABB(Vector3(-0.4, -0.1, -0.4), Vector3(0.8, 0.5, 0.8))
	splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sp := ParticleProcessMaterial.new()
	sp.direction = Vector3(0, 1, 0)
	sp.spread = 55.0
	sp.initial_velocity_min = 0.6
	sp.initial_velocity_max = 1.2
	sp.gravity = Vector3(0, -9.0, 0)
	sp.scale_min = 0.5
	sp.scale_max = 1.0
	splash.process_material = sp
	var bead := SphereMesh.new()
	bead.radius = 0.008
	bead.height = 0.016
	bead.radial_segments = 6
	bead.rings = 3
	bead.material = water
	splash.draw_pass_1 = bead
	spot.add_child(splash)


func _props_level_4(parent: Node) -> void:
	var props := Node3D.new()
	props.name = "Requisiten"
	parent.add_child(props)
	# Wandstücke: flache Rückseite in die Wand, Vorderseite ragt leicht in den Gang.
	_wall(props, Vector3(3.18, 0, -9), Vector3(-1, 0, 0))
	_wall(props, Vector3(-3.22, 0, -2.5), Vector3(1, 0, 0))
	_wall(props, Vector3(2.15, 0, -18), Vector3(-1, 0, 0))
	_wall(props, Vector3(-2.18, 0, -27), Vector3(1, 0, 0))
	_wall(props, Vector3(-7.55, 0, -41), Vector3(1, 0, 0))
	_wall(props, Vector3(7.6, 0, -50), Vector3(-1, 0, 0))
	_wall(props, Vector3(-1.95, 0, -57), Vector3(1, 0, 0))
	_wall(props, Vector3(1.95, 0, -75), Vector3(-1, 0, 0))
	_wall(props, Vector3(2.12, -6, -93), Vector3(-1, 0, 0))
	_wall(props, Vector3(-5.55, 0, -123), Vector3(1, 0, 0))
	_wall(props, Vector3(5.6, 0, -129.5), Vector3(-1, 0, 0))
	_boulder(props, Vector3(-2.05, 0, 6.2), 35.0)
	_boulder(props, Vector3(-5.6, 0, -40.2), -20.0)
	_boulder(props, Vector3(5.4, 0, -50.5), 15.0)
	_boulder(props, Vector3(-4.3, 0, -122.2), 50.0)
	_stalagmite(props, Vector3(3.1, 0, -44.0), 10.0)
	_stalagmite(props, Vector3(-4.4, 0, -49.2), -30.0)
	_stalagmite(props, Vector3(-1.35, -6, -90.5), 20.0)
	_stalagmite(props, Vector3(2.6, 0, -121.4), -15.0)
	_rubble(props, Vector3(-1.55, 0.0, -6.5), 80.0, [Vector3(0.3, 0, -3.2)])
	_rubble(props, Vector3(4.8, 0.0, -43.5), -10.0, [Vector3(-1.2, 0, -2.4)])
	_rubble(props, Vector3(-4.2, 0.0, -46.8), 25.0, [])
	_rubble(props, Vector3(1.15, -6.0, -99.0), 70.0, [Vector3(-0.4, 0, -3.5)])
	_rubble(props, Vector3(-3.6, 0.0, -125.0), 15.0, [Vector3(2.2, 0, -1.5)])


func _props_level_5(parent: Node) -> void:
	var props := Node3D.new()
	props.name = "Requisiten"
	parent.add_child(props)
	_wall(props, Vector3(2.35, 0, -8), Vector3(-1, 0, 0))
	_wall(props, Vector3(-2.4, 0, -12), Vector3(1, 0, 0))
	_wall(props, Vector3(5.6, 0, -24), Vector3(-1, 0, 0))
	_boulder(props, Vector3(3.8, 0, -19.5), 40.0)
	_stalagmite(props, Vector3(-3.6, 0, -21.5), -25.0)
	_stalagmite(props, Vector3(-11.0, 0, -28.6), 60.0)
	_rubble(props, Vector3(1.7, 0.0, -11.0), 90.0, [Vector3(0.2, 0, -2.8)])
	var maze = load("res://tools/act2/level5_maze.gd")
	# Ein paar Brocken in Sackgassen, nicht im Weg (Zellränder).
	_rubble(props, maze.cell(0, 4) + Vector3(-1.0, 0, -1.0), 40.0, [])
	_rubble(props, maze.cell(4, 6) + Vector3(1.0, 0, 1.0), -30.0, [])
	_rubble(props, maze.cell(2, 7) + Vector3(0.9, 0, -1.0), 70.0, [])
	_stalagmite(props, maze.cell(1, 1) + Vector3(-1.0, 0, -1.0), 15.0)
	_stalagmite(props, maze.cell(5, 7) + Vector3(1.1, 0, 1.0), -40.0)


func _props_level_6(parent: Node) -> void:
	var props := Node3D.new()
	props.name = "Requisiten"
	parent.add_child(props)
	_boulder(props, Vector3(5.3, 2.0, -20.0), 25.0)
	_boulder(props, Vector3(-6.2, 16.0, -98.0), -40.0)
	_stalagmite(props, Vector3(-5.4, 7.0, -36.0), 15.0)
	_rubble(props, Vector3(4.7, 2.0, -22.5), -15.0, [])
	_wall(props, Vector3(4.6, 7.0, -38), Vector3(-1, 0, 0))


func _wall(parent: Node, pos: Vector3, into_corridor: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.basis = _basis_z(into_corridor)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.5, 2.05, 0.42)
	shape.shape = box
	shape.position = Vector3(0, 1.02, 0.59)
	body.add_child(shape)
	var vis := (load("res://scenes/props/cave_wall_rock.tscn") as PackedScene).instantiate()
	body.add_child(vis)
	parent.add_child(body)


func _boulder(parent: Node, pos: Vector3, yaw: float) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation_degrees = Vector3(0, yaw, 0)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.05, 1.45, 1.85)
	shape.shape = box
	shape.position = Vector3(0, 0.72, 0)
	body.add_child(shape)
	var vis := (load("res://scenes/props/cave_boulders.tscn") as PackedScene).instantiate()
	body.add_child(vis)
	parent.add_child(body)


func _stalagmite(parent: Node, pos: Vector3, yaw: float) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation_degrees = Vector3(0, yaw, 0)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.35, 1.8, 1.15)
	shape.shape = box
	shape.position = Vector3(0, 0.9, 0)
	body.add_child(shape)
	var vis := (load("res://scenes/props/stalagmites.tscn") as PackedScene).instantiate()
	body.add_child(vis)
	parent.add_child(body)


func _rubble(parent: Node, pos: Vector3, yaw: float, extras: Array) -> void:
	var vis := (load("res://scenes/props/cave_floor_rubble.tscn") as PackedScene).instantiate()
	vis.position = pos
	vis.rotation_degrees = Vector3(0, yaw, 0)
	var packed := PackedVector3Array()
	for extra in extras:
		packed.append(extra)
	vis.set("extra_offsets", packed)
	parent.add_child(vis)


func _basis_z(forward: Vector3) -> Basis:
	var z := forward.normalized()
	var x := Vector3.UP.cross(z)
	if x.length() < 0.001:
		x = Vector3.RIGHT
	x = x.normalized()
	var y := z.cross(x).normalized()
	return Basis(x, y, z)


func _save_scene(root: Node3D, path: String) -> void:
	_own(root, root)
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err != OK:
		push_error("pack %s -> %s" % [path, err])
		return
	err = ResourceSaver.save(packed, path)
	print(path, " ", err)
	root.free()


func _own(node: Node, root: Node) -> void:
	for child in node.get_children():
		child.owner = root
		if child.scene_file_path == "":
			_own(child, root)
