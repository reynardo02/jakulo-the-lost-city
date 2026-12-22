extends SceneTree
## Baut zwei Szenen:
## - scenes/props/red_arrow.tscn: Pfeil mit roten Federn (James' Pfeil). Spitze zeigt nach -Z
##   (Godot-Vorwärts), Ursprung an der Spitze, Länge 0,8 m. Auch für Level 5 (Pfeil im Kapitän).
## - scenes/characters/james_bow_gear.tscn: Bogen und Köcher mit roten Pfeilen auf dem Rücken.
##   Wird an den Knochen "Spine" von assets/prolog/james.glb gehängt (Skelett in cm, darum
##   gleicht die Szene den Maßstab 0,01 mit `scale = 100` aus). Weglassen = Szene nicht einhängen.
## Aufruf: godot --headless --path . -s res://tools/props/build_james_gear.gd

const ARROW_OUT := "res://scenes/props/red_arrow.tscn"
const GEAR_OUT := "res://scenes/characters/james_bow_gear.tscn"
const BOW := "res://assets/village/tribal_bow.glb"
const LENGTH := 0.8

var _owner: Node


func _initialize() -> void:
	_save(_arrow(), ARROW_OUT)
	_save(_gear(), GEAR_OUT)
	quit()


func _save(node: Node, path: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var packed := PackedScene.new()
	var err := packed.pack(node)
	if err == OK:
		err = ResourceSaver.save(packed, path)
	print(path, ": ", "gespeichert" if err == OK else "Fehler %d" % err)
	node.free()


func _add(node: Node, parent: Node) -> Node:
	parent.add_child(node)
	node.owner = _owner
	return node


func _mat(color: Color, rough := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m


func _arrow() -> Node3D:
	var arrow := Node3D.new()
	arrow.name = "RedArrow"
	_owner = arrow
	var wood := _mat(Color(0.55, 0.38, 0.2))
	var iron := _mat(Color(0.25, 0.25, 0.27), 0.4)
	iron.metallic = 0.8
	var red := _mat(Color(0.8, 0.06, 0.05))
	red.cull_mode = BaseMaterial3D.CULL_DISABLED

	var shaft := MeshInstance3D.new()
	shaft.name = "Schaft"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.0045
	cyl.bottom_radius = 0.0045
	cyl.height = LENGTH - 0.05
	cyl.radial_segments = 6
	cyl.material = wood
	shaft.mesh = cyl
	shaft.rotation.x = PI / 2.0
	shaft.position.z = 0.05 + cyl.height / 2.0
	_add(shaft, arrow)

	var head := MeshInstance3D.new()
	head.name = "Spitze"
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.014
	cone.height = 0.06
	cone.radial_segments = 4
	cone.material = iron
	head.mesh = cone
	head.rotation.x = -PI / 2.0   # Spitze nach -Z
	head.position.z = 0.03
	_add(head, arrow)

	# Drei rote Federn am Ende
	for i in 3:
		var feather := MeshInstance3D.new()
		feather.name = "Feder%d" % (i + 1)
		var quad := QuadMesh.new()
		quad.size = Vector2(0.035, 0.13)
		quad.center_offset = Vector3(0.0175 + 0.004, 0, 0)
		quad.material = red
		feather.mesh = quad
		feather.rotation = Vector3(PI / 2.0, 0, 0)
		var holder := Node3D.new()
		holder.name = "Federhalter%d" % (i + 1)
		holder.position.z = LENGTH - 0.09
		holder.rotation.z = TAU * float(i) / 3.0
		_add(holder, arrow)
		_add(feather, holder)
	return arrow


func _gear() -> Node3D:
	var gear := Node3D.new()
	gear.name = "JamesBowGear"
	gear.scale = Vector3.ONE * 100.0   # Skelett von james.glb ist in cm
	_owner = gear

	# Bogen schräg über den Rücken, Sehne nach außen
	var bow_holder := Node3D.new()
	bow_holder.name = "Bogen"
	bow_holder.position = Vector3(0.02, -0.12, -0.17)
	# erst so drehen, dass sich der Bogen nach hinten wölbt, dann im Rücken schräg stellen
	bow_holder.basis = Basis(Vector3.BACK, 0.6) * Basis(Vector3.UP, PI / 2.0)
	_add(bow_holder, gear)
	var bow := (load(BOW) as PackedScene).instantiate() as Node3D
	bow.name = "Model"
	bow.scale = Vector3.ONE * 0.62   # Modell ist 1,9 m, James' Bogen 1,2 m
	_add(bow, bow_holder)

	# Köcher am rechten Schulterblatt, Pfeile ragen über die Schulter
	var quiver := Node3D.new()
	quiver.name = "Koecher"
	quiver.position = Vector3(-0.1, -0.2, -0.2)
	quiver.rotation = Vector3(-0.15, 0.0, -0.4)
	_add(quiver, gear)
	var tube := MeshInstance3D.new()
	tube.name = "Rohr"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.05
	cyl.bottom_radius = 0.045
	cyl.height = 0.6
	cyl.radial_segments = 10
	cyl.material = _mat(Color(0.36, 0.2, 0.1))
	tube.mesh = cyl
	_add(tube, quiver)
	var arrow_scene := load(ARROW_OUT) as PackedScene
	var spots := [Vector2(0.018, 0.0), Vector2(-0.018, 0.012), Vector2(0.0, -0.02), Vector2(-0.01, 0.025)]
	for i in spots.size():
		var a := arrow_scene.instantiate() as Node3D
		a.name = "Pfeil%d" % (i + 1)
		# Spitze steckt im Köcher, Federn oben
		a.rotation = Vector3(-PI / 2.0, 0.0, float(i) * 0.9)
		a.position = Vector3(spots[i].x, -0.3 - (i % 2) * 0.03, spots[i].y)
		_add(a, quiver)
	return gear
