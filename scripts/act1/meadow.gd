extends "res://scripts/act1/landscape.gd"

const CHEST := Vector3(-23.9,0,-130.65)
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
	for side in [-1,1]:
		prop("nature/jungle_boulder",CHEST+Vector3(side*2.25,-0.38,1.2),3.7,side).scale *= Vector3(0.37,1,0.38)
		tuft(CHEST+Vector3(side*1.6,0,2.1),1.2)
	cascade(CHEST+Vector3(0,0,1.02),3.18)
	prop("nature/jungle_boulder",CHEST+Vector3(0,2.73,0.25),1.5).scale *= Vector3(1.92,1,0.76)
	var flow := AudioStreamPlayer3D.new()
	flow.stream = preload("res://assets/music/sounds/water_flow.wav")
	flow.position = CHEST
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
	if is_instance_valid(prompt) and prompt.visible and event.is_action_pressed("interact") and not GameState.has_flag(FOUND):
		get_viewport().set_input_as_handled()
		GameState.set_flag(FOUND)
		GameState.add_coin(5)
		GameState.flash_message("Wasserfallschatz gefunden!  +5 Münzen",3.0)
		sound(CHEST,preload("res://assets/music/sounds/coin.wav"))
		prompt.queue_free()
		chest.queue_free()
