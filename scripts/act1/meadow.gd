extends "res://scripts/act1/landscape.gd"

const POOL := Vector3(-25.1,0,-128.6)
const DIVE := preload("res://scripts/act1/dive.gd")
var pool_hint: Label3D
var curtain: MeshInstance3D
var swimming := false
const CHEST := POOL + Vector3(-0.88,0.22,-2.62)
const FOUND := "gp_waterfall_gold"
var flock: Array[Node3D] = []
var chest: Node3D
var prompt: Label3D
var elapsed := 0.0
@onready var player: CharacterBody3D = $"../Player"

func _ready() -> void:
	rng.seed = 713
	for i in 23:
		var p := Vector3((-1 if i%2 else 1)*rng.randf_range(6.7,10.5),0,-94-i*2.7)
		if absf(p.z+116)<4 or absf(p.z+141)<4:
			continue
		tuft(p, rng.randf_range(0.7,1.3))
		for j in 3:
			prop("nature/flower_"+["red","yellow","purple"][i%3],p+Vector3(j*0.52,0,rng.randf()-0.5),0.48+j*0.07,j)
	for i in 14:
		var at := Vector3((-1 if i%2 else 1)*10.7,-0.65,-18-i*5.4)
		prop("level3/reeds",at,1.6,i)
	# Goldene Falter sind Kulisse, nur die blauen zählen für den Auftrag.
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("ffae24")
	gold.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in 12:
		var fly := preload("res://assets/animals/blue_butterfly.glb").instantiate() as Node3D
		add_child(fly)
		fly.scale *= 1.4
		for mesh: MeshInstance3D in fly.find_children("*","MeshInstance3D",true,false):
			mesh.material_override = gold
		flock.append(fly)
	_waterfall()
	var flow := AudioStreamPlayer3D.new()
	flow.stream = preload("res://assets/music/sounds/water_flow.wav")
	flow.position = POOL
	flow.max_distance = 15
	flow.volume_db = -12
	flow.bus = &"Sounds"
	add_child(flow)
	flow.finished.connect(flow.play.bind(0.0))
	flow.play()
	if not GameState.has_flag(FOUND):
		chest = prop("props/field_chest",CHEST,0.68)
		prompt = label_at(CHEST+Vector3.UP,"")

func _process(delta: float) -> void:
	_update_pool()
	elapsed += delta
	for i in flock.size():
		var t := elapsed*1.3+i*2.4
		var fly := flock[i]
		fly.position = Vector3(sin(t)*1.8+(-5 if i%2 else 5),1.65+0.38*sin(t*2),(-5 if i<4 else -92-i*1.75)+1.4*cos(t))
		fly.rotation.y = t+PI/2
		fly.scale.x = 0.25+1.15*absf(sin(t*8))
	if is_instance_valid(prompt):
		prompt.text = GameState.action_label("interact")+"  Truhe öffnen"
		prompt.visible = player.global_position.distance_to(CHEST)<1.9 and player.is_physics_processing()

func _unhandled_input(event: InputEvent) -> void:
	if _start_dive(event):
		return
	if is_instance_valid(prompt) and prompt.visible and event.is_action_pressed("interact") and not GameState.has_flag(FOUND):
		get_viewport().set_input_as_handled()
		GameState.set_flag(FOUND)
		GameState.add_coin(5)
		GameState.flash_message("Wasserfallschatz gefunden!  +5 Münzen",3.0)
		sound(CHEST,preload("res://assets/music/sounds/coin.wav"))
		prompt.queue_free()
		chest.queue_free()

func _waterfall() -> void:
	# Die Felswände schließen seitlich und hinten aneinander an.
	# In der Front bleibt nur ein 2,2 m breiter Durchgang unter dem Wasser.
	for side in [-1,1]:
		_rock(Vector3(side*2.85,2,0), Vector3(3.5,4.6,1.35))
		_rock(Vector3(side*2.35,2,-2.05), Vector3(1.1,4.6,4.4))
		tuft(POOL+Vector3(side*2.4,-0.05,0.8),1.25)
		prop("nature/jungle_boulder",POOL+Vector3(side*3.35,-0.35,0.52),3.7,side).scale.x *= 0.62
		for i in 4:
			tuft(POOL+Vector3(side*(0.6+i*0.88),4.12,0.5),1.05+0.28*(i%2))
		prop("nature/fern_large",POOL+Vector3(side*1.78,3.54,0.88),1.48,side)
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
	if GameState.has_flag("jewel_gp_waterfall"):
		return
	var gem := Area3D.new()
	gem.name = "WasserfallSmaragd"
	gem.position = POOL + Vector3(0.9,0.82,-2.8)
	gem.collision_layer = 0
	gem.collision_mask = 2
	gem.set_script(preload("res://scripts/item_pickup.gd"))
	gem.set("item_id","jewel")
	gem.set("once",false)
	gem.set("pickup_flag","jewel_gp_waterfall")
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
	return not swimming and player.is_physics_processing() and player.is_on_floor() and player.global_position.z > POOL.z+0.6 and player.global_position.distance_to(POOL+Vector3.BACK)<3.15

func _update_pool() -> void:
	var inside := player.global_position.z < POOL.z+0.35 and absf(player.global_position.x-POOL.x) < 1.85 and player.global_position.z > POOL.z-4
	curtain.set_instance_shader_parameter("opacity",0.045 if inside else 1.0)
	pool_hint.visible = not swimming and not inside
	pool_hint.text = "Wasserfallgrotte"
	if GameState.has_flag(DIVE.POOL_GOLD):
		pool_hint.text += "  ·  Schatz geborgen"
	elif _near_pool():
		pool_hint.text = GameState.action_label("interact")+"   Zur Grotte tauchen"

func _start_dive(event: InputEvent) -> bool:
	if not event.is_action_pressed("interact") or GameState.ui_just_closed() or not _near_pool() or GameState.has_flag(DIVE.POOL_GOLD):
		return false
	get_viewport().set_input_as_handled()
	swimming = true
	var dive := DIVE.new()
	dive.short_course = true
	dive.position.y = -160
	dive.tree_exited.connect(func(): swimming = false)
	add_child(dive)
	return true
