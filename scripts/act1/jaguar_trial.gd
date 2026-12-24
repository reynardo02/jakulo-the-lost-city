extends "res://scripts/act1/landscape.gd"

signal finished(won: bool)

const MARKS := [
	Vector3(0, 0, -18), Vector3(-3, 0, -48), Vector3(3, 0, -78),
	Vector3(-2, 0, -108), Vector3(2, 0, -138)
]
const LOGS := [9, 39, 68, 98, 129]
# Eine Welle pro freigelegtem Abschnitt, mit wechselnden Lücken.
const LANES := [[0], [-3, 0], [0, 3], [-3, 0, 3]]
const RADIUS := 1.18
const EXIT := 148
var broken := 0
var stones: Array[Node3D] = []
var rocks: Array[Node3D] = []
var wave_started := false
var portal: Node3D
var remaining := 0.0
var tutorial_left := 0.0
@onready var cat: CharacterBody3D = $Jaguar
@onready var camera: Camera3D = $Camera
const PageNote := preload("res://scripts/page_note.gd")
var hint := PageNote.new(21)


class Meadow extends "res://scripts/grass_field.gd":
	func _extra_surfaces() -> Array[Transform3D]:
		var tiles: Array[Transform3D] = []
		for x in [-4, 0, 4]:
			for z in range(-150, 7, 4):
				tiles.append(get_parent().global_transform.translated_local(Vector3(x, 0, z)))
		return tiles


func _ready() -> void:
	GameState.get_node("HUD").hide()
	var stack := PageNote.bottom_stack(38)
	$Overlay.add_child(stack)
	stack.add_child(hint)
	if GameState.first_hint("jaguar_controls"):
		tutorial_left = 6.0
	rng.seed = 934
	_jungle()
	for z in LOGS:
		_log(Vector3(0, 0, -z), 12.5)
	_log(Vector3(-4.6, 0, -87), 3.2)
	_log(Vector3(3.8, 0, -117), 4.5)
	for at in MARKS:
		_target(at)
	portal = preload("res://scenes/ruins/magic_portal.tscn").instantiate()
	portal.set_script(preload("res://scripts/act1/jaguar_gate.gd"))
	portal.traveler = cat
	portal.rock_half_width = 6.0
	portal.position = Vector3.FORWARD * EXIT
	portal.get_node("PortalArea").collision_mask = cat.collision_layer
	add_child(portal)
	portal.crossed.connect(func(): finished.emit(true), CONNECT_ONE_SHOT)
	$Jaguar.claw.connect(_claw)
	_respawn()
	camera.make_current()


func _exit_tree() -> void:
	var hud := GameState.get_node_or_null("HUD")
	if hud:
		hud.show()


func _solid(at: Vector3, size: Vector3, parent: Node3D = self) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)
	return body


func _jungle() -> void:
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(48, 180)
	plane.material = preload("res://assets/terrain/materials/grass_ground.tres")
	floor_mesh.mesh = plane
	floor_mesh.position.z = -72
	add_child(floor_mesh)
	_solid(Vector3(0, -0.5, -72), Vector3(16, 1, 180))
	_solid(Vector3(0, 3, 4), Vector3(14, 8, 1))
	_solid(Vector3(0, 3, -150), Vector3(14, 8, 1))
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-48, 25, 0)
	fill.light_color = Color("fff3d4")
	fill.light_energy = 0.62
	add_child(fill)
	var meadow := Meadow.new()
	meadow.blades_per_m2 = 22
	meadow.blade_height = Vector2(0.09, 0.25)
	meadow.color_variation = 0.45
	add_child(meadow)
	for side in [-1, 1]:
		_solid(Vector3(side * 6.5, 3, -72), Vector3(1, 8, 160))
		for i in 41:
			var at := Vector3(side * rng.randf_range(7.6, 9.5), -0.12, 6 - i*4)
			var tree := "nature/jungle/giant_tree" if i % 3 else "nature/palm"
			prop(tree, at, rng.randf_range(9, 16), rng.randf()*TAU)
			prop("nature/jungle/bamboo_cluster", at + Vector3(side*3, 0, 2), rng.randf_range(6, 11), i)
			if i % 2 == 0:
				prop("nature/jungle/giant_tree", at + Vector3(side*7, 0, -2), rng.randf_range(14, 23), i)
			if i % 4 == 0:
				prop("ruins/ruin_pillar_broken", Vector3(side*6.6, 0, at.z), rng.randf_range(2, 4), i)
			else:
				prop("nature/jungle_boulder", Vector3(side*7.5, -0.4, at.z), rng.randf_range(1.6, 3.2), i)
			for j in 3:
				tuft(Vector3(side*rng.randf_range(6.0, 6.8), -0.1, at.z-j*1.35), rng.randf_range(1, 2.2))


func _fitted(asset: String, parent: Node3D, center: Vector3, size: Vector3) -> Node3D:
	var model := prop(asset, Vector3.ZERO, 1, 0, parent)
	var box: AABB = bounds[asset]
	if box.size.z > box.size.x:
		model.rotation.y = PI/2
		size = Vector3(size.z, size.y, size.x)
	model.scale = size / box.size
	model.position = center - model.basis * box.get_center()
	return model


func _log(at: Vector3, width: float) -> void:
	var body := _solid(at + Vector3.UP*0.49, Vector3(width, 0.98, 0.86))
	_fitted("obstacle/fallen_jungle_log", body, Vector3(0, 0.15, 0), Vector3(width, 1.55, 1.4))


func _target(at: Vector3) -> void:
	var stone := Node3D.new()
	stone.position = at
	add_child(stone)
	stones.append(stone)
	var wall := _solid(Vector3(-at.x, 1.8, -2.4), Vector3(12, 4, 2), stone)
	wall.name = "Wall"
	for x in [-5, -2.5, 0, 2.5, 5]:
		var height := rng.randf_range(3.8, 4.7)
		_fitted("nature/jungle_boulder", wall, Vector3(x, height/2-2, 0), Vector3(3.7, height, 2.9))
	prop("ruins/ruin_pedestal", Vector3.ZERO, 0.6, 0, stone)
	var jewel := prop("level3/jewel_v2", Vector3.UP*0.68, 1.05, 0, stone)
	jewel.name = "Crystal"
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("ffc253")
	gold.emission_enabled = true
	gold.emission = Color("ff870b")
	gold.emission_energy_multiplier = 1.6
	for mesh: MeshInstance3D in jewel.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = gold
	light(at+Vector3.UP, Color("ffac39"), 4.5, 5.0).reparent(stone)


func _clear_rocks() -> void:
	for rock in rocks:
		rock.queue_free()
	rocks.clear()


func _roll(delta: float) -> void:
	if broken == 0 or broken == MARKS.size():
		return
	var start: float = MARKS[broken-1].z
	if not wave_started and cat.position.z < start - 3:
		wave_started = true
		sound(cat.position, preload("res://assets/music/sounds/rumble.wav"))
		for lane in LANES[broken-1]:
			var rock := Node3D.new()
			rock.position = Vector3(lane, RADIUS, start - 18)
			add_child(rock)
			_fitted("nature/jungle_boulder", rock, Vector3.ZERO, Vector3.ONE*RADIUS*2)
			rocks.append(rock)
	var capsule := cat.get_node("Body") as CollisionShape3D
	var shape := capsule.shape as CapsuleShape3D
	var half := shape.height/2 - shape.radius
	for rock in rocks:
		var step := (6.0 + broken) * delta
		rock.position.z += step
		rock.rotate_x(step / RADIUS)
		var offset := rock.position - cat.position - capsule.position
		offset.y -= clampf(offset.y, -half, half)
		if offset.length_squared() < (RADIUS + shape.radius)**2:
			sound(cat.position, preload("res://assets/music/sounds/stone_hit.wav"))
			_respawn()
			if GameState.first_hint("jaguar_rocks"):
				remaining = 1.6
			return
	if not rocks.is_empty() and rocks[0].position.z > 6:
		_clear_rocks()


func _claw() -> void:
	sound(cat.position, preload("res://assets/music/sounds/jaguar_growl.wav"), -18.0, -9.0)
	if broken >= MARKS.size():
		return
	var stone := stones[broken]
	if cat.position.distance_to(stone.position) > 2.3:
		return
	sound(stone.position, preload("res://assets/music/sounds/stone_hit.wav"))
	_clear_rocks()
	wave_started = false
	broken += 1
	remaining = 0
	stone.get_node("Wall").collision_layer = 0
	stone.get_node("Crystal").hide()
	_shatter(stone.position + Vector3.UP*1.1)
	var sink := stone.create_tween()
	sink.tween_property(stone, "position:y", -5.0, 0.42).set_trans(Tween.TRANS_QUAD)
	sink.tween_callback(stone.queue_free)
	if broken == MARKS.size():
		portal.set_open(true)
	for i in 3:
		var cut := MeshInstance3D.new()
		var blade := BoxMesh.new()
		blade.size = Vector3(0.045, 1.6, 0.045)
		var gold := StandardMaterial3D.new()
		gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gold.albedo_color = Color(3, 1.5, 0.32)
		blade.material = gold
		cut.mesh = blade
		cut.position = stone.position + Vector3((i-1)*0.23,1.1,0.3)
		cut.rotation.z = -0.5
		add_child(cut)
		var tween := cut.create_tween()
		tween.tween_property(cut,"scale",Vector3.ONE*0.01,0.38)
		tween.tween_callback(cut.queue_free)


func _shatter(at: Vector3) -> void:
	var shards := CPUParticles3D.new()
	var chip := PrismMesh.new()
	chip.size = Vector3(0.13, 0.26, 0.1)
	var gold := StandardMaterial3D.new()
	gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gold.albedo_color = Color(3, 1.4, 0.15)
	chip.material = gold
	shards.mesh = chip
	shards.position = at
	shards.amount = 22
	shards.one_shot = true
	shards.explosiveness = 1.0
	shards.lifetime = 0.56
	shards.direction = Vector3.UP
	shards.spread = 85
	shards.initial_velocity_min = 2.0
	shards.initial_velocity_max = 5.0
	shards.angular_velocity_max = 540
	shards.gravity = Vector3.DOWN*12
	shards.finished.connect(shards.queue_free)
	add_child(shards)
	shards.restart()


func _respawn() -> void:
	_clear_rocks()
	wave_started = false
	cat.position = Vector3.ZERO if broken == 0 else MARKS[broken-1]
	cat.velocity = Vector3.ZERO
	camera.position = cat.position + Vector3(0, 3.3, 5.3)
	camera.look_at(cat.global_position + Vector3.FORWARD*4.5)


func _physics_process(delta: float) -> void:
	_roll(delta)
	var follow := Vector3(cat.position.x*0.83, 3.3 + cat.position.y*0.32, cat.position.z+5.3)
	camera.position = camera.position.lerp(follow, 1.0-exp(-10*delta))
	var objective := "Kristalle   %d / %d" % [broken, MARKS.size()]
	if tutorial_left > 0:
		objective = "Zerschlage die goldenen Kristalle   ·   %d / %d" % [broken, MARKS.size()]
	if broken == MARKS.size():
		objective = "Laufe durchs Portal und hol dir deine Belohnung!"
	elif cat.position.distance_to(stones[broken].position) <= 2.3:
		objective = "%s   Kristall zerschlagen" % GameState.action_label("kick")
	elif remaining > 0:
		objective = "Getroffen! Weiche den Felsen seitlich aus."
	remaining -= delta
	hint.text = objective
	if tutorial_left > 0:
		tutorial_left -= delta
		hint.text += "\n%s: Springen   ·   %s: Krallenhieb   ·   %s: Abbrechen" % [
			GameState.action_label("jump"), GameState.action_label("kick"), GameState.action_label("dodge")]

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("dodge"):
		get_viewport().set_input_as_handled()
		finished.emit(false)
