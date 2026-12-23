extends "res://scripts/act1/landscape.gd"
## Bausteine aus Kalkstein für Tempelräume, die im Code gebaut werden: Wandstücke, Bodenplatten,
## Säulen, Masken, Dach. Genutzt von Inside the Temple und der Schaltkammer (Akt 2).
## Wände, Säulen, Schlangenköpfe, Tor und Masken sind Meshy-Modelle (auf ±0,95 m normiert).
## _fitted() setzt sie in den Platz der alten Blender-Teile ein.

const ROCK := preload("res://assets/ruins/materials/portal_stone.tres")
const WALL := preload("res://assets/temple/inside/meshy/wall_blocks.glb")
const WALL_MASK := preload("res://assets/temple/inside/meshy/wall_mask.glb")
const JADE_MASK := preload("res://assets/temple/inside/meshy/jade_mask.glb")
const TILE := preload("res://assets/temple/inside/paving.glb")
const GUARD := preload("res://assets/temple/inside/meshy/pillar.glb")
const GOLD := Color("ffac51")
const JADE := Color("46efd5")

var stone_finishes := {}
var meshy_bounds := {}
## Wände bekommen zusätzlich einen Kasten nur für die Kamera (Ebene 10), so dick wie die
## sichtbare Verkleidung (1,2 m statt 0,8 m Kollision). Sonst blieb die Kamerafeder erst in der
## Verkleidung stehen, und man sah durch die Wand nach draußen. Die Schaltkammer schaltet es ein.
var camera_walls := false
const CAMERA_LAYER := 1 << 9


func _model(scene: PackedScene, pos: Vector3, yaw := 0.0, parent: Node3D = self) -> Node3D:
	var model := scene.instantiate() as Node3D
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(surface) as StandardMaterial3D
			if material == null:
				continue
			var key := material.resource_name
			if key == "Basalt":
				mesh.set_surface_override_material(surface, ROCK)
			elif key in ["Kalk", "Moos"]:
				if not stone_finishes.has(key):
					var stone := material.duplicate() as StandardMaterial3D
					stone.uv1_triplanar = true
					stone.uv1_scale = Vector3.ONE * 0.34
					stone.albedo_texture = preload("res://assets/cave/textures/rock_face_diffuse_1k.jpg")
					stone.albedo_color = Color("ffe6bb") if key == "Kalk" else Color("c2d2b2")
					stone.normal_enabled = true
					stone.normal_texture = preload("res://assets/cave/textures/rock_face_nor_gl_1k.jpg")
					stone.normal_scale = 0.38
					stone_finishes[key] = stone
				mesh.set_surface_override_material(surface, stone_finishes[key])
	model.position = pos
	model.rotation.y = yaw
	parent.add_child(model)
	return model


# Passt ein Meshy-Modell in einen Kasten. Mit fit_height wird gleichmäßig nach der Höhe skaliert,
# das Modell steht dann unten auf dem Kasten und lehnt (back) an seiner Rückseite oder steht mittig.
func _fitted(scene: PackedScene, box: AABB, pos: Vector3, yaw := 0.0, parent: Node3D = self,
		turn := 0.0, fit_height := false, back := false) -> Node3D:
	var key := "%s/%s" % [scene.resource_path, turn]
	var holder := Node3D.new()
	var fit := Node3D.new()
	var model := scene.instantiate() as Node3D
	model.rotation.y = turn
	fit.add_child(model)
	holder.add_child(fit)
	if not meshy_bounds.has(key):
		var bounds := AABB()
		var first := true
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var local := model.transform * _relative(mesh, model)
			var part := local * mesh.get_aabb()
			bounds = part if first else bounds.merge(part)
			first = false
		meshy_bounds[key] = bounds
	var bounds: AABB = meshy_bounds[key]
	var size := box.size / bounds.size
	if fit_height:
		size = Vector3.ONE * size.y
	fit.scale = size
	var anchor := box.get_center()
	var source := bounds.get_center()
	if fit_height:
		anchor.y = box.position.y
		source.y = bounds.position.y
		if back:
			anchor.z = box.position.z
			source.z = bounds.position.z
	fit.position = anchor - source * size
	holder.position = pos
	holder.rotation.y = yaw
	parent.add_child(holder)
	return holder


func _relative(node: Node3D, top: Node3D) -> Transform3D:
	var result := Transform3D.IDENTITY
	while node != top:
		result = node.transform * result
		node = node.get_parent()
	return result


# Ein Wandstück ist 4 m breit (oder width), 8 m hoch und von beiden Seiten verkleidet.
func _panel(pos: Vector3, yaw := 0.0, parent: Node3D = self, carved := false, width := 4.0) -> Node3D:
	var face := WALL_MASK if carved else WALL
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = yaw
	parent.add_child(holder)
	for side: PackedScene in [face, WALL]:
		var part := _fitted(side, AABB(Vector3(-width / 2, 0, 0), Vector3(width, 8, 0.6)), Vector3.ZERO,
			0.0 if side == face else PI, holder)
		_dim(part)
	return holder


# Der helle Meshy-Kalkstein wird etwas abgedunkelt, damit Laternen und Jadelichter wirken.
func _dim(node: Node3D) -> void:
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
			if material == null:
				continue
			if not stone_finishes.has(material):
				var darker := material.duplicate() as BaseMaterial3D
				darker.albedo_color = material.albedo_color * Color(0.66, 0.64, 0.62)
				stone_finishes[material] = darker
			mesh.set_surface_override_material(surface, stone_finishes[material])


func _pillar(pos: Vector3, yaw := 0.0) -> void:
	_fitted(GUARD, AABB(Vector3(-1, 0, -1), Vector3(2, 7.95, 2)), pos, yaw, self, 0.0, true)


func _jade_mask(pos: Vector3, yaw: float, height := 1.5) -> void:
	_fitted(JADE_MASK, AABB(Vector3(-1, -height / 2, 0), Vector3(2, height, 1)), pos, yaw, self, 0.0, true, true)


func _solid(pos: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.shape = box
	body.add_child(collider)
	add_child(body)
	return body


func _wall(x: float, distance: float, yaw := 0.0, carved := false, width := 4.0) -> StaticBody3D:
	var body := _solid(Vector3(x, 4, -distance), Vector3(width, 8, 0.8))
	body.rotation.y = yaw
	_panel(Vector3.DOWN * 4, 0, body, carved, width)
	if camera_walls:
		# Dunkler Steinkern in der Wand: Die Meshy-Verkleidung füllt ihren Kasten nicht ganz aus,
		# an Stößen und am Fuß blieben schmale Schlitze, durch die man ins Leere sah.
		var core := MeshInstance3D.new()
		core.name = "Kern"
		var core_box := BoxMesh.new()
		core_box.size = Vector3(width + 0.2, 8.7, 0.7)
		core_box.material = _core_material()
		core.mesh = core_box
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(core)
		var cam := StaticBody3D.new()
		cam.name = "KameraWand"
		cam.collision_layer = CAMERA_LAYER
		cam.collision_mask = 0
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(width, 8, 1.3)
		shape.shape = box
		cam.add_child(shape)
		body.add_child(cam)
	return body


var _core_mat: StandardMaterial3D


func _core_material() -> StandardMaterial3D:
	if _core_mat == null:
		_core_mat = StandardMaterial3D.new()
		_core_mat.albedo_color = Color(0.2, 0.16, 0.12)
		_core_mat.roughness = 1.0
	return _core_mat


func _floor(x: float, distance: float, height := 0.0) -> void:
	_model(TILE, Vector3(x, height, -distance))
	_solid(Vector3(x, height - 0.25, -distance), Vector3(4, 0.5, 4))


func _roof(distance: float, width: float, depth: float, x := 0.0) -> Node3D:
	var roof := _solid(Vector3(x, 8.25, -distance), Vector3(width, 0.5, depth))
	_model(TILE, Vector3.UP * 0.25, 0, roof).scale = Vector3(width / 4, 1, depth / 4)
	return roof
