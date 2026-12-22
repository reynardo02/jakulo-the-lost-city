extends "res://scripts/act1/landscape.gd"

const FALLS := Vector3(-7.3,0,-16)
var prompt: Label3D
var diving := false
@onready var player: CharacterBody3D = $"../Player"

func _ready() -> void:
	for side in [-1,1]:
		prop("nature/jungle_boulder",FALLS+Vector3(side*2.15,-0.5,-0.65),4.4,side).scale *= Vector3(0.45,1,0.56)
		tuft(FALLS+Vector3(side*1.9,0,1.3),1.25)
	prop("nature/jungle_boulder",FALLS+Vector3(0,-0.2,-2.1),5.2).scale *= Vector3(0.74,1,0.37)
	prop("nature/jungle_boulder",FALLS+Vector3(0,3.55,-0.75),1.6).scale.x *= 1.65
	cascade(FALLS,4.2)
	for i in 5:
		tuft(FALLS+Vector3(i-2,3.94,-0.44),0.84+i%2*0.4)
	prompt = label_at(FALLS+Vector3(0,2.4,1.55),"")
	var trail := StandardMaterial3D.new()
	trail.albedo_color = Color("533820")
	for i in 12:
		var shoe := MeshInstance3D.new()
		shoe.mesh = SphereMesh.new()
		shoe.material_override = trail
		shoe.scale = Vector3(0.16,0.008,0.3)
		shoe.position = Vector3(-10-i*0.68,0.045,-7.3-minf(i*0.34,2.7)+0.26*(i%2))
		shoe.rotation.y = 1.1
		add_child(shoe)
	_market()
	for i in 2:
		var child := preload("res://scripts/village_routine.gd").new()
		child.position = Vector3(4+i*1.2,0,11.0-i*4.6)
		child.speed = 1.9+i*0.35
		child.work_offset = Vector3(0,0,-4.6+i*9.2)
		# Zwei Kinder in unterschiedlicher Kleidung (eingefärbte Varianten von villager.glb).
		var model := (preload("res://assets/village/villager_c.glb") if i == 0 \
			else preload("res://assets/village/villager_b.glb")).instantiate() as Node3D
		model.scale *= 0.63
		child.add_child(model)
		add_child(child)
	var ball := MeshInstance3D.new()
	ball.mesh = SphereMesh.new()
	ball.scale *= 0.36
	var leather := StandardMaterial3D.new()
	leather.albedo_color = Color("a35328")
	ball.material_override = leather
	ball.position = Vector3(4.5,0.18,10.6)
	add_child(ball)
	var roll := ball.create_tween().set_loops()
	roll.tween_interval(3)
	roll.tween_property(ball,"position:z",6.8,2.1)
	roll.tween_interval(8)
	roll.tween_property(ball,"position:z",10.6,2.1)
	roll.tween_interval(2)

func _market() -> void:
	var at := Vector3(-10,0,-6.2)
	for i in 3:
		var cloth := MeshInstance3D.new()
		var bolt := CylinderMesh.new()
		bolt.height = 0.72
		bolt.top_radius = 0.105
		bolt.bottom_radius = bolt.top_radius
		var fabric := StandardMaterial3D.new()
		fabric.albedo_color = Color(["a04e37","e5b455","25847b"][i])
		bolt.material = fabric
		cloth.mesh = bolt
		cloth.rotation.x = PI/2
		cloth.position = at+Vector3(0.61+0.21*i,0.12,0)
		add_child(cloth)
	prop("props/crate",at,0.8,0.05)
	for i in 5:
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color(["2aa57e","9f375c","cc8034"][i%3])
		glass.metallic = 0.31
		glass.roughness = 0.18
		for part in 2:
			var flask := MeshInstance3D.new()
			flask.mesh = SphereMesh.new() if part==0 else CylinderMesh.new()
			flask.scale = Vector3(0.14,0.18,0.14) if part==0 else Vector3(0.057,0.05,0.057)
			flask.material_override = glass
			flask.position = at+Vector3((i-2)*0.15,0.89+0.12*part,i%2*0.16)
			add_child(flask)
	for i in 3:
		var pot := at+Vector3(-0.2*i,0,-0.92-i*0.47)
		prop("props/barrel",pot,0.55,i)
		prop("nature/flower_purple",pot+Vector3.UP*0.48,0.5,i)

func _process(_delta: float) -> void:
	prompt.visible = not diving
	prompt.text = "Versunkene Kammer"
	if GameState.has_flag("village_dive_gold"):
		prompt.text += "  ·  Schatz geborgen"
	elif player.global_position.distance_to(FALLS)<3.0:
		prompt.text = GameState.action_label("interact")+"   Tauchen"

func _unhandled_input(event: InputEvent) -> void:
	if diving or GameState.has_flag("village_dive_gold") or GameState.ui_just_closed():
		return
	if not event.is_action_pressed("interact") or player.global_position.distance_to(FALLS)>=3.0:
		return
	if not player.is_physics_processing() or get_parent().round_number>0:
		return
	get_viewport().set_input_as_handled()
	diving = true
	var dive := preload("res://scripts/act1/dive.gd").new()
	dive.position.y = -160
	dive.tree_exited.connect(func(): diving = false)
	add_child(dive)
