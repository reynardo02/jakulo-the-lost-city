extends "res://scripts/act1/landscape.gd"

func _ready() -> void:
	rng.seed = 712
	var shrine := preload("res://scripts/act1/jaguar_shrine.gd").new()
	shrine.name = "Jaguarschrein"
	shrine.position = Vector3(4.5, 0, -1.6)
	add_child(shrine)
	var checkpoint := preload("res://scenes/checkpoint.tscn").instantiate()
	checkpoint.checkpoint_id = "tempel_pass"
	checkpoint.position = Vector3(0,0,-207)
	add_child(checkpoint)
	for side in [-1,1]:
		for i in 7:
			var at := Vector3(side*rng.randf_range(8.7,10.6),-0.18,-9-9.2*i)
			prop(["ruins/ruin_pillar_broken","ruins/ruin_wall_corner_ruin","schwefelklamm/jaguar_tablet"][i%3],
				at,rng.randf_range(1.7,3.8),-side*0.8+i*0.15)
			prop("ruins/ruin_rubble",at+Vector3(-side*1.1,0,1.2),0.7,i)
			prop("nature/roots",at+Vector3(0,0.12,1),0.64,i)
			tuft(at+Vector3(-side*1.6,0.15,-0.6),1.25)
		for i in 4:
			var at := Vector3(side*3.1,0.84*(i*5+2),-242-i*5)
			prop("props/torch",at,1.55)
			var fire := GPUParticles3D.new()
			fire.position = at+Vector3.UP*1.52
			fire.amount = 18
			fire.lifetime = 0.52
			var sparks := ParticleProcessMaterial.new()
			sparks.gravity = Vector3.UP*1.7
			sparks.direction = Vector3.UP
			sparks.spread = 17
			sparks.initial_velocity_min = 0.45
			sparks.initial_velocity_max = 1.12
			var flame := SphereMesh.new()
			flame.radius = 0.055
			flame.height = 0.24
			flame.rings = 3
			flame.radial_segments = 6
			var ember := StandardMaterial3D.new()
			ember.emission_enabled = true
			ember.emission = Color("ff9121")
			ember.emission_energy_multiplier = 5.0
			flame.material = ember
			fire.draw_pass_1 = flame
			fire.process_material = sparks
			add_child(fire)
			light(at+Vector3.UP*1.55,Color("ff9f45"),4,3.8)
		prop("schwefelklamm/jaguar_tablet",Vector3(side*6,0,-243),3.7,-side*0.5)
	light(Vector3(0,19,-259),Color("ffb44d"),7,3)
