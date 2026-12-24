extends Node3D
## Gelände des Abstiegs (Level 7): Höhenfeld mit Serpentinenpfad vom Schnee hinunter in den
## Dschungel, Bachschlucht, Talkessel in der Ferne, Bewuchs. Der Pfad ist eine Punktliste mit
## halber Breite; `keep_on_path` hält den Spieler darauf (weich, ohne sichtbare Mauer).

const GROUND := preload("res://assets/level7/ground.gdshader")
const GrassField := preload("res://scripts/grass_field.gd")
const ROCK := preload("res://assets/cave/textures/rocky_terrain_diffuse_1k.jpg")
const ROCK_N := preload("res://assets/cave/textures/rocky_terrain_nor_gl_1k.jpg")

## x, y (Höhe), z und halbe Breite
const PATH := [
	[0.0, 28.0, 10.0, 3.6], [0.0, 28.0, -8.0, 3.6], [22.0, 25.0, -16.0, 3.4], [29.0, 23.2, -26.0, 3.4],
	[21.0, 21.2, -36.0, 3.4], [-18.0, 15.6, -43.0, 3.4], [-26.0, 15.0, -49.0, 3.2], [-26.0, 15.0, -53.0, 3.0],
	[-26.0, 18.5, -55.0, 3.0], [-26.0, 18.4, -59.0, 3.0], [-21.0, 14.0, -72.0, 3.4], [14.0, 7.5, -82.0, 3.4],
	[20.0, 5.0, -92.0, 3.4], [6.0, 2.0, -103.0, 4.5], [0.0, 0.2, -113.0, 7.5], [0.0, 0.0, -119.0, 4.0],
	[0.0, 0.0, -130.0, 4.0], [0.0, 0.0, -142.0, 5.5], [0.0, 0.0, -150.0, 11.0], [0.0, 0.0, -166.0, 11.0],
]
## Grundhöhe neben dem Pfad: [z, y]
const HILL := [[24.0, 31.0], [-8.0, 29.0], [-28.0, 24.0], [-46.0, 18.5], [-62.0, 16.5], [-74.0, 13.0],
	[-92.0, 6.5], [-110.0, 2.0], [-170.0, 1.2]]
const NEAR := Rect2(-72, -164, 144, 192)    # x, z: hier feines Gitter mit Kollision
const BROOK_Z := -124.5
const WATER_Y := -3.6
const CITY_Y := -28.05          # Gelände am Fuß der Tempeltreppe, so hoch wie die Straßen der Stadt
const CITY_GROUND := -40.1      # Talboden unter der Stadt
const CITY_EDGE := -437.0       # hier beginnen die Sockel der Stadt

var kit: Node3D    # level_7.gd, für prop()
var noise := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()
var _heights := PackedFloat32Array()
var _nx := 0
var _nz := 0


func build(level: Node3D) -> void:
	kit = level
	noise.seed = 707
	noise.frequency = 0.045
	noise.fractal_octaves = 3
	rng.seed = 707
	var mat := ShaderMaterial.new()
	mat.shader = GROUND
	mat.set_shader_parameter("rock_tex", ROCK)
	mat.set_shader_parameter("rock_nrm", ROCK_N)
	_build_near(mat)
	_build_far(mat)
	_build_brook()
	_plant()
	_grass()


## Nächster Punkt auf dem Pfad: [Abstand zum Rand (negativ = drauf), Höhe, nächster Punkt, halbe Breite]
func path_info(x: float, z: float) -> Array:
	var p := Vector2(x, z)
	var best := INF
	var out := []
	for i in PATH.size() - 1:
		var a: Array = PATH[i]
		var b: Array = PATH[i + 1]
		var from := Vector2(a[0], a[2])
		var to := Vector2(b[0], b[2])
		var line := to - from
		var t := clampf((p - from).dot(line) / line.length_squared(), 0.0, 1.0)
		var spot := from + line * t
		var half := lerpf(a[3], b[3], t)
		var d := p.distance_to(spot) - half
		if d < best:
			best = d
			out = [d, lerpf(a[1], b[1], t), spot, half]
	return out


func height(x: float, z: float) -> float:
	var info := path_info(x, z)
	var d: float = info[0]
	var hill := _hill(z) + noise.get_noise_2d(x, z) * 3.0 + smoothstep(1.0, 9.0, d) * 2.2
	# Seiten und Rückwand des Kessels
	var side := maxf(absf(x) - 36.0, 0.0)
	hill += side * 0.9 + side * side * 0.012
	hill += maxf(z - 12.0, 0.0) * 1.6
	# Der gefrorene Buckel an der Eiswand: Fels links und rechts, damit niemand vorbeigeht
	var bump := Vector2(x + 26.0, z + 58.0).length()
	hill += 9.0 * (1.0 - smoothstep(4.0, 15.0, bump))
	var h := lerpf(info[1], hill, smoothstep(0.0, 3.8, d))
	# Bachschlucht quer über den Weg
	var brook := absf(z - BROOK_Z)
	h -= 5.2 * (1.0 - smoothstep(2.6, 4.0, brook)) * (1.0 - smoothstep(26.0, 40.0, absf(x)))
	return h


func _hill(z: float) -> float:
	for i in HILL.size() - 1:
		if z >= HILL[i + 1][0]:
			return lerpf(HILL[i][1], HILL[i + 1][1], clampf((HILL[i][0] - z) / (HILL[i][0] - HILL[i + 1][0]), 0.0, 1.0))
	return HILL[-1][1]


## Grobes Gelände außerhalb des feinen Gitters: Talkessel, unter dem Tempel, unter der Stadt.
func far_height(x: float, z: float) -> float:
	var h := 0.0
	if z > -165.0:
		h = height(clampf(x, -90, 90), z)
	else:
		# Der Hang fällt neben Tempel und Treppe bis zum Talboden der Stadt
		h = lerpf(-3.0, CITY_Y, smoothstep(-331.0, -431.0, z))
		if absf(x) < 17.0:
			h = minf(h, -14.0) if z > -358.0 else minf(h, lerpf(-14.0, CITY_Y - 3.0, smoothstep(-358.0, -396.0, z)))
		h += maxf(absf(x) - 40.0, 0.0) * 0.9 * (1.0 - smoothstep(-356.0, -426.0, z))
		if z < CITY_EDGE:
			h = CITY_GROUND
	# Rand des Kessels rund um die Stadt
	var ring := Vector2(x, z + 540.0).length() if z < -540.0 else absf(x)
	h += maxf(ring - 150.0, 0.0) * 0.85
	return h + noise.get_noise_2d(x * 0.4, z * 0.4) * clampf(h + 24.0, 0.0, 12.0) * (0.0 if absf(x) < 20.0 else 1.0)


func _build_near(mat: Material) -> void:
	_nx = int(NEAR.size.x) + 1
	_nz = int(NEAR.size.y) + 1
	_heights.resize(_nx * _nz)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in _nz:
		for i in _nx:
			var x := NEAR.position.x + i
			var z := NEAR.position.y + j
			var h := height(x, z)
			_heights[j * _nx + i] = h
			var on := 1.0 - smoothstep(-1.4, 0.8, path_info(x, z)[0] as float)
			st.set_color(Color(on, 0, 0))
			st.add_vertex(Vector3(x, h, z))
	_index(st, _nx, _nz, func(_i: int, _j: int) -> bool: return true)
	_mesh(st, mat, "Hang")
	var body := StaticBody3D.new()
	body.name = "HangKollision"
	var shape := CollisionShape3D.new()
	var field := HeightMapShape3D.new()
	field.map_width = _nx
	field.map_depth = _nz
	field.map_data = _heights
	shape.shape = field
	body.add_child(shape)
	body.position = Vector3(NEAR.get_center().x, 0, NEAR.get_center().y)
	add_child(body)


func _build_far(mat: Material) -> void:
	var step := 8.0
	var x0 := -344.0
	var z0 := -796.0
	var nx := 87
	var nz := 112
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in nz:
		for i in nx:
			var x := x0 + i * step
			var z := z0 + j * step
			st.set_color(Color(0, 0, 0))
			# Unter dem feinen Gitter taucht das grobe ab
			var inside := NEAR.grow(-1.0).has_point(Vector2(x, z))
			st.add_vertex(Vector3(x, far_height(x, z) - (14.0 if inside else 0.0), z))
	_index(st, nx, nz, func(_i: int, _j: int) -> bool: return true)
	_mesh(st, mat, "Talkessel")


func _index(st: SurfaceTool, nx: int, nz: int, keep: Callable) -> void:
	for j in nz - 1:
		for i in nx - 1:
			if not keep.call(i, j):
				continue
			var a := j * nx + i
			for k in [a, a + 1, a + nx, a + 1, a + nx + 1, a + nx]:
				st.add_index(k)


func _mesh(st: SurfaceTool, mat: Material, node_name: String) -> void:
	st.generate_normals()
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = st.commit()
	node.material_override = mat
	add_child(node)


func _build_brook() -> void:
	var water := MeshInstance3D.new()
	water.name = "Bach"
	var plane := PlaneMesh.new()
	plane.size = Vector2(90, 8.4)
	water.mesh = plane
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode cull_disabled;
varying vec3 w;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = vec2(w.x * 0.5 - TIME * 1.6, w.z * 1.4);
	float a = n(p) * 0.6 + n(p * 2.7 + 3.0) * 0.4;
	float foam = smoothstep(0.62, 0.8, a);
	ALBEDO = mix(vec3(0.05, 0.34, 0.34), vec3(0.8, 0.95, 0.93), foam);
	ROUGHNESS = mix(0.08, 0.6, foam);
	METALLIC = 0.1;
	ALPHA = mix(0.86, 1.0, foam);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(a - 0.5, 0.0, n(p + 9.0) - 0.5, 0.0)).xyz * 0.5);
}"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	water.material_override = mat
	water.position = Vector3(0, WATER_Y, BROOK_Z)
	add_child(water)
	var flow := AudioStreamPlayer3D.new()
	var loop := preload("res://assets/music/sounds/water_flow.wav").duplicate() as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = int(loop.get_length() * loop.mix_rate)
	flow.stream = loop
	flow.bus = &"Sounds"
	flow.volume_db = -8.0
	flow.max_distance = 30.0
	flow.position = Vector3(0, WATER_Y, BROOK_Z)
	add_child(flow)
	flow.play()


# ---------- Bewuchs ----------

func _put(asset: String, x: float, z: float, tall: float, sink := 0.0) -> Node3D:
	return kit.prop(asset, Vector3(x, height(x, z) - sink, z), tall, rng.randf() * TAU, self)


## Zufälliger Platz neben dem Pfad, höchstens `far` m vom Rand. Leer, wenn nichts passt.
func _spot(near: float, far: float, z_lo: float, z_hi: float) -> Vector2:
	for i in 40:
		var p := Vector2(rng.randf_range(-44, 44), rng.randf_range(z_lo, z_hi))
		var d: float = path_info(p.x, p.y)[0]
		if d > near and d < far and absf(p.y - BROOK_Z) > 5.0:
			return p
	return Vector2.INF


func _plant() -> void:
	var trees := ["nature/tree_large", "nature/palm", "nature/jungle/tree_fern", "nature/tree_medium", "nature/jungle/banana_tree", "nature/jungle/bamboo_cluster"]
	var bushes := ["nature/jungle/monstera", "nature/fern_large", "nature/jungle/heliconia", "nature/bush", "nature/jungle/elephant_ear", "nature/jungle/jungle_bush_dense", "nature/big_leaves", "nature/bromeliad"]
	# Oben: Schneefelsen und Eisbäume, in der Mitte Fels, unten Dschungel
	for i in 26:
		var p := _spot(0.7, 9.0, -62, 14)
		if p != Vector2.INF:
			_solid_rock(_put("level6/schneefels", p.x, p.y, rng.randf_range(1.0, 2.6), 0.3), p)
	for i in 9:
		var p := _spot(2.5, 14.0, -50, 10)
		if p != Vector2.INF:
			_put("level6/eisbaum", p.x, p.y, rng.randf_range(4, 7), 0.2)
	for i in 26:
		var p := _spot(0.6, 8.0, -160, -62)
		if p != Vector2.INF:
			_solid_rock(_put("nature/rock_moss" if i % 2 else "nature/jungle_boulder", p.x, p.y, rng.randf_range(0.8, 2.2), 0.25), p)
	for i in 64:
		var p := _spot(2.2, 22.0, -160, -76)
		if p != Vector2.INF:
			var tall := rng.randf_range(5.5, 10.5)
			_put(trees[i % trees.size()], p.x, p.y, tall * (0.5 if i % trees.size() == 4 else 1.0), 0.2)
	for i in 130:
		var p := _spot(0.3, 10.0, -159, -72)
		if p != Vector2.INF:
			var node := _put(bushes[i % bushes.size()], p.x, p.y, rng.randf_range(0.7, 1.9), 0.05)
			for mesh: GeometryInstance3D in node.find_children("*", "GeometryInstance3D", true, false):
				mesh.visibility_range_end = 75.0


func _solid_rock(node: Node3D, at: Vector2) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.7
	shape.shape = ball
	body.add_child(shape)
	body.position = Vector3(at.x, height(at.x, at.y) + 0.4, at.y)
	add_child(body)
	node.set_meta("fels", true)


## Grashalme im grünen Teil, dünner auf der Pfadmitte. In Blöcken, damit Fernes wegfällt.
func _grass() -> void:
	var field := GrassField.new()
	field.color_variation = 0.6
	field.blade_width = 0.06
	var blade := field._make_blade_mesh()
	field.free()
	var chunks := {}
	for i in 60000:
		var x := rng.randf_range(-34, 34)
		var z := rng.randf_range(-159.0, -74.0)
		var d: float = path_info(x, z)[0]
		if d > 9.0 or d < -1.4 - rng.randf() * 0.8 or absf(z - BROOK_Z) < 4.4:
			continue
		var h := height(x, z)
		if h + rng.randf_range(-2, 2) > 11.0:
			continue
		var tall := rng.randf_range(0.2, 0.55)
		var turn := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.25, 0.25)) * Basis.from_scale(Vector3(1, tall, 1))
		var key := Vector2i(floori(x / 14.0), floori(z / 14.0))
		if not chunks.has(key):
			chunks[key] = []
		chunks[key].append(Transform3D(turn, Vector3(x, h - 0.03, z)))
	for key: Vector2i in chunks:
		grass_chunk(blade, chunks[key])


func grass_chunk(blade: Mesh, spots: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = blade
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
		mm.set_instance_custom_data(i, Color(rng.randf(), 0, 0, 0))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 55.0
	node.visibility_range_end_margin = 8.0
	node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	node.add_to_group("grass_chunks")
	add_child(node)


# ---------- Spieler auf dem Pfad halten ----------

## Schiebt den Spieler am Pfadrand zurück. Nur draußen vor dem Tor.
func keep_on_path(player: CharacterBody3D) -> void:
	var p := player.global_position
	if p.z < -158.0:
		return
	var info := path_info(p.x, p.z)
	var over: float = info[0] - 0.5
	if over <= 0.0:
		if p.z > 8.0:
			player.global_position.z = 8.0
		return
	var spot: Vector2 = info[2]
	var out := (Vector2(p.x, p.z) - spot).normalized()
	player.global_position.x -= out.x * over
	player.global_position.z -= out.y * over
