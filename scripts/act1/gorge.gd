extends "res://scripts/act1/landscape.gd"

func _ready() -> void:
	rng.seed = 611
	# Überlappende Felssporne verengen den Laufweg abwechselnd von links und rechts.
	for i in 6:
		var side := -1 if i%2 else 1
		var center := Vector3(side*6.45,-0.65,-139-10*i)
		for j in range(-2,3):
			var at := center + Vector3(side*(absf(j)*1.5-2),0,2.4*j)
			var h := 6.7-absf(j)*1.45
			prop("schwefelklamm/sulfur_cliff",at,h,-side*PI/2+signf(j)*0.45)
			var body := StaticBody3D.new()
			body.position = at+Vector3.UP*h/2
			var shape := CollisionShape3D.new()
			var rock := CylinderShape3D.new()
			rock.radius = 0.84
			rock.height = h
			shape.shape = rock
			body.add_child(shape)
			add_child(body)
		for j in 4:
			prop("schwefelklamm/fumarole",center+Vector3(-side*3,0.57,j*0.52-0.8),0.38+j*0.06,j)
	for i in 6:
		var p := Vector3((-1 if i%2 else 1)*6.95,0,-8-11*i)
		prop("schwefelklamm/fumarole",p,0.54,i)
		var vent := GPUParticles3D.new()
		vent.amount = 12
		vent.position = p
		vent.lifetime = 2.0
		var mist := ParticleProcessMaterial.new()
		mist.gravity = Vector3(0,0.65,0)
		mist.direction = Vector3.UP
		mist.initial_velocity_min = 0.35
		mist.initial_velocity_max = 0.8
		mist.color = Color(0.82,0.72,0.36,0.22)
		vent.process_material = mist
		var quad := QuadMesh.new()
		quad.material = preload("res://scripts/steam_vent.gd").puff_material()
		vent.draw_pass_1 = quad
		add_child(vent)
	for cave in $"../Schwefelwellen/Nischen".get_children():
		if cave.name.begins_with("Bucht") and int(cave.name.substr(5))%12==6:
			prop("props/field_chest",Vector3(-1.07,0,-2.14),0.46,0.36,cave)
			prop("props/barrel",Vector3(-1.14,0,-1.49),0.68,0.12,cave)
