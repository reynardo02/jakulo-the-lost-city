extends "res://scripts/act1/landscape.gd"

const POOL := Vector3(-4.65,0,97)
const DIVE := preload("res://scripts/act1/dive.gd")
var pool_hint: Label3D
var curtain: MeshInstance3D
var swimming := false
@onready var swimmer: CharacterBody3D = $"../Player"

func _ready() -> void:
	# Die Umgebung unter dem einfachen Node in Level 1 nutzt Weltkoordinaten.
	top_level = true
	global_transform = Transform3D.IDENTITY
	rng.seed = 493
	var first := has_node("../Umgebung/JaguarRevier")
	for side in [-1, 1]:
		for i in 12:
			var z := (-82.5 if first else -22.5) - i * (1.32 if first else 1.75)
			var p := Vector3(side * rng.randf_range(5.48, 5.94), -0.65, z)
			prop("deco/river_stone", p, rng.randf_range(0.42, 0.81), rng.randf()*TAU)
			if i % 3 != 1:
				prop("level3/reeds", p + Vector3(side*0.2,0.16,0.26), rng.randf_range(0.8,1.35), z)
	if first:
		_tracks()
	else:
		_village()
		_waterfall()

func _waterfall() -> void:
	$"../Dschungelpfad/Deko/Pflanze4".position.x = -7.1
	# Die Felswände schließen seitlich und hinten aneinander an.
	# In der Front bleibt nur ein 2,2 m breiter Durchgang unter dem Wasser.
	for side in [-1,1]:
		_rock(Vector3(side*1.95,2,0), Vector3(1.7,4.6,1.35))
		_rock(Vector3(-1.85 if side < 0 else 2.35,2,-2.05), Vector3(1.1,4.6,4.4))
		tuft(POOL+Vector3(side*2.4,-0.05,0.8),1.25)
	_rock(Vector3(0,2,-4.25), Vector3(5.8,4.6,1.2))
	_rock(Vector3(0,4.2,-1.95), Vector3(5.5,1.1,4.9))
	curtain = cascade(POOL,4.35,2.36,2.85)
	light(POOL+Vector3(0,2.1,1.35), Color("8edfd8"), 4.1, 1.3)
	light(POOL+Vector3(0,2.45,-2), Color("67d7d4"), 4.0, 1.0)
	pool_hint = label_at(POOL+Vector3(0,1.7,1.55),"")
	_emerald()

func _rock(offset: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = POOL+offset
	var shape := CollisionShape3D.new()
	var solid := BoxShape3D.new()
	solid.size = size
	shape.shape = solid
	body.add_child(shape)
	add_child(body)
	var asset := "nature/jungle_boulder"
	# Hinter den unregelmäßigen Felskanten bleiben die Ecken der Grotte geschlossen.
	var lining := MeshInstance3D.new()
	var block := BoxMesh.new()
	block.size = size - Vector3.ONE*0.12
	block.material = preload("res://assets/ruins/materials/portal_stone.tres")
	lining.mesh = block
	body.add_child(lining)
	var rock := prop(asset,body.position,size.y)
	var box: AABB = bounds[asset]
	rock.scale = (size + Vector3(0.32,0.36,0.32)) / box.size
	rock.position = body.position - rock.basis * box.get_center()

func _emerald() -> void:
	if GameState.has_flag("jewel_l2_waterfall"):
		return
	var gem := Area3D.new()
	gem.name = "WasserfallSmaragd"
	gem.position = POOL + Vector3(0.9,0.82,-2.8)
	gem.collision_layer = 0
	gem.collision_mask = 2
	gem.set_script(preload("res://scripts/item_pickup.gd"))
	gem.set("item_id","jewel")
	gem.set("once",false)
	gem.set("pickup_flag","jewel_l2_waterfall")
	gem.set("message","Ein Smaragd hinter dem Wasserfall!")
	var shape := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.62
	shape.shape = ball
	gem.add_child(shape)
	var model := preload("res://assets/level3/jewel_v2.glb").instantiate() as Node3D
	model.name = "Model"
	model.scale *= 0.8
	var green := StandardMaterial3D.new()
	green.albedo_color = Color("13df80")
	green.roughness = 0.11
	green.metallic = 0.38
	green.emission_enabled = true
	green.emission = Color("06a452")
	green.emission_energy_multiplier = 0.65
	for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		mesh.material_override = green
	gem.add_child(model)
	add_child(gem)
	light(gem.position+Vector3.UP*0.25,Color("3ef898"),1.9,0.84).reparent(gem)

func _near_pool() -> bool:
	return is_instance_valid(pool_hint) and not swimming and swimmer.is_physics_processing() and swimmer.is_on_floor() and swimmer.global_position.z > POOL.z+0.6 and swimmer.global_position.distance_to(POOL+Vector3.BACK)<3.15

func _process(_delta: float) -> void:
	if not pool_hint:
		return
	var inside := swimmer.global_position.z < POOL.z+0.35 and absf(swimmer.global_position.x-POOL.x) < 1.85 and swimmer.global_position.z > POOL.z-4
	curtain.set_instance_shader_parameter("opacity",0.045 if inside else 1.0)
	pool_hint.visible = not swimming and not inside
	pool_hint.text = "Wasserfallgrotte"
	if GameState.has_flag(DIVE.POOL_GOLD):
		pool_hint.text += "  ·  Schatz geborgen"
	elif _near_pool():
		pool_hint.text = GameState.action_label("interact")+"   Zur Grotte tauchen"

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or GameState.ui_just_closed() or not _near_pool() or GameState.has_flag(DIVE.POOL_GOLD):
		return
	get_viewport().set_input_as_handled()
	swimming = true
	var dive := DIVE.new()
	dive.short_course = true
	dive.position.y = -160
	dive.tree_exited.connect(func(): swimming = false)
	add_child(dive)

func _tracks() -> void:
	for side in [-1, 1]:
		for i in 16:
			var p := Vector3(side * rng.randf_range(5.1, 5.9), -0.09, -6-i*4.6)
			tuft(p, rng.randf_range(0.6, 1.6))
			if i % 5 == 0:
				prop("nature/jungle/bamboo_cluster",p,4.0+i*0.16,i)
		prop("obstacle/fallen_jungle_log", Vector3(55, -0.15, -117+side*14), 1.2, side*0.6)
	var mud := StandardMaterial3D.new()
	mud.albedo_color = Color("372719")
	for i in 9:
		var paw := Vector3(36+i*0.94, 0.022, -117+sin(i*0.7)*0.92+0.21*(i%2))
		for toe in range(-1,4):
			var pad := MeshInstance3D.new()
			var oval := SphereMesh.new()
			oval.radial_segments = 8
			oval.rings = 3
			pad.mesh = oval
			pad.material_override = mud
			pad.scale = Vector3(0.22,0.013,0.26) if toe < 0 else Vector3(0.088,0.012,0.068)
			pad.position = paw if toe < 0 else paw + Vector3(0.18-absf(toe-1.5)*0.04,0,(toe-1.5)*0.083)
			add_child(pad)
	var stump := prop("nature/jungle/kapok_stump",Vector3(43, -0.15, -119.6),2.35)
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color("d19856")
	# Drei frische Kerben auf der dem Weg zugewandten Rinde.
	var mesh := stump.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
	var faces := mesh.mesh.get_faces()
	for i in 3:
		var a := Vector3(43.0+i*0.11,1.24,-116.0)
		var b := a + Vector3(-0.2,-0.65,0)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var prev: Array[Vector3] = []
		var drawn := false
		for j in 17:
			var start := a.lerp(b,j/16.0)
			var hit: Variant = null
			var origin := mesh.to_local(start)
			var end := mesh.to_local(start+Vector3.FORWARD*5)
			for k in range(0,faces.size(),3):
				var point_on_mesh = Geometry3D.segment_intersects_triangle(origin,end,faces[k],faces[k+1],faces[k+2])
				if point_on_mesh != null and (hit == null or origin.distance_squared_to(point_on_mesh)<origin.distance_squared_to(hit)):
					hit = point_on_mesh
			if hit == null:
				prev.clear()
				continue
			var point := mesh.to_global(hit)+Vector3.BACK*0.008
			var w := Vector3.RIGHT*0.025*sin(PI*j/16.0)
			if prev.size():
				for v in [prev[0],point-w,point+w,prev[0],point+w,prev[1]]:
					st.add_vertex(v)
					drawn = true
			prev.assign([point-w,point+w])
		if drawn:
			var scar := MeshInstance3D.new()
			st.generate_normals()
			scar.mesh = st.commit()
			bark.cull_mode = BaseMaterial3D.CULL_DISABLED
			scar.material_override = bark
			add_child(scar)
	if not GameState.has_flag("jaguar_evaded"):
		GameState.flag_set.connect(_reveal)

func _reveal(id: String) -> void:
	if id != "jaguar_evaded":
		return
	var player := get_node("../Player") as CharacterBody3D
	var old := get_viewport().get_camera_3d()
	if not old or not player.is_physics_processing() or not player.is_on_floor():
		return
	var camera := Camera3D.new()
	add_child(camera)
	camera.position = Vector3(78,3.8,-114)
	camera.look_at(Vector3(94,2,-117.75))
	camera.make_current()
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	var pan := create_tween()
	pan.tween_property(camera,"position",Vector3(83,2.4,-116),1.45).set_trans(Tween.TRANS_SINE)
	await pan.finished
	old.make_current()
	camera.queue_free()
	player.set_physics_process(true)

func _village() -> void:
	for p: Vector3 in [Vector3(-5,0,-191),Vector3(6,0,-201),Vector3(-6,0,-210),Vector3(4,0,-217)]:
		var grass := preload("res://scenes/village/hiding_zone.tscn").instantiate() as Node3D
		grass.position = p
		add_child(grass)
		for i in 12:
			prop("level3/reeds",p+Vector3((i%4-1.5)*0.84,-0.05,(i/4-1)*1.1),rng.randf_range(0.94,1.35),i)
		var side := signf(p.x)
		for i in 2:
			var at := p + Vector3(1.95*side,0,i-0.45)
			prop("props/barrel" if i else "props/crate",at,1.1,i*0.17)
			var body := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(0.86,1.08,0.86)
			shape.shape = box
			body.position = at+Vector3.UP*0.54
			body.add_child(shape)
			add_child(body)
	var porter := get_node("../Umgebung/Dorf/BewohnerAlltag0") as Node3D
	prop("props/crate",Vector3(0,0.77,0.37),0.38,0,porter)
	_cart(Vector3(-5.4,0,-207.0))
	var cook := get_node("../Umgebung/Dorf/BewohnerAlltag1") as Node3D
	var partner := preload("res://scripts/village_routine.gd").new()
	partner.position = Vector3(-2.2,0,-215)
	partner.work_offset = Vector3(-0.2,0,-2.0)
	var model := preload("res://assets/village/villager.glb").instantiate()
	partner.add_child(model)
	add_child(partner)
	var talk := label_at(Vector3.ZERO,"")
	var loop := create_tween().set_loops()
	loop.tween_interval(8)
	loop.tween_callback(func(): talk.global_position = cook.global_position+Vector3.UP*2.15; talk.text = "Ist der Käfig bewacht?")
	loop.tween_interval(2.6)
	loop.tween_callback(func(): talk.global_position = partner.global_position+Vector3.UP*2.15; talk.text = "Die Wache läuft am Feuer vorbei.")
	loop.tween_interval(3)
	loop.tween_callback(func(): talk.text = "")
	loop.tween_interval(16)

func _cart(at: Vector3) -> void:
	var cart := StaticBody3D.new()
	cart.position = at
	cart.rotation.y = -0.18
	add_child(cart)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.46,1.3,2.1)
	shape.position.y = 0.65
	shape.shape = box
	cart.add_child(shape)
	var wood := StandardMaterial3D.new()
	wood.albedo_texture = preload("res://assets/level3/wood_planks.png")
	wood.albedo_color = Color("ab805b")
	var plank := func(center: Vector3,size: Vector3):
		var board := MeshInstance3D.new()
		board.mesh = BoxMesh.new()
		board.mesh.size = size
		board.material_override = wood
		board.position = center
		cart.add_child(board)
	plank.call(Vector3(0,0.54,0),Vector3(1.25,0.16,2.1))
	for side in [-1,1]:
		plank.call(Vector3(0,0.9,side),Vector3(1.2,0.7,0.1))
		plank.call(Vector3(0.58*side,0.9,0),Vector3(0.1,0.7,2.1))
		for end in [-1,1]:
			var wheel := MeshInstance3D.new()
			var rim := CylinderMesh.new()
			rim.height = 0.14
			rim.top_radius = 0.41
			rim.bottom_radius = 0.41
			wheel.mesh = rim
			wheel.material_override = wood
			wheel.rotation.z = PI/2
			wheel.position = Vector3(0.69*side,0.42,0.67*end)
			cart.add_child(wheel)
		prop("props/barrel",Vector3(0,0.62,0.45*side),0.94,side,cart)
