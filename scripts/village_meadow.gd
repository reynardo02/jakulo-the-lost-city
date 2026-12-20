extends "res://scripts/grass_field.gd"

# Gleiche Wegachsen wie im Bodenmaterial, samt Dorfplatz und freien Arbeitsflächen.
func _ready() -> void:
	blades_per_m2 = 34.0
	blade_height = Vector2(0.12, 0.32)
	flowers_per_m2 = 1.15
	color_variation = 0.7
	up_normal_blend = 0.85
	path_half_width = 1.18
	worn_paths = [
		Vector4(0, 16, 0, -10), Vector4(0, 0, -10, -4),
		Vector4(-10, -4, -10, -10), Vector4(0, 0, 11, 2),
		Vector4(-12, 10, 0, 5), Vector4(4, 6, 12, 11),
		Vector4(-10, -10, -21, -10)
	]
	super()


func _extra_surfaces() -> Array[Transform3D]:
	var patches: Array[Transform3D] = []
	for x in range(-18, 19, 4):
		for z in range(-18, 19, 4):
			patches.append(Transform3D(Basis.IDENTITY, Vector3(x, 0, z)))
	return patches


func _on_path(point: Vector2, half_width := -1.0) -> bool:
	if point.length_squared() < 16 or point.distance_squared_to(Vector2(6, 7)) < 5:
		return true
	if point.x > 4 and point.x < 16 and point.y > -15 and point.y < 3:
		return true
	if absf(point.x) > 11.6 and point.y > -6 and point.y < 16:
		return true
	if point.distance_squared_to(Vector2(0, -14)) < 19:
		return true
	return super(point, half_width)
