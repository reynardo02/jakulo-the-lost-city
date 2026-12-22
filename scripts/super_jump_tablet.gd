extends Area3D
## Steintafel am Ende der Schwefelklamm: Wer sie zum ersten Mal erreicht, lernt den Supersprung
## (GameState.SUPER_JUMP_ITEM, bleibt auch nach einem Game Over). Die goldenen Adern leuchten auf
## und ein Schwarm goldener Funken steigt am Spieler auf.

@export var light_path: NodePath = ^"../TafelLicht"
@export var message := "Die goldenen Adern der Tafel leuchten auf. Supersprung gelernt!\nSchleichen (%s) und springen: so hoch wie ein Jaguar."


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player") or GameState.has_item(GameState.SUPER_JUMP_ITEM):
		return
	GameState.grant_purchase(GameState.SUPER_JUMP_ITEM)
	GameState.unlock_note("super_jump")
	GameState.flash_event(message % GameState.action_label("crouch"), 6.0)
	_glow()
	_sparks(body)


func _glow() -> void:
	var light := get_node_or_null(light_path) as Light3D
	if light == null:
		return
	var base := light.light_energy
	var color := light.light_color
	var tween := create_tween()
	tween.tween_property(light, "light_color", Color(1.0, 0.75, 0.25), 0.3)
	tween.parallel().tween_property(light, "light_energy", base * 5.0, 0.3)
	tween.tween_property(light, "light_energy", base, 2.5)
	tween.parallel().tween_property(light, "light_color", color, 2.5)


func _sparks(body: Node3D) -> void:
	var p := CPUParticles3D.new()
	p.name = "Goldfunken"
	p.one_shot = true
	p.amount = 60
	p.lifetime = 2.0
	p.explosiveness = 0.3
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.6
	p.direction = Vector3.UP
	p.spread = 25.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.5
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.03
	p.scale_amount_max = 0.07
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 6
	mesh.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.8, 0.3)
	mesh.material = mat
	p.mesh = mesh
	body.add_child(p)
	p.position = Vector3(0, 0.9, 0)
	p.emitting = true
	p.finished.connect(p.queue_free)
