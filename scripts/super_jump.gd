extends Node
## Supersprung (Belohnung der Schwefelklamm, GameState.SUPER_JUMP_ITEM). Hängt als Kind
## "Supersprung" am Spieler. Geduckt (Schleichen) SPRINGEN = Sprung aus der Hocke, etwa 4,3 m hoch
## statt 1,3 m. Läuft man dabei, gibt es nur wenig Schwung nach vorne, damit man auf einem Vorsprung
## direkt über sich landet. player.gd fragt can_jump() und ruft launch() beim Absprung.

## Absprunggeschwindigkeit nach oben: v² / 2g = 9,2² / 19,6 ≈ 4,3 m Scheitelhöhe.
const VELOCITY := 9.2
## Schwung nach vorne (m/s), dazu kommt die normale Luftsteuerung.
const FORWARD := 2.4
const BURST_COLOR := Color(1.0, 0.78, 0.3)

var _sound: AudioStreamPlayer3D


func _ready() -> void:
	_sound = AudioStreamPlayer3D.new()
	_sound.stream = preload("res://assets/music/sounds/land_earth.wav")
	_sound.pitch_scale = 0.65
	_sound.volume_db = -4.0
	add_child(_sound)


func can_jump() -> bool:
	return GameState.has_item(GameState.SUPER_JUMP_ITEM)


## Absprung: setzt die Geschwindigkeit des Spielers und zeigt goldenen Staub am Boden.
func launch(player: CharacterBody3D, direction: Vector3) -> void:
	player.velocity.y = VELOCITY
	var flat := Vector3(direction.x, 0.0, direction.z)
	player.air_momentum = flat.normalized() * FORWARD * minf(flat.length(), 1.0) if flat.length_squared() > 0.01 else Vector3.ZERO
	_sound.global_position = player.global_position
	_sound.play()
	_burst(player)


func _burst(player: Node3D) -> void:
	var world := player.get_parent()
	if world == null or not player.is_inside_tree():
		return
	var dust := CPUParticles3D.new()
	dust.name = "SupersprungStaub"
	dust.one_shot = true
	dust.explosiveness = 0.95
	dust.amount = 36
	dust.lifetime = 0.7
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	dust.emission_ring_axis = Vector3.UP
	dust.emission_ring_radius = 0.45
	dust.emission_ring_inner_radius = 0.2
	dust.emission_ring_height = 0.05
	dust.direction = Vector3(0, 1, 0)
	dust.spread = 70.0
	dust.initial_velocity_min = 1.5
	dust.initial_velocity_max = 3.2
	dust.gravity = Vector3(0, -3.0, 0)
	dust.scale_amount_min = 0.05
	dust.scale_amount_max = 0.12
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	dust.scale_amount_curve = curve
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 6
	mesh.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = BURST_COLOR
	mat.emission_enabled = true
	mat.emission = BURST_COLOR
	mesh.material = mat
	dust.mesh = mesh
	world.add_child(dust)
	dust.global_position = player.global_position + Vector3(0, 0.1, 0)
	dust.emitting = true
	dust.finished.connect(dust.queue_free)
