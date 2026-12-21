extends "res://scripts/act1/landscape.gd"

var drift: Array[Node3D] = []
var flooded := false
var clock := 0.0
var rest := 0.0
var steps: Array[Node3D] = []
@onready var player: CharacterBody3D = $"../Player"
@onready var arm: SpringArm3D = player.get_node("CameraPivot/SpringArm3D")

func _ready() -> void:
	rng.seed = 733
	# Nur die dekorative Krone anheben. Alle Plattformen und Kollisionen bleiben am Stamm.
	$"../Teil2_Baum/Krone".scale.y = 1.72
	for mangrove in $"../Teil1_Sumpf".get_children():
		if mangrove.name.begins_with("Mangrove"):
			mangrove.get_node("Model").hide()
			var at: Vector3 = mangrove.position
			prop("nature/tree_medium",at,rng.randf_range(6.7,9.3),at.z)
			prop("nature/roots",at+Vector3.UP*0.7,1.8,at.x)
	for side in [-1,1]:
		for i in 12:
			var at := Vector3(side*rng.randf_range(23,38),-2.2,8-i*9)
			prop("nature/jungle_boulder",at,3.0+i%3,at.z)
			prop("nature/tree_large",at+Vector3.UP,10.0+i%5,i)
			prop("deco/driftwood",Vector3(side*15,-0.56,at.z),0.84,at.z)
	for i in 13:
		steps.append(get_node("../Teil2_Baum/S%d"%(i+1)))
	if has_node("../Rueckkehr"):
		_camp()
	else:
		for i in 7:
			var branch := prop("deco/driftwood",Vector3.ZERO,0.42,i)
			branch.hide()
			drift.append(branch)

func _camp() -> void:
	for side in [-1,1]:
		prop("props/crate",Vector3(8*side,0,-109),0.78,side)
		prop("props/barrel",Vector3(9*side,0,-110),1.2,side)
		var broken := prop("level3/platform_v2", Vector3(8*side,0,-112),0.38,side)
		broken.rotate_z(side*0.36)
		for i in 3:
			var dart := preload("res://assets/traps/dart.glb").instantiate() as Node3D
			dart.position = Vector3(side*(7.8+0.14*i),0.36+0.12*i,-108.55)
			dart.scale *= 0.42
			dart.rotation = Vector3(0.12*i,-PI/2,0)
			add_child(dart)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		rest = 2.0

func _process(delta: float) -> void:
	if not drift.is_empty():
		_flood(delta)
	# Nur die Neigung unterstützen. Manuelle Kamera und Laufrichtung haben Vorrang.
	rest -= delta
	if Input.get_vector("camera_left","camera_right","camera_up","camera_down").length()>0.1:
		rest = 2.0
	if rest>0 or not player.is_physics_processing() or not player.is_on_floor():
		return
	var cam := get_viewport().get_camera_3d()
	if not cam or cam.get_parent()!=arm:
		return
	for i in steps.size()-1:
		var d := player.global_position-steps[i].global_position
		if absf(d.y)>0.6 or Vector2(d.x,d.z).length()>1.55:
			continue
		var next := steps[i+1].global_position
		if cam.is_position_behind(next):
			return
		var screen := cam.unproject_position(next)
		var offset := screen.y/get_viewport().get_visible_rect().size.y-0.44
		arm.rotation.x = clampf(arm.rotation.x-clampf(offset,-0.25,0.25)*delta,-0.58,0.05)
		return

func _flood(delta: float) -> void:
	var flowing: bool = $"../Lichtung/SchleusenWasser".is_visible_in_tree()
	if flowing != flooded:
		flooded = flowing
		for branch in drift:
			branch.visible = flowing
		if flowing:
			sound(Vector3(0,6,-109),preload("res://assets/music/sounds/bird_screech.wav"))
			_flock()
	if flowing:
		clock += delta
		for i in drift.size():
			drift[i].position = Vector3(16-fposmod(i*5+clock*2.7,32),$"../Wasser".global_position.y-0.13+0.06*sin(clock*2+i),-107-i*1.7)
			drift[i].rotation.y += delta*0.23

func _flock() -> void:
	for i in 9:
		var bird := Node3D.new()
		add_child(bird)
		bird.position = Vector3(13-i*0.61,4+0.2*i,-108+i%4)
		for side in [-1,1]:
			var wing := MeshInstance3D.new()
			var mesh := PrismMesh.new()
			mesh.size = Vector3(0.52,0.055,0.25)
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color("293137")
			mesh.material = mat
			wing.mesh = mesh
			bird.add_child(wing)
			wing.position.x = side*0.22
			var beat := wing.create_tween().set_loops()
			beat.tween_property(wing,"rotation:z",0.7*side,0.16)
			beat.tween_property(wing,"rotation:z",-0.6*side,0.16)
		var flight := bird.create_tween()
		flight.tween_property(bird,"position",bird.position+Vector3(-15,25,-20),4.8+i*0.17)
		flight.tween_callback(bird.queue_free)
