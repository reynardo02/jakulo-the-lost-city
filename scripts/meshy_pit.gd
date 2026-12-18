@tool
extends Node3D
## Rechteckige Grube mit der Meshy-Grubenwand aus dem Grünen Pfad (assets/props/pit_wall.glb:
## Erde, Felsschichten, Wurzeln, Farn an der Kante). Ersetzt die alten Erdwürfel-Gruben in
## Level 1 und 2.
##
## Der Knoten liegt in der Mitte der Grube auf Bodenhöhe (y = 0 = Grasoberkante). `size` ist
## die freie Öffnung (x, z), `depth` die Tiefe bis zum Grund. Wände, Grund und Kollision
## werden beim Laden erzeugt (auch im Editor, aber nicht in die Szene gespeichert), die
## Szene braucht dafür nur diesen einen Knoten. Die KillZone bleibt in der Levelszene.

const PIT_WALL := "res://assets/props/pit_wall.glb"
const BOULDER := "res://assets/nature/jungle_boulder.glb"
const GROUND_TEX := "res://assets/cave/textures/rocky_terrain"
## Breite und Höhe eines Wandstücks (Meter, so steht es im GLB)
const PIECE_W := 4.0
const PIECE_H := 4.19
const PIECE_D := 0.58
## So weit (m) steht die Wand vor der Kachelkante in die Grube hinein, so weit über dem Boden.
const INSET := 0.3
const LIFT := 0.08

@export var size := Vector2(12, 12):
	set(value):
		size = value
		_rebuild()
@export var depth := 6.0:
	set(value):
		depth = value
		_rebuild()
@export var seed_value := 1:
	set(value):
		seed_value = value
		_rebuild()

var _built: Node3D


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _built:
		_built.free()
	_built = Node3D.new()
	_built.name = "_Grube"
	add_child(_built, false, Node.INTERNAL_MODE_BACK)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	# vier Wände: Außennormale, halbe Länge der Wand, Abstand der Wand von der Mitte
	_wall(Vector3(0, 0, -1), hx + PIECE_D, hz, rng)
	_wall(Vector3(0, 0, 1), hx + PIECE_D, hz, rng)
	_wall(Vector3(-1, 0, 0), hz, hx, rng)
	_wall(Vector3(1, 0, 0), hz, hx, rng)
	_floor(hx, hz, rng)


## Eine Seite: Meshy-Wandstücke Stück an Stück (oben bündig mit dem Boden, darunter eine
## zweite Reihe bis zum Grund) und eine dicke Kollisionswand dahinter.
func _wall(normal: Vector3, half_len: float, dist: float, rng: RandomNumberGenerator) -> void:
	var side := Node3D.new()
	_built.add_child(side)
	# lokales Gerüst der Wand: x entlang der Wand, +z zeigt in die Grube
	side.basis = Basis.looking_at(normal, Vector3.UP)   # -z = normal, also +z = in die Grube
	side.position = normal * dist
	var scene := load(PIT_WALL) as PackedScene
	if scene:
		var rows := ceili(depth / (PIECE_H * 0.85))
		for row in rows:
			var px := -half_len
			while px < half_len + 0.01:
				var sc := rng.randf_range(0.9, 1.1)
				var w := scene.instantiate() as Node3D
				side.add_child(w)
				var top := -row * PIECE_H * 0.85
				# Vorderseite INSET vor der Grubenkante: verdeckt die Erdseiten der Bodenkacheln,
				# oben ragt die Farnkante ein Stück über das Gras
				w.position = Vector3(px + PIECE_W * sc * 0.5, top + LIFT - PIECE_H * sc + rng.randf_range(-0.05, 0.0),
					INSET - 0.29 * sc - row * 0.12)
				w.scale = Vector3(sc, sc, sc)
				w.rotation.y = rng.randf_range(-0.06, 0.06)
				px += PIECE_W * 0.85 * sc
	# Kollision: 1 m dick hinter der Wandfläche, vom Grund bis zur Grasoberkante
	var body := StaticBody3D.new()
	body.set_meta("footstep_surface", "stone")
	side.add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(half_len * 2.0 + 2.0, depth + 1.0, 1.0)
	shape.shape = box
	shape.position = Vector3(0, -(depth + 1.0) * 0.5, -0.5)
	body.add_child(shape)


## Grund aus Felsboden (dieselbe Textur wie im Grünen Pfad) mit ein paar Brocken.
func _floor(hx: float, hz: float, rng: RandomNumberGenerator) -> void:
	var body := StaticBody3D.new()
	body.position = Vector3(0, -depth - 0.25, 0)
	_built.add_child(body)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(size.x + 1.0, 0.5, size.y + 1.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.36, 0.3, 0.23)
	if ResourceLoader.exists(GROUND_TEX + "_diffuse_1k.jpg"):
		mat.albedo_texture = load(GROUND_TEX + "_diffuse_1k.jpg")
		mat.normal_enabled = true
		mat.normal_texture = load(GROUND_TEX + "_nor_gl_1k.jpg")
		mat.roughness_texture = load(GROUND_TEX + "_rough_1k.jpg")
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3.ONE * 0.5
	box.material = mat
	mesh.mesh = box
	body.add_child(mesh)
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = box.size
	shape.shape = bs
	body.add_child(shape)
	var boulder := load(BOULDER) as PackedScene
	if boulder == null:
		return
	for k in maxi(2, int(size.x * size.y / 36.0)):
		var b := boulder.instantiate() as Node3D
		_built.add_child(b)
		b.position = Vector3(rng.randf_range(-hx + 1.0, hx - 1.0), -depth + 0.1, rng.randf_range(-hz + 1.0, hz - 1.0))
		b.scale = Vector3(rng.randf_range(0.7, 1.2), rng.randf_range(0.5, 0.9), rng.randf_range(0.7, 1.2))
		b.rotation.y = rng.randf() * TAU
