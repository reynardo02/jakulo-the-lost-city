extends "res://scripts/city_vista.gd"
## Jakulo von der Tempeltreppe aus (Level 7): dieselbe Stadt wie im Ausblick von Level 6, aber
## ohne dessen Berghang. Das Gelände drumherum baut level_7_valley.gd. Der Fels hinter der
## Tempeltreppe fehlt hier: An seiner Stelle endet der Sims mit dem Portal, dahinter beginnt
## die Treppe, auf der Level 8 anfängt.


func height_at(x: float, z: float) -> float:
	var at := Vector3(x, 0, z) + position
	return (get_parent().valley.far_height(at.x, at.z) as float) - position.y


func _build_city() -> void:
	city = CityModel.new()
	city.name = "Stadt"
	city.position.y = -CityModel.GROUND_Y
	city.with_cliff = false
	add_child(city)


func _build_slope() -> void:
	pass


## Dschungel im ganzen Kessel: dicht neben Tempel und Treppe, um die Stadt herum bis an den Berg.
func _plant_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6061
	# In Stücken von 60 m, damit alles außerhalb des Bildes wegfällt
	var groups := {}
	for i in 1500:
		var x := rng.randf_range(-175, 175)
		var z := rng.randf_range(-215, 206)
		if clearing.has_point(Vector2(x, z)) or absf(x) < 19.0 and z > 20.0 or height_at(x, z) > 60.0:
			continue
		if absf(x) < 72.0 and z > 36.0 and z < 90.0:
			continue   # freie Sicht von der Treppe auf die Stadt
		var key := Vector3i(rng.randi() % 3, floori(x / 60.0), floori(z / 60.0))
		if not groups.has(key):
			groups[key] = [] as Array[Transform3D]
		var turn := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(1.3, 2.4))
		groups[key].append(Transform3D(turn, Vector3(x, height_at(x, z) - 0.4, z)))
	for key: Vector3i in groups:
		CityModel.crowd(self, TREES[key.x], groups[key])
