extends "res://scripts/act3/ruins_kit.gd"
## Ein Stück von Jakulo (Level 8): Platz oder Viertel. Liegt im Ursprung, alle Maße sind also
## Weltkoordinaten. level_8.gd baut die Stücke, fragt ihre Benutzen-Stellen ab und schaltet ferne
## Viertel ab (unsichtbar, ohne Bewegung; ihre Kollisionen bleiben).
##
## Meshy-Modelle liegen in assets/props/level8/. Fehlt eines, baut _city_model() nichts und das
## Stück nimmt eine Form aus Stein oder ein älteres Modell.

const MODELS := "res://assets/props/level8/"
const GROUND := preload("res://assets/level7/ground.gdshader")
const WATER := preload("res://assets/level8/water.gdshader")
const GrassField := preload("res://scripts/grass_field.gd")
const SunBeam := preload("res://scripts/act3/sun_beam.gd")
const LightMirror := preload("res://scripts/act3/light_mirror.gd")
const StoneGuard := preload("res://scripts/act3/stone_guard.gd")
const SEAL_SOUND := preload("res://assets/music/sounds/coin.wav")
const SHRINE := preload("res://assets/temple/temple_shrine.glb")

var level: Node3D
var _lawn_mat: ShaderMaterial
var _paints := {}


## Vom Level überschrieben: baut alles.
func build() -> void:
	pass


## Läuft jeden Physikschritt, solange das Stück an ist.
func tick(_delta: float) -> void:
	pass


## "" = steht gut; sonst der Text, mit dem der Sturz ein Leben kostet.
func fallen(_p: Vector3) -> String:
	return ""


## Eingaben nimmt nur das Level an, sonst löste jeder Druck in jedem Viertel aus.
func _unhandled_input(_event: InputEvent) -> void:
	pass


func spots() -> Array[Spot]:
	return _spots()


# ---------- Modelle ----------

func _has_model(id: String) -> bool:
	return ResourceLoader.exists(MODELS + id + ".glb")


## Modell auf Höhe `high` skaliert, Füße auf `pos`. null, wenn es das Modell (noch) nicht gibt.
func _city_model(id: String, high: float, pos: Vector3, yaw := 0.0, parent: Node3D = self) -> Node3D:
	if not _has_model(id):
		return null
	return prop("props/level8/" + id, pos, high, yaw, parent)


## Haus der Stadt mit fester Hülle, Front nach lokal +z.
func _house(pos: Vector3, yaw: float, high := 7.0, solid := true) -> void:
	if _city_model("city_house", high, pos, yaw) == null:
		_fitted(SHRINE, AABB(Vector3(-high * 0.5, 0, -high * 0.42), Vector3(high, high, high * 0.84)), pos, yaw)
	if solid:
		_solid(pos + Vector3.UP * high * 0.5, Vector3(high * 0.86, high, high * 0.74)).rotation.y = yaw


## Sonnensiegel: Scheibe in der xy-Ebene, Vorderseite +z, Durchmesser `size`.
func _seal_disc(parent: Node3D, pos: Vector3, size: float) -> Node3D:
	var holder := Node3D.new()
	holder.position = pos
	parent.add_child(holder)
	if _has_model("sun_seal"):
		_fitted(load(MODELS + "sun_seal.glb"), AABB(Vector3(-size / 2, -size / 2, -size * 0.06), Vector3(size, size, size * 0.12)), Vector3.ZERO, 0.0, holder)
		return holder
	var disc := CylinderMesh.new()
	disc.top_radius = size / 2
	disc.bottom_radius = size / 2
	disc.height = size * 0.08
	_mesh_part(holder, disc, Vector3.ZERO, _gold_mat, Vector3(PI / 2, 0, 0))
	_symbol("sonne", holder, Vector3(0, 0, size * 0.06), size * 0.95, _wall_mat)
	return holder


# ---------- Flächen ----------

## Treppe von `from` nach `to` (Mitte der ersten und letzten Kante), `width` breit. Kollision ist
## eine glatte Schräge, die Stufen liegen um sie herum.
func _steps(from: Vector3, to: Vector3, width: float, deep := 1.6, mat: Material = null) -> void:
	var flat := Vector2(to.x - from.x, to.z - from.z)
	var run := flat.length()
	var rise := to.y - from.y
	var holder := Node3D.new()
	holder.position = from
	holder.rotation.y = atan2(-flat.x, -flat.y)
	add_child(holder)
	var slope := Node3D.new()
	slope.position = Vector3(0, rise / 2, -run / 2)
	slope.rotation.x = atan2(rise, run)
	holder.add_child(slope)
	var long := Vector2(run, rise).length()
	_block(Vector3(-width / 2, -0.5, -long / 2), Vector3(width / 2, 0, long / 2), null, true, slope)
	var count := maxi(2, roundi(absf(rise) / 0.27))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cube := BoxMesh.new()
	cube.size = Vector3(width, deep, run / count)
	for i in count:
		var top := rise * (i + 0.5) / count + 0.03
		st.append_from(cube, 0, Transform3D(Basis(), Vector3(0, top - deep / 2, -run * (i + 0.5) / count)))
	_mesh_part(holder, st.commit(), Vector3.ZERO, mat if mat else _floor_mat)


func _lawn_material() -> ShaderMaterial:
	if _lawn_mat == null:
		_lawn_mat = ShaderMaterial.new()
		_lawn_mat.shader = GROUND
		_lawn_mat.set_shader_parameter("rock_tex", preload("res://assets/cave/textures/rocky_terrain_diffuse_1k.jpg"))
		_lawn_mat.set_shader_parameter("rock_nrm", preload("res://assets/cave/textures/rocky_terrain_nor_gl_1k.jpg"))
		_lawn_mat.set_shader_parameter("snow_line", 400.0)
		_lawn_mat.set_shader_parameter("grass_line", 300.0)
	return _lawn_mat


## Wiese ohne Kollision auf einem Block. `path`: Streifen (x, z), die Erde bleiben.
func _lawn(area: Rect2, y: float, path: Array[Rect2] = [], cell := 1.0) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := int(area.size.x / cell) + 1
	var nz := int(area.size.y / cell) + 1
	for j in nz:
		for i in nx:
			var p := area.position + Vector2(i * area.size.x / (nx - 1), j * area.size.y / (nz - 1))
			var on := 0.0
			for strip in path:
				if strip.has_point(p):
					on = 1.0
			st.set_color(Color(on, 0, 0))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(p.x, y, p.y))
	for j in nz - 1:
		for i in nx - 1:
			var a := j * nx + i
			for k in [a, a + 1, a + nx, a + 1, a + nx + 1, a + nx]:
				st.add_index(k)
	_mesh_part(self, st.commit(), Vector3.ZERO, _lawn_material())


## Grashalme auf ebenen Flächen, in Blöcken zu 12 m, damit Fernes wegfällt.
func _grass(area: Rect2, y: float, count: int, path: Array[Rect2] = []) -> void:
	var field := GrassField.new()
	field.color_variation = 0.6
	field.blade_width = 0.06
	var blade := field._make_blade_mesh()
	field.free()
	var chunks := {}
	for i in count:
		var p := Vector2(rng.randf_range(area.position.x, area.end.x), rng.randf_range(area.position.y, area.end.y))
		var bare := false
		for strip in path:
			bare = bare or strip.grow(-0.3).has_point(p)
		if bare:
			continue
		var turn := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.25, 0.25)) * Basis.from_scale(Vector3(1, rng.randf_range(0.18, 0.45), 1))
		var key := Vector2i(floori(p.x / 12.0), floori(p.y / 12.0))
		if not chunks.has(key):
			chunks[key] = [] as Array[Transform3D]
		chunks[key].append(Transform3D(turn, Vector3(p.x, y - 0.03, p.y)))
	for key: Vector2i in chunks:
		var places: Array[Transform3D] = chunks[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = blade
		mm.instance_count = places.size()
		for i in places.size():
			mm.set_instance_transform(i, places[i])
			mm.set_instance_custom_data(i, Color(rng.randf(), 0, 0, 0))
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = 42.0
		node.visibility_range_end_margin = 8.0
		node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(node)


func _water(area: Rect2, y: float, flow: Vector2, foam := 0.3) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = area.size
	var mat := ShaderMaterial.new()
	mat.shader = WATER
	mat.set_shader_parameter("flow", flow)
	mat.set_shader_parameter("foam_amount", foam)
	var node := _mesh_part(self, plane, Vector3(area.get_center().x, y, area.get_center().y), mat)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func _loop_sound(pos: Vector3, clip: AudioStreamWAV, volume: float, reach: float) -> void:
	var audio := AudioStreamPlayer3D.new()
	var loop := clip.duplicate() as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = int(loop.get_length() * loop.mix_rate)
	audio.stream = loop
	audio.bus = &"Sounds"
	audio.volume_db = volume
	audio.max_distance = reach
	audio.position = pos
	audio.autoplay = true
	add_child(audio)


# ---------- Mauern ----------

## Mauer entlang einer Achse von `a` nach `b` (x, z) mit Sockel, Sims und Pfeilern. `gaps` sind
## Durchgänge als [von, bis, Höhe] in der laufenden Koordinate; über der Höhe schließt ein Sturz.
func _rampart(a: Vector2, b: Vector2, low: float, high: float, gaps := [], thick := 1.2) -> void:
	var along_x := absf(b.x - a.x) > absf(b.y - a.y)
	var from := minf(a.x, b.x) if along_x else minf(a.y, b.y)
	var to := maxf(a.x, b.x) if along_x else maxf(a.y, b.y)
	var mid := a.y if along_x else a.x
	var box := func(p: float, q: float, y0: float, y1: float, half: float, mat: Material, collide: bool) -> void:
		if q - p < 0.01:
			return
		if along_x:
			_block(Vector3(p, y0, mid - half), Vector3(q, y1, mid + half), mat, collide)
		else:
			_block(Vector3(mid - half, y0, p), Vector3(mid + half, y1, q), mat, collide)
	var cuts := gaps.duplicate()
	cuts.sort_custom(func(g: Array, h: Array) -> bool: return g[0] < h[0])
	cuts.append([to, to, high])
	var at := from
	for gap: Array in cuts:
		box.call(at, gap[0], low, high, thick / 2, _wall_mat, true)
		box.call(at, gap[0], low, low + 0.7, thick / 2 + 0.16, _wall_mat, false)
		var count := int((gap[0] - at) / 5.0)
		for i in count:
			var p := lerpf(at, gap[0], (i + 0.5) / count)
			box.call(p - 0.45, p + 0.45, low, high, thick / 2 + 0.2, _wall_mat, false)
		# Gemalter Fries unter dem Sims, vom Wetter verblasst
		if high - low > 5.0:
			var end: float = gap[1] if high - gap[2] > 1.2 else gap[0]
			box.call(at, end, high - 0.75, high - 0.4, thick / 2 + 0.03, _paint(Color(0.16, 0.5, 0.47)), false)
			box.call(at, end, high - 0.95, high - 0.85, thick / 2 + 0.03, _paint(Color(0.72, 0.52, 0.2)), false)
		if gap[1] > gap[0]:
			box.call(gap[0], gap[1], gap[2], high, thick / 2, _wall_mat, true)
			for edge: float in [gap[0], gap[1]]:
				box.call(edge - 0.35, edge + 0.35, low, gap[2] + 0.5, thick / 2 + 0.28, _wall_mat, false)
			box.call(gap[0] - 0.5, gap[1] + 0.5, gap[2], gap[2] + 0.55, thick / 2 + 0.3, _wall_mat, false)
		at = gap[1]
	box.call(from, to, high, high + 0.45, thick / 2 + 0.3, _wall_mat, false)


func _paint(color: Color) -> ShaderMaterial:
	if not _paints.has(color):
		_paints[color] = _stone("wall", 6.0, Vector3(color.r, color.g, color.b) * 1.25)
	return _paints[color]


## Ranken und Farne, die über eine Mauerkrone hängen. `out` zeigt von der Mauer weg.
func _overgrow(from: Vector3, to: Vector3, out: Vector3, count: int) -> void:
	for i in count:
		var p := from.lerp(to, (i + rng.randf_range(0.2, 0.8)) / count)
		if i % 2 == 0:
			prop("nature/liana_short", p + out * 0.75 + Vector3.DOWN * 2.6, 3.0, rng.randf() * TAU)
		prop(["nature/fern_large", "nature/bush"][i % 2], p + out * 0.2 + Vector3.UP * 0.3, rng.randf_range(0.8, 1.3), rng.randf() * TAU)


## Brüstung: sichtbar 1,1 m hoch, unsichtbar bis `reach`, damit niemand hinunterspringt.
func _parapet(a: Vector2, b: Vector2, y: float, reach := 4.5) -> void:
	var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2.ONE * 0.25
	var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2.ONE * 0.25
	_block(Vector3(lo.x, y - 0.2, lo.y), Vector3(hi.x, y + 1.0, hi.y), _wall_mat, false)
	_block(Vector3(lo.x - 0.1, y + 1.0, lo.y - 0.1), Vector3(hi.x + 0.1, y + 1.18, hi.y + 0.1), _floor_mat, false)
	_block(Vector3(lo.x, y - 0.2, lo.y), Vector3(hi.x, y + reach, hi.y), null)


## Tür, die nur von innen aufgeht. Versinkt im Boden. `along_x`: Türblatt liegt entlang x.
func _stone_door(pos: Vector3, width: float, high: float, along_x: bool) -> AnimatableBody3D:
	var door := AnimatableBody3D.new()
	door.sync_to_physics = false
	door.position = pos
	if not along_x:
		door.rotation.y = PI / 2
	add_child(door)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, high, 0.5)
	shape.shape = box
	shape.position.y = high / 2
	door.add_child(shape)
	_block(Vector3(-width / 2, 0, -0.25), Vector3(width / 2, high, 0.25), _stone("floor", 5.0, Vector3(0.85, 0.76, 0.6), 0.0, true), false, door)
	for side in [-1, 1]:
		_symbol("auge", door, Vector3(0, high * 0.55, side * 0.29), minf(width * 0.6, 1.7), _gold_mat)
	return door


func _open_door(door: Node3D, animated := true) -> void:
	var low := door.position.y - 7.0
	if not animated:
		door.position.y = low
		return
	sound(door.global_position, RUMBLE, 0.0)
	create_tween().tween_property(door, "position:y", low, 2.2).set_trans(Tween.TRANS_SINE)


## Baum oder Säule mit Stammkollision.
func _tree(asset: String, pos: Vector3, high: float, trunk := 0.5) -> void:
	prop(asset, pos, high, rng.randf() * TAU)
	_solid(pos + Vector3.UP * 1.5, Vector3(trunk * 2, 3, trunk * 2))


func _planter(area: Rect2, y: float, plants: int, high := 1.4) -> void:
	var a := Vector3(area.position.x, y, area.position.y)
	var b := Vector3(area.end.x, y + 0.55, area.end.y)
	_block(a, b, _wall_mat)
	_block(a + Vector3(0.2, 0.5, 0.2), b + Vector3(-0.2, 0.04, -0.2), _lawn_material(), false)
	for i in plants:
		var p := Vector3(rng.randf_range(a.x + 0.5, b.x - 0.5), y + 0.5, rng.randf_range(a.z + 0.5, b.z - 0.5))
		tuft(p, high * rng.randf_range(0.7, 1.2))
