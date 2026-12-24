extends Node3D
## Roter Warnring am Boden wie beim Eiswicht: Die Füllung wächst bis zum Rand, dann kommt der Biss.

var _fill: MeshInstance3D


static func make(radius: float) -> Node3D:
	var ring := (load("res://scripts/act3/warn_ring.gd") as GDScript).new() as Node3D
	ring._build(radius)
	return ring


func _build(radius: float) -> void:
	top_level = true
	var torus := TorusMesh.new()
	torus.inner_radius = radius - 0.1
	torus.outer_radius = radius
	torus.rings = 32
	torus.ring_segments = 6
	_part(torus, Color(1.0, 0.25, 0.12, 0.85)).scale = Vector3(1, 0.25, 1)
	var disc := CylinderMesh.new()
	disc.top_radius = radius - 0.08
	disc.bottom_radius = radius - 0.08
	disc.height = 0.01
	disc.radial_segments = 32
	_fill = _part(disc, Color(1.0, 0.35, 0.2, 0.4))
	grow(0.0)


func _part(mesh: Mesh, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func grow(k: float) -> void:
	var s := lerpf(0.08, 1.0, clampf(k, 0.0, 1.0))
	_fill.scale = Vector3(s, 1, s)
