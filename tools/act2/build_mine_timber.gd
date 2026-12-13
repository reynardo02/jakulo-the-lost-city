extends SceneTree
## Baut den Stollenausbau für Level 5 (Issue #10): Holzrahmen (Türstöcke) und Grubenlampen
## entlang der Einfahrt und der Abkürzung.
## Aufruf (mit Renderer, headless speichert Godot die MultiMesh-Daten nicht):
##   godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility -s res://tools/act2/build_mine_timber.gd
## (in der Cloud mit xvfb-run davor)
## Schreibt nur scenes/level5/mine_timber.tscn und assets/cave/mine_timber.tres.
##
## Alle Rahmen sind reine Optik: Stempel, Kappen und Streben liegen je in einem MultiMesh,
## kein einziger Physik-Körper. Die Kollision bleibt die einfache Kastenform der Gänge.
## Die Lampen sind Meshes mit einem flackernden OmniLight ohne Schatten.

const WOOD_MAT_PATH := "res://assets/cave/mine_timber.tres"
const SCENE_PATH := "res://scenes/level5/mine_timber.tscn"

const POST := Vector3(0.22, 2.2, 0.22)     ## Stempel (unten 0.1 m im Boden)
const POST_BOTTOM := -0.1
const CAP_H := 0.22                         ## Kappe: Höhe und Tiefe
const CAP_D := 0.26
const CAP_TOP := 2.26                       ## Fels hängt in Level 5 höchstens bis 2.28 herab
const BRACE := Vector3(0.12, 0.52, 0.12)    ## Strebe zwischen Stempel und Kappe

## Gänge: Name, Stempel-Abstand von der Mitte (x), Rahmen bei z, Lampen (z, Seite -1/+1).
## Ausgespart: Felsbrocken an der Wand der Einfahrt (z -6 bis -14), Hunt bei z -10,
## lose Decke bei z -44 und der Sprengschutt vor der Abkürzung (z -28.6).
const RUNS := [
	{
		"name": "Einfahrt", "half": 2.04,
		"frames": [7.2, 3.8, 0.4, -3.0, -5.7, -15.3],
		"lamps": [[3.8, -1.0], [-5.7, -1.0], [-15.3, 1.0]],
	},
	{
		"name": "Abkuerzung", "half": 1.55,
		"frames": [-30.5, -33.8, -37.1, -40.4, -47.2, -50.5, -53.8, -57.1, -61.5],
		"lamps": [[-33.8, 1.0], [-40.4, -1.0], [-50.5, 1.0], [-57.1, -1.0]],
	},
]

var _rng := RandomNumberGenerator.new()


func _initialize() -> void:
	_build.call_deferred()


func _build() -> void:
	_rng.seed = 1010
	var wood := _wood_material()
	var err := ResourceSaver.save(wood, WOOD_MAT_PATH)
	print(WOOD_MAT_PATH, " ", err)
	wood = load(WOOD_MAT_PATH)
	var root := Node3D.new()
	root.name = "Stollenausbau"
	var posts: Array[Transform3D] = []
	var caps: Array[Transform3D] = []
	var braces: Array[Transform3D] = []
	var lamps := Node3D.new()
	lamps.name = "Lampen"
	for run in RUNS:
		var half: float = run["half"]
		for z in run["frames"]:
			_frame(float(z), half, posts, caps, braces)
		for lamp in run["lamps"]:
			_lamp(lamps, float(lamp[0]), half, float(lamp[1]))
	root.add_child(_multimesh("Stempel", _box(POST, wood), posts))
	root.add_child(_multimesh("Kappen", _box(Vector3(1, CAP_H, CAP_D), wood), caps))
	root.add_child(_multimesh("Streben", _box(BRACE, wood), braces))
	root.add_child(lamps)
	_own(root, root)
	var packed := PackedScene.new()
	err = packed.pack(root)
	if err == OK:
		err = ResourceSaver.save(packed, SCENE_PATH)
	print(SCENE_PATH, " ", err, "  Rahmen: ", caps.size(), "  Lampen: ", lamps.get_child_count())
	root.free()
	quit()


## Ein Türstock: zwei Stempel, eine Kappe darüber, zwei kurze Streben in den oberen Ecken.
func _frame(z: float, half: float, posts: Array[Transform3D], caps: Array[Transform3D], braces: Array[Transform3D]) -> void:
	var cap_y := CAP_TOP - CAP_H * 0.5
	var post_top := CAP_TOP - CAP_H
	for side: float in [-1.0, 1.0]:
		# Stempel stehen leicht schräg nach innen, wie im echten Türstockausbau.
		var lean := deg_to_rad(2.2 + _rng.randf_range(-0.6, 0.6)) * side
		var basis := Basis(Vector3(0, 0, 1), lean).rotated(Vector3.UP, deg_to_rad(_rng.randf_range(-4.0, 4.0)))
		var center := Vector3(side * half, POST_BOTTOM + POST.y * 0.5, z + _rng.randf_range(-0.04, 0.04))
		posts.append(Transform3D(basis, center))
		# Strebe: von der Stempel-Innenseite schräg hoch unter die Kappe.
		var bx := side * (half - 0.26)
		var by := post_top - 0.2
		var brace_basis := Basis(Vector3(0, 0, 1), deg_to_rad(45.0) * side)
		braces.append(Transform3D(brace_basis, Vector3(bx, by, z)))
	var length := 2.0 * half + 0.5
	var cap_basis := Basis.from_scale(Vector3(length, 1, 1))
	cap_basis = Basis(Vector3(1, 0, 0), deg_to_rad(_rng.randf_range(-1.5, 1.5))) * Basis(Vector3(0, 0, 1), deg_to_rad(_rng.randf_range(-1.2, 1.2))) * cap_basis
	caps.append(Transform3D(cap_basis, Vector3(_rng.randf_range(-0.05, 0.05), cap_y, z)))


## Grubenlampe: hängt an einem Haken an der Innenseite eines Stempels.
func _lamp(parent: Node3D, z: float, half: float, side: float) -> void:
	var lamp := Node3D.new()
	lamp.name = "Lampe%d" % (parent.get_child_count() + 1)
	var inner := side * (half - POST.x * 0.5)   # Innenfläche des Stempels
	lamp.position = Vector3(inner - side * 0.12, 1.62, z)
	parent.add_child(lamp)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.13, 0.11, 0.09)
	metal.metallic = 0.6
	metal.roughness = 0.55
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(1.0, 0.78, 0.45)
	glass.emission_enabled = true
	glass.emission = Color(1.0, 0.62, 0.28)
	glass.emission_energy_multiplier = 3.2
	glass.roughness = 0.2
	# Haken vom Stempel zur Lampe
	_part(lamp, "Haken", _box(Vector3(0.14, 0.025, 0.025), metal), Vector3(side * 0.07, 0.2, 0))
	_part(lamp, "Buegel", _box(Vector3(0.02, 0.08, 0.02), metal), Vector3(0, 0.16, 0))
	_part(lamp, "Deckel", _cyl(0.03, 0.075, 0.05, metal), Vector3(0, 0.1, 0))
	_part(lamp, "Glas", _cyl(0.05, 0.05, 0.13, glass), Vector3(0, 0.01, 0))
	_part(lamp, "Fuss", _cyl(0.07, 0.065, 0.035, metal), Vector3(0, -0.07, 0))
	for i in 4:
		var a := TAU * (float(i) + 0.5) / 4.0
		_part(lamp, "Stab%d" % (i + 1), _box(Vector3(0.012, 0.15, 0.012), metal), Vector3(cos(a) * 0.058, 0.01, sin(a) * 0.058))
	var light := OmniLight3D.new()
	light.name = "Licht"
	light.light_color = Color(1.0, 0.66, 0.34)
	light.light_energy = 1.5
	light.omni_range = 7.5
	light.omni_attenuation = 1.3
	light.shadow_enabled = false
	light.position = Vector3(-side * 0.1, 0.0, 0)
	light.set_script(load("res://scripts/flicker_light.gd"))
	light.set("strength", 0.08)
	light.set("speed", 4.0)
	light.set("wobble", 0.01)
	lamp.add_child(light)


func _part(parent: Node3D, node_name: String, mesh: Mesh, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _multimesh(node_name: String, mesh: Mesh, transforms: Array[Transform3D]) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	if mm.buffer.is_empty():
		push_error("MultiMesh %s ist leer: Builder mit Renderer starten, nicht --headless" % node_name)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mmi


func _box(size: Vector3, material: Material) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	return mesh


func _cyl(top: float, bottom: float, height: float, material: Material) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 10
	mesh.rings = 1
	mesh.material = material
	return mesh


## Grubenholz: die Holztextur der Felsschalen, triplanar, dunkel und speckig.
func _wood_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/cave/textures/wood_planks_diffuse_1k.jpg")
	mat.albedo_color = Color(0.62, 0.5, 0.4)
	mat.normal_enabled = true
	mat.normal_texture = load("res://assets/cave/textures/wood_planks_nor_gl_1k.jpg")
	mat.normal_scale = 0.8
	mat.roughness_texture = load("res://assets/cave/textures/wood_planks_rough_1k.jpg")
	mat.roughness = 1.0
	mat.uv1_triplanar = true
	mat.uv1_triplanar_sharpness = 4.0
	mat.uv1_scale = Vector3(0.9, 0.35, 0.9)
	return mat


func _own(node: Node, root: Node) -> void:
	for child in node.get_children():
		child.owner = root
		if child.scene_file_path == "":
			_own(child, root)
