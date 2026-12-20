extends "res://scripts/act1/landscape.gd"

const ORDER := ["Mond","Stern","Sonne"]
const SEALS := ["Sonne","Mond","Stern"]
var progress := 0
var lamps: Array[OmniLight3D] = []
var prompt: Label3D
var near := -1
@onready var player: CharacterBody3D = $"../Player"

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
	for i in 3:
		var at := Vector3([-4.5,-1.7,3.5][i],0,-237)
		prop("ruins/ruin_pedestal",at,0.85)
		prop("level3/jewel_v2",at+Vector3.UP*0.86,0.38,i)
		label_at(at+Vector3.UP*1.64,SEALS[i])
		lamps.append(light(at+Vector3.UP*1.32,Color("46edcf"),2.8,0))
	prompt = label_at(Vector3(0,2.7,-238),"")
	if GameState.has_flag("temple_sun"):
		for lamp in lamps:
			lamp.light_energy = 4
		set_process(false)

func _process(_delta: float) -> void:
	near = -1
	for i in lamps.size():
		if player.global_position.distance_to(lamps[i].position-Vector3.UP) < 1.75:
			near = i
	prompt.text = "Der Mond begrüßt den ersten Stern.\nZuletzt erwacht der Tag."
	if near >= 0:
		prompt.text = "%s   %s berühren  ·  %d / 3" % [GameState.action_label("interact"), SEALS[near],progress]

func _unhandled_input(event: InputEvent) -> void:
	if near >= 0 and player.is_physics_processing() and event.is_action_pressed("interact") and not GameState.ui_just_closed():
		get_viewport().set_input_as_handled()
		_touch(near)

func _touch(index: int) -> void:
	if GameState.has_flag("temple_sun"):
		return
	if SEALS[index] != ORDER[progress]:
		progress = 0
		for lamp in lamps:
			lamp.light_energy = 0
		sound(lamps[index].position,preload("res://assets/music/sounds/stone_hit.wav"))
		GameState.flash_message("Die Siegel erlöschen. Beginne mit dem Mond.",2)
		return
	lamps[index].light_energy = 4
	sound(lamps[index].position,preload("res://assets/music/sounds/coin.wav"))
	progress += 1
	if progress == ORDER.size():
		GameState.set_flag("temple_sun")
		GameState.flash_message("Die drei Siegel leuchten. Das Tor auf dem Gipfel ist offen!",3)
		prompt.hide()
		near = -1
		set_process(false)
