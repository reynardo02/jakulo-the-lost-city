extends Node3D
var skin := ShaderMaterial.new()
var spine := PackedVector3Array()

func _ready() -> void:
	spine.resize(21)
	skin.shader = preload("res://scripts/act1/river_eel.gdshader")
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = skin
		mesh.extra_cull_margin = 4.0

func swim(time: float, index: int, swimmer: Vector3) -> bool:
	var phase := time*1.35 + index*2.15
	position = Vector3(3.1*sin(phase), 2.6+sin(phase*0.7), -16-index*13+1.4*cos(phase))
	var hit := position.distance_squared_to(swimmer) < 0.39
	for j in range(1,21):
		var t := j/20.0
		var lag := phase - t*1.48
		var tangent := Vector3(3.1*cos(lag), 0, -1.4*sin(lag)).normalized()
		var wave := sin(time*5.2-t*7.2)*(0.28+t*0.52)
		spine[j] = spine[j-1] - tangent.rotated(Vector3.UP,wave)*0.175
		if (position+spine[j]).distance_squared_to(swimmer) < 0.39:
			hit = true
	skin.set_shader_parameter("spine",spine)
	return hit
