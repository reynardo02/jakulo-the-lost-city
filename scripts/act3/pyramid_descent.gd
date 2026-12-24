extends "res://scripts/act3/city_part.gd"
## Level 9, Teil 1: der Abstieg ins Herz der Pyramide. Eine Wendeltreppe an der Wand eines runden
## Schachts, eineinhalb Umdrehungen und 18 m tief. Vier Reliefs erzählen die Geschichte der Stadt.
## Auf dem Weg noch einmal Bekanntes: Druckplatten, ein Gitter mit Winde, eine Lücke, Stacheln im
## Takt und eine Sprengwand. James war schon hier: Seine roten Pfeile stecken in den Fallen.
##
## Maße: Winkel in Grad, 0 = Eingang (z+), wachsend nach rechts herum abwärts bis END (z-).
## at(winkel, radius) gibt den Punkt auf der Treppe, height(winkel) ihre Höhe.

const PlateDartTrap := preload("res://scripts/act2/plate_dart_trap.gd")
const Spikes := preload("res://scripts/act3/spikes.gd")
const Winch := preload("res://scripts/act3/winch.gd")
const Plaza := preload("res://scripts/act3/city_plaza.gd")
const BRUNNEN := preload("res://scenes/brunnen.tscn")
const SHAFT := preload("res://assets/cave/factory_stone/light_shaft.gdshader")

const AXIS := Vector3(0, 0, -12.5)
const R_IN := 6.6
const R_OUT := 12.4
const R_MID := 9.5
const DEPTH := 18.0
const END := 540.0
const LAST := 578.0            ## so weit reicht der Boden hinter dem Ausgang (Nische mit Brunnen)
const TOP := 9.0              ## Decke des Schachts
const PIT := -25.0            ## Wasser unten in der Mitte
const FLATS := [Vector2(-20, 32), Vector2(112, 158), Vector2(236, 272), Vector2(338, 392), Vector2(474, 590)]
const GAP := Vector2(300, 318)          ## Hier ist die Treppe weggebrochen
const WINCH_AT := 246.0
const GATE_AT := 268.0
const BLAST_AT := 505.0
const PLATES := [[120.0, 10.9, false], [128.0, 8.2, true], [139.0, 10.9, true], [149.0, 8.2, true]]   ## Winkel, Radius, scharf
const SPIKES := [[345.0, 0.0], [360.0, 0.9], [375.0, 1.8]]    ## Winkel, Versatz im Takt
const RELIEFS := [
	{"id": "relief_ice", "at": 22.0, "high": 3.4, "text": "Das Eis kommt über die Berge. Menschen fliehen ins Tal, und hinter ihnen erstarrt der Fluss."},
	{"id": "relief_descent", "at": 134.0, "high": 3.6, "text": "Das ganze Volk steigt in die Erde hinab. Sie tragen Kinder, Körbe und Feuer."},
	{"id": "relief_eye", "at": 330.0, "high": 3.5, "text": "Ein goldenes Auge unter der Erde. Darüber taut das Eis, und das Tal wird grün."},
	{"id": "relief_jaguar", "at": 489.0, "high": 3.3, "text": "Sie bauen dem Auge einen Wächter. Einen Jaguar aus Stein, mit Gold in den Adern."},
]
const GATE_HIGH := 3.7
## Abkürzung: So viele Grad darf ein Sprung höchstens weiterführen, über das Loch in der Mitte
## (weiter innen als HOLE) nur HOP_HOLE. Wer mehr überspringt, überlebt die Landung nicht.
const HOP := 75.0
const HOP_HOLE := 25.0
const HOLE := R_IN - 0.9

var winch: Node3D
var gate: AnimatableBody3D
var blast_wall: StaticBody3D
var spikes: Array[Node3D] = []
var plates: Array[Node3D] = []
var crashed := false          ## tot nach einer Abkürzung, bis das Level neu lädt
var _stood := NAN             ## Winkel, an dem Leo zuletzt auf der Treppe stand
var _innermost := R_OUT       ## kleinster Abstand zur Achse seitdem
var _before := Vector3.INF


# ---------- Maße ----------

static func height(angle: float) -> float:
	return -DEPTH * _slope_before(angle) / _slope_before(END)


## So viele Grad schräge Treppe liegen vor diesem Winkel.
static func _slope_before(angle: float) -> float:
	angle = clampf(angle, 0.0, END)
	var flat := 0.0
	for f: Vector2 in FLATS:
		flat += clampf(angle, 0.0, f.y) - clampf(angle, 0.0, maxf(f.x, 0.0)) if angle > f.x else 0.0
	return clampf(angle, 0.0, END) - flat


static func at(angle: float, radius := R_MID) -> Vector3:
	var a := deg_to_rad(angle)
	return AXIS + Vector3(sin(a) * radius, height(angle), cos(a) * radius)


## Drehung, bei der lokal +z zur Schachtmitte zeigt.
static func inward(angle: float) -> float:
	return deg_to_rad(angle) + PI


## Drehung, bei der lokal -z die Treppe hinunter zeigt (lokal +x zur Mitte).
static func along(angle: float) -> float:
	return deg_to_rad(angle) - PI / 2


static func radius_of(p: Vector3) -> float:
	return Vector2(p.x - AXIS.x, p.z - AXIS.z).length()


## Winkel der Treppenstelle unter `p` (die Umdrehung wählt die Höhe).
static func angle_of(p: Vector3) -> float:
	var a := fposmod(rad_to_deg(atan2(p.x - AXIS.x, p.z - AXIS.z)), 360.0)
	if a > 340.0 and p.y > -4.0:
		return a - 360.0
	return a + 360.0 if a + 360.0 <= LAST + 6.0 and absf(height(a + 360.0) - p.y) < absf(height(a) - p.y) else a


# ---------- Bau ----------

func build() -> void:
	_build_entry()
	_build_shaft()
	_build_stairs()
	_build_reliefs()
	_build_traps()
	_build_gate()
	_build_lights()
	blast_wall = Plaza.rubble_wall(self, at(BLAST_AT), 5.7, 4.2, along(BLAST_AT), "l9_rubble", _rock_mat)
	# Über dem Geröll schließt ein Sturz, sonst käme man mit dem Supersprung hinüber
	var lintel := Node3D.new()
	lintel.position = at(BLAST_AT)
	lintel.rotation.y = along(BLAST_AT)
	add_child(lintel)
	_block(Vector3(-2.95, 4.0, -0.7), Vector3(2.95, 9.0, 0.7), _wall_mat, true, lintel)
	for side in [-1, 1]:
		_block(Vector3(side * 2.95 - 0.35, 0, -0.95), Vector3(side * 2.95 + 0.35, 4.6, 0.95), _wall_mat, false, lintel)
	# Flügelmauer wie am Fallgitter: Auch hier führt kein Weg außen herum
	_block(Vector3(2.95, -0.9, -0.35), Vector3(4.3, 9.0, 0.35), _wall_mat, true, lintel)
	# Der Absatz oben endet an einer Mauer, sonst springt man von dort eine ganze Windung tiefer
	var stop := Node3D.new()
	stop.position = at(-14.0)
	stop.rotation.y = along(-14.0)
	add_child(stop)
	_block(Vector3(-3.0, -0.95, -0.35), Vector3(3.2, TOP, 0.35), _wall_mat, true, stop)
	# Brunnen vor dem Endkampf, gleich neben dem Ausgang zur Halle
	var spring := BRUNNEN.instantiate() as Node3D
	spring.name = "Brunnen"
	spring.position = at(565.0, 9.7)
	add_child(spring)
	light(at(565.0, 9.7) + Vector3.UP * 2.2, Color("9fd8e0"), 5.0, 1.2)
	for angle in [70.0, 84.0, 98.0, 176.0, 196.0, 216.0, 288.0, 410.0, 430.0, 450.0]:
		_coin(at(angle, R_MID + sin(angle) * 1.2))
	# Juwel auf einem Sims hoch über der Treppe: nur mit dem Supersprung
	var ledge := at(203.0, R_OUT - 0.7)
	var shelf := Node3D.new()
	shelf.position = ledge + Vector3.UP * 3.5
	shelf.rotation.y = inward(203.0)
	add_child(shelf)
	_block(Vector3(-1.4, -0.5, -0.9), Vector3(1.4, 0, 0.9), _floor_mat, true, shelf)
	_block(Vector3(-1.1, -0.95, -0.9), Vector3(1.1, -0.5, 0.45), _wall_mat, false, shelf)
	if not GameState.has_flag("jewel_l9_1"):
		_jewel(shelf.position + Vector3.UP * 0.15, "jewel_l9_1")


## Kurzer Gang vom Tor der Pyramide zum Schacht.
func _build_entry() -> void:
	_block(Vector3(-3.4, -0.8, -0.6), Vector3(3.4, 0, 11.0), _floor_mat)
	for side in [-1, 1]:
		_block(Vector3(side * 2.6, -0.5, -0.4), Vector3(side * 3.6, 5.0, 11.0), _wall_mat)
		for z in [1.6, 5.2, 8.8]:
			_block(Vector3(side * 2.25, 0, z - 0.4), Vector3(side * 2.7, 4.4, z + 0.4), _wall_mat, false)
	_block(Vector3(-3.6, 4.2, -0.4), Vector3(3.6, 5.2, 11.0), _rock_mat)
	_block(Vector3(-3.6, -0.5, 10.4), Vector3(3.6, 5.0, 11.4), _rock_mat)
	_symbol("auge", self, Vector3(0, 3.4, 10.35), 1.6, _gold_mat, Vector3(0, PI, 0))


## Runde Wand aus Streifen, mit Öffnungen für Eingang (oben, z+) und Ausgang (unten, z-).
func _build_shaft() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := 5.0
	for i in 72:
		var a0 := i * step
		var a1 := a0 + step
		var mid := a0 + step / 2
		var rows: Array[Vector2] = [Vector2(PIT - 2.0, TOP)]
		if mid < 12.0 or mid > 348.0:
			rows = [Vector2(PIT - 2.0, -0.2), Vector2(4.2, TOP)]
		elif mid > 168.0 and mid < 192.0:
			rows = [Vector2(PIT - 2.0, -DEPTH - 0.2), Vector2(-DEPTH + 4.6, TOP)]
		for row in rows:
			var y := row.x
			while y < row.y - 0.01:
				var y1 := minf(y + 6.0, row.y)
				quad(st, rim(a0, R_OUT, y), rim(a1, R_OUT, y), rim(a1, R_OUT, y1), rim(a0, R_OUT, y1), AXIS - rim(mid, R_OUT, 0.0))
				y = y1
	# Umlaufende Simse, damit man die Tiefe lesen kann
	for y in [6.4, -7.4, -13.2]:
		ring_block(st, 0.0, 360.0, R_OUT - 0.35, R_OUT + 0.1, y, y - 0.5, 10.0)
	trimesh(st.commit(), _wall_mat)
	var cap := SurfaceTool.new()
	cap.begin(Mesh.PRIMITIVE_TRIANGLES)
	ring_block(cap, 0.0, 360.0, 2.2, R_OUT + 0.4, TOP + 0.6, TOP, 15.0)
	trimesh(cap.commit(), _rock_mat)
	var water := _water(Rect2(-R_OUT, AXIS.z - R_OUT, R_OUT * 2, R_OUT * 2), PIT, Vector2(0.05, 0.02), 0.15)
	var dark := water.material_override as ShaderMaterial
	dark.set_shader_parameter("deep", Color(0.02, 0.07, 0.08))
	dark.set_shader_parameter("shallow", Color(0.05, 0.13, 0.13))


## Punkt am Kreis um die Achse.
static func rim(angle: float, radius: float, y: float) -> Vector3:
	var a := deg_to_rad(angle)
	return Vector3(AXIS.x + sin(a) * radius, y, AXIS.z + cos(a) * radius)


func _build_stairs() -> void:
	var look := SurfaceTool.new()
	look.begin(Mesh.PRIMITIVE_TRIANGLES)
	var walk := SurfaceTool.new()
	walk.begin(Mesh.PRIMITIVE_TRIANGLES)
	var angle: float = -14.0
	while angle < LAST:
		var sloped := height(angle + 0.1) != height(angle + 0.2)
		var next := minf(angle + 4.0, LAST)
		for f: Vector2 in FLATS:
			for edge in [f.x, f.y]:
				if edge > angle + 0.05 and edge < next:
					next = edge
		for edge in [GAP.x, GAP.y]:
			if edge > angle + 0.05 and edge < next:
				next = edge
		if angle >= GAP.x - 0.01 and angle < GAP.y - 0.01:
			angle = next
			continue
		var y0 := height(angle)
		var y1 := height(next)
		var top := (y0 + y1) / 2 + (0.02 if sloped else 0.0)
		ring_block(look, angle, next, R_IN, R_OUT, top, top - 0.95, 4.0)
		var a := rim(angle, R_IN, y0)
		var b := rim(angle, R_OUT + 0.2, y0)
		var c := rim(next, R_OUT + 0.2, y1)
		var d := rim(next, R_IN, y1)
		quad(walk, a, b, c, d, Vector3.UP)
		quad(walk, a + Vector3.DOWN, b + Vector3.DOWN, c + Vector3.DOWN, d + Vector3.DOWN, Vector3.DOWN)
		quad(walk, a, d, d + Vector3.DOWN, a + Vector3.DOWN, AXIS - a)
		angle = next
	for g: Array in [[GAP.x, 1.0], [GAP.y, -1.0]]:
		var y := height(g[0])
		var way := rim(g[0] + g[1], R_MID, 0) - rim(g[0], R_MID, 0)
		quad(walk, rim(g[0], R_IN, y), rim(g[0], R_OUT, y), rim(g[0], R_OUT, y - 1.0), rim(g[0], R_IN, y - 1.0), way)
	_mesh_part(self, look.commit(), Vector3.ZERO, _floor_mat)
	trimesh(walk.commit(), null)
	# Niedrige Brüstung zur Mitte, an der Lücke und hier und da weggebrochen
	var wall := SurfaceTool.new()
	wall.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part: Vector2 in [Vector2(-14, 62), Vector2(70, 160), Vector2(166, 226), Vector2(234, 292), Vector2(326, 408), Vector2(416, 470), Vector2(476, 577)]:
		var p := part.x
		while p < part.y - 0.01:
			var q := minf(p + 4.0, part.y)
			var y := maxf(height(p), height(q))
			var low := minf(height(p), height(q))
			ring_block(wall, p, q, R_IN - 0.05, R_IN + 0.35, y + 0.62, low - 0.3, 4.0)
			p = q
	trimesh(wall.commit(), _wall_mat)


func _build_reliefs() -> void:
	for i in RELIEFS.size():
		var data: Dictionary = RELIEFS[i]
		var pos := at(data.at, R_OUT - 0.28) + Vector3.UP * 0.35
		prop("props/level9/" + data.id, pos, data.high, inward(data.at))
		var frame := Node3D.new()
		frame.position = at(data.at, R_OUT)
		frame.rotation.y = inward(data.at)
		add_child(frame)
		_block(Vector3(-1.7, 0, -0.2), Vector3(1.7, 0.35, 0.42), _wall_mat, true, frame)
		for side in [-1, 1]:
			_block(Vector3(side * 1.55 - 0.18, 0.3, -0.2), Vector3(side * 1.55 + 0.18, 4.1, 0.34), _wall_mat, false, frame)
		_block(Vector3(-1.85, 4.0, -0.2), Vector3(1.85, 4.4, 0.42), _wall_mat, false, frame)
		# Streiflicht von schräg unten: so werden die Figuren plastisch
		var lamp := light(at(data.at - 8.0, R_OUT - 0.75) + Vector3.UP * 0.5, Color("ffb35c"), 5.0, 1.7)
		lamp.omni_attenuation = 1.3


func _build_traps() -> void:
	for data: Array in PLATES:
		var trap := PlateDartTrap.new()
		var wall_way: float = R_OUT - data[1]
		trap.wall = wall_way
		trap.plate_size = 1.9
		trap.push = 1.2
		trap.active = data[2]
		trap.position = at(data[0], data[1])
		trap.rotation.y = along(data[0])
		add_child(trap)
		plates.append(trap)
		trap.dress(func(holder: Node3D, size: float) -> void:
			_fitted(preload("res://assets/props/pressure_plate.glb"), AABB(Vector3(-size / 2, -0.02, -size / 2), Vector3(size, 0.09, size)), Vector3.ZERO, 0.0, holder))
	# James' Pfeil klemmt in der ersten Platte
	_feather_at(at(120.0, 10.9) + Vector3(0.2, 0.12, 0.1), Vector3(0.35, 1.0, 0.2))
	_feather_at(at(231.0, R_OUT - 0.25) + Vector3.UP * 1.7, Vector3(AXIS.x, 0, AXIS.z) - at(231.0, R_OUT) * Vector3(1, 0, 1))
	_feather_at(at(500.0, 8.0) + Vector3.UP * 0.1, Vector3(-0.3, 1.0, 0.5))
	for data: Array in SPIKES:
		var row := Spikes.new()
		row.size = Vector2(5.4, 1.2)
		row.beat = 2.7
		row.offset = data[1]
		row.position = at(data[0])
		row.rotation.y = along(data[0])
		add_child(row)
		spikes.append(row)


## Roter Pfeil, der in Richtung `out` (Federn) aus Stein oder Boden ragt.
func _feather_at(pos: Vector3, out: Vector3) -> void:
	var arrow := _red_arrow(pos, 0.0)
	add_child(arrow)
	arrow.basis = Basis(Quaternion(Vector3.BACK, out.normalized())).scaled(Vector3.ONE * 1.3)


func _build_gate() -> void:
	winch = Winch.new()
	winch.name = "Winde"
	winch.raise_time = 3.2
	winch.fall_time = 6.0
	winch.position = at(WINCH_AT, R_OUT - 1.2)
	winch.rotation.y = inward(WINCH_AT)
	add_child(winch)
	winch.changed.connect(_lift_gate)
	var frame := Node3D.new()
	frame.position = at(GATE_AT)
	frame.rotation.y = along(GATE_AT)
	add_child(frame)
	for side in [-1, 1]:
		_block(Vector3(side * 2.9 - 0.4, 0, -0.5), Vector3(side * 2.9 + 0.4, 7.4, 0.5), _wall_mat, true, frame)
	_block(Vector3(-3.3, GATE_HIGH, -0.45), Vector3(3.3, 7.8, 0.45), _wall_mat, true, frame)
	# Flügelmauer in den Schacht, damit niemand außen herumspringt
	_block(Vector3(2.9, -0.9, -0.35), Vector3(4.3, 7.4, 0.35), _wall_mat, true, frame)
	gate = AnimatableBody3D.new()
	gate.name = "Fallgitter"
	gate.sync_to_physics = false
	frame.add_child(gate)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(5.2, GATE_HIGH, 0.25)
	shape.shape = box
	shape.position.y = GATE_HIGH / 2
	gate.add_child(shape)
	for i in 9:
		_block(Vector3(-2.5 + i * 0.625 - 0.06, 0, -0.06), Vector3(-2.5 + i * 0.625 + 0.06, GATE_HIGH, 0.06), _iron_mat, false, gate)
	for y in [0.5, 1.5, 2.5, 3.4]:
		_block(Vector3(-2.6, y - 0.07, -0.09), Vector3(2.6, y + 0.07, 0.09), _iron_mat, false, gate)


func _lift_gate(k: float) -> void:
	var want := GATE_HIGH * 0.94 * k
	# Wer gerade darunter steht, wird nicht eingeklemmt
	if want < gate.position.y and gate.global_position.distance_to(player.global_position) < 1.6 + gate.position.y:
		want = maxf(want, minf(gate.position.y, 2.4))
	gate.position.y = want


func _build_lights() -> void:
	# Von oben fällt Tageslicht durch das Loch in der Decke, unten glimmt schon das Auge
	var cone := CylinderMesh.new()
	cone.top_radius = 1.9
	cone.bottom_radius = 4.6
	cone.height = TOP - PIT + 6.0
	cone.cap_top = false
	cone.cap_bottom = false
	var glow := ShaderMaterial.new()
	glow.shader = SHAFT
	glow.set_shader_parameter("color", Color(1.0, 0.82, 0.55))
	glow.set_shader_parameter("strength", 0.16)
	_mesh_part(self, cone, Vector3(AXIS.x, (TOP + PIT + 6.0) / 2, AXIS.z), glow).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sun := SpotLight3D.new()
	sun.position = Vector3(AXIS.x, TOP + 3.0, AXIS.z)
	sun.rotation.x = -PI / 2
	sun.light_color = Color(1.0, 0.84, 0.6)
	sun.light_energy = 7.0
	sun.spot_range = 36.0
	sun.spot_angle = 26.0
	sun.shadow_enabled = true
	add_child(sun)
	light(Vector3(AXIS.x, -16.0, AXIS.z), Color("ffbc62"), 17.0, 1.6)
	light(Vector3(AXIS.x, -3.0, AXIS.z), Color("d8925e"), 16.0, 0.7)
	for angle in [28.0, 116.0, 156.0, 240.0, 342.0, 386.0, 480.0, 526.0]:
		_brazier(at(angle, R_IN + 0.95))


# ---------- Ablauf ----------

func checkpoints() -> Array:
	return [
		["l9_treppe", at(279.0), 3.2, at(279.0) + Vector3.UP * 0.15],
		["l9_tiefe", at(404.0), 3.2, at(404.0) + Vector3.UP * 0.15],
	]


func safe_points() -> Array[Vector3]:
	var list: Array[Vector3] = [Vector3(0, 0, 2)]
	for angle in [20.0, 60.0, 104.0, 166.0, 200.0, 240.0, 284.0, 330.0, 338.0, 386.0, 420.0, 460.0, 482.0, 525.0]:
		list.append(at(angle))
	return list


func fallen(p: Vector3) -> String:
	if radius_of(p) > R_OUT + 0.6 or p.z > 0.0:
		return ""
	if p.y < -DEPTH - 2.0 or (radius_of(p) < R_IN - 0.4 and p.y < -DEPTH + 1.0):
		return "In den Schacht gestürzt!"
	return ""


## Merkt sich, wo Leo zuletzt auf der Treppe stand, und prüft jede Landung.
func _watch_jump() -> void:
	var p := player.global_position
	var moved := _before.distance_to(p)
	_before = p
	if crashed or level.stage != level.Stage.DESCENT or not level.scene_free() or moved > 3.0:
		_stood = NAN   # Szene, Rückkehr nach einem Sturz, Checkpoint
		return
	_innermost = minf(_innermost, radius_of(p))
	if not player.is_on_floor() or p.z > 0.0 or radius_of(p) > R_OUT:
		return
	var angle := angle_of(p)
	if absf(p.y - height(angle)) > 1.0:
		return   # Sims, Mauerkrone: zählt noch nicht als Landung
	if not is_nan(_stood) and angle - _stood > (HOP_HOLE if _innermost < HOLE else HOP):
		_crash()
		return
	_stood = angle
	_innermost = radius_of(p)


## Aufprall nach einer Abkürzung: Leo stirbt und beginnt wieder am letzten Checkpoint.
func _crash() -> void:
	crashed = true
	level.sound(player.global_position, preload("res://assets/music/sounds/stone_hit.wav"), 4.0)
	level._shake(0.3)
	player.knock_down(Vector3.ZERO)
	GameState.player_died(player, 1.4)
	if GameState.lives > 0:
		GameState._show_message("Zu tief gestürzt!")


func tick(_delta: float) -> void:
	_watch_jump()
	var near: bool = level.scene_free() and winch.global_position.distance_to(player.global_position) < 2.3
	winch.player_near = near
	winch.cranking = near and Input.is_action_pressed("interact")
	if winch.cranking:
		player.velocity.x = 0.0
		player.velocity.z = 0.0
		level._face_player(winch.global_position)
	var p := player.global_position
	if level.scene_free() and p.z < 0.0 and radius_of(p) < R_OUT:
		if not GameState.has_flag("l9_arrows") and angle_of(p) > 104.0:
			GameState.set_flag("l9_arrows")
			GameState.flash_event("Ein roter Pfeil klemmt in der ersten Platte. James war hier. Die anderen sind noch scharf!", 4.0)


func _spots() -> Array[Spot]:
	var list: Array[Spot] = []
	var p := player.global_position
	if radius_of(p) > R_OUT + 0.5 and p.z < 0.0:
		return list
	for i in RELIEFS.size():
		if not GameState.has_flag("l9_relief_%d" % i):
			list.append(_spot(at(RELIEFS[i].at, R_OUT - 1.0), 2.1, "Relief ansehen", _look_at_relief.bind(i)))
	if not winch.done:
		list.append(_spot(winch.global_position, 2.3, "Kurbeln (halten)", func() -> void: pass))
	return list


func _look_at_relief(i: int) -> void:
	var data: Dictionary = RELIEFS[i]
	level._busy = true
	GameState.set_flag("l9_relief_%d" % i)
	await level._scene_begin()
	var mid := at(data.at, R_OUT) + Vector3.UP * 2.0
	level._cam(at(data.at - 7.0, R_OUT - 4.4) + Vector3.UP * 1.7, mid)
	level._glide(at(data.at + 4.0, R_OUT - 3.9) + Vector3.UP * 1.8, 6.5)
	await level._say("Leo", data.text, 6.5)
	await level._scene_end()
	level._busy = false
	for k in RELIEFS.size():
		if not GameState.has_flag("l9_relief_%d" % k):
			return
	GameState.unlock_note("pyramid_reliefs")


# ---------- Formen ----------

## Viereck mit Flächennormale in Richtung `out`.
static func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3) -> void:
	var normal := (b - a).cross(c - a).normalized()
	var points := [a, b, c, a, c, d]
	if normal.dot(out) > 0.0:
		points = [a, c, b, a, d, c]
	else:
		normal = -normal
	for p: Vector3 in points:
		st.set_normal(normal)
		st.add_vertex(p)


## Ringstück um die Achse von `a0` bis `a1` Grad, Radius `r0` bis `r1`, von `low` bis `top`.
static func ring_block(st: SurfaceTool, a0: float, a1: float, r0: float, r1: float, top: float, low: float, step := 6.0, center := AXIS) -> void:
	var parts := maxi(1, ceili((a1 - a0) / step))
	var spot := func(angle: float, radius: float, y: float) -> Vector3:
		var a := deg_to_rad(angle)
		return Vector3(center.x + sin(a) * radius, y, center.z + cos(a) * radius)
	for i in parts:
		var p := lerpf(a0, a1, float(i) / parts)
		var q := lerpf(a0, a1, float(i + 1) / parts)
		var out: Vector3 = spot.call((p + q) / 2, 1.0, 0.0) - Vector3(center.x, 0, center.z)
		quad(st, spot.call(p, r0, top), spot.call(p, r1, top), spot.call(q, r1, top), spot.call(q, r0, top), Vector3.UP)
		quad(st, spot.call(p, r0, low), spot.call(p, r1, low), spot.call(q, r1, low), spot.call(q, r0, low), Vector3.DOWN)
		quad(st, spot.call(p, r1, low), spot.call(q, r1, low), spot.call(q, r1, top), spot.call(p, r1, top), out)
		if r0 > 0.01:
			quad(st, spot.call(p, r0, low), spot.call(q, r0, low), spot.call(q, r0, top), spot.call(p, r0, top), -out)
	if a1 - a0 < 359.0:
		for edge: Array in [[a0, -1.0], [a1, 1.0]]:
			var way: Vector3 = (spot.call(edge[0] + 1.0, 5.0, 0.0) - spot.call(edge[0], 5.0, 0.0)) * edge[1]
			quad(st, spot.call(edge[0], r0, low), spot.call(edge[0], r1, low), spot.call(edge[0], r1, top), spot.call(edge[0], r0, top), way)


## Festes Netz mit Kollision (von beiden Seiten). Ohne `mat` unsichtbar.
func trimesh(mesh: ArrayMesh, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var faces := mesh.create_trimesh_shape()
	faces.backface_collision = true
	shape.shape = faces
	body.add_child(shape)
	if mat:
		_mesh_part(body, mesh, Vector3.ZERO, mat)
	add_child(body)
	return body
