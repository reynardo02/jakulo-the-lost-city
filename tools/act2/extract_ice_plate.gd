extends SceneTree
## Holt das Netz aus der Meshy-Eisplatte (mittig gerissen) und speichert es als
## assets/level6/eisplatte_riss.res, das Netz der "Platte" der Eisplatte in Level 6.
## Die Platte wird auf Passbreite skaliert (SIZE_SCALE, Unterkante y = 0). Die rechte Hälfte
## (Dreiecke rechts vom Riss GAP_X) schwenkt um ihre Außenkante OPEN_DEG Grad zum Pass hin
## auf: halb offen, damit man sieht, dass sich da etwas aufschlagen lässt.
## Material: Eisshader, etwas dunkler und blauer als die Kletterwände.
## Aufruf: godot --headless --path . -s res://tools/act2/extract_ice_plate.gd -- <res://quelle.glb>

const SIZE_SCALE := Vector3(1.53, 1.75, 0.38)
const GAP_X := 0.05            # Riss im Meshy-Modell (Modellmaß)
const OPEN_DEG := 24.0
const OUT := "res://assets/level6/eisplatte_riss.res"


func _initialize() -> void:
	var src := "res://tmp_plate.glb"
	if OS.get_cmdline_user_args().size() > 0:
		src = OS.get_cmdline_user_args()[0]
	var scene := (load(src) as PackedScene).instantiate()
	var mi := scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var source := mi.mesh as ArrayMesh
	var arrays := source.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var aabb := source.get_aabb()
	var lift := -aabb.position.y * SIZE_SCALE.y
	var hinge := Vector3((aabb.position.x + aabb.size.x) * SIZE_SCALE.x, 0.0, 0.0)
	var turn := Basis(Vector3.UP, deg_to_rad(OPEN_DEG))
	# Normalen unter ungleichmäßiger Skalierung: mit der inversen Skalierung umrechnen
	var inv := Vector3(1.0 / SIZE_SCALE.x, 1.0 / SIZE_SCALE.y, 1.0 / SIZE_SCALE.z)
	var out_v := PackedVector3Array()
	var out_n := PackedVector3Array()
	var out_i := PackedInt32Array()
	var remap := [{}, {}]   # je Seite: alter Index -> neuer Index
	for t in range(0, index.size(), 3):
		var c := (verts[index[t]] + verts[index[t + 1]] + verts[index[t + 2]]) / 3.0
		var side := 1 if c.x > GAP_X else 0
		for k in 3:
			var old := index[t + k]
			if not remap[side].has(old):
				var p := verts[old] * SIZE_SCALE + Vector3(0, lift, 0)
				var n := (normals[old] * inv).normalized()
				if side == 1:
					p = hinge + turn * (p - hinge)
					n = turn * n
				remap[side][old] = out_v.size()
				out_v.append(p)
				out_n.append(n)
			out_i.append(remap[side][old])
	var new_arrays := []
	new_arrays.resize(Mesh.ARRAY_MAX)
	new_arrays[Mesh.ARRAY_VERTEX] = out_v
	new_arrays[Mesh.ARRAY_NORMAL] = out_n
	new_arrays[Mesh.ARRAY_INDEX] = out_i
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, new_arrays)
	var ice := ShaderMaterial.new()
	ice.shader = load("res://assets/level6/ice.gdshader")
	ice.set_shader_parameter("deep_color", Color(0.07, 0.3, 0.56))
	ice.set_shader_parameter("surface_color", Color(0.42, 0.68, 0.88))
	ice.set_shader_parameter("glow", 0.3)
	mesh.surface_set_material(0, ice)
	print("Ecken ", out_v.size(), " (", verts.size(), " vorher), AABB ", mesh.get_aabb())
	print(ResourceSaver.save(mesh, OUT, ResourceSaver.FLAG_COMPRESS))
	scene.free()
	quit()
