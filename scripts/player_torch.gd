extends Node3D
## Licht der getragenen Fackel. Das Licht folgt dem Spieler. Kein Brennstoff, sie geht nicht von
## selbst aus und wird nicht nass. Nur Fledermäuse löschen sie: Dann bleibt sie ohne Flamme und
## rauchend in der Hand, bis der Spieler sie neu anzündet. Ob sie brennt, steht in GameState (Ausrüstung wie die
## Trinkflasche: has_torch, torch_on). Taste "torch" schaltet an und aus.
## Level 4 und 5 legen einen Knoten an, Level 6 nicht.
## Eingeschaltet trägt der Spieler sie in der rechten Hand. Ausgeschaltet ist
## sie weggesteckt. Das Licht sitzt an der Flamme in der Hand.

signal lit_changed(is_on: bool)

@export var range_m: float = 16.0
@export var energy: float = 2.9
@export var light_color: Color = Color(1.0, 0.80, 0.57)
@export var height: float = 1.4
## Abfall zur Reichweite hin (OmniLight3D.omni_attenuation). Unter 1 trägt das Licht weiter
## an den Rand, sodass auch ein Gegner am Rand der Reichweite noch lesbar bleibt.
@export var attenuation: float = 0.16
@export_group("Fackel in der Hand")
@export var hand_scale: float = 0.48
## Wie weit der Griff vom Fußende des Stiels entfernt ist (Anteil der Stiellänge 1.2 m).
@export var grip_fraction: float = 0.3

## Nur lesen. Brennt die Fackel gerade (Besitz und an)?
var is_lit: bool:
	get:
		return GameState.is_torch_lit()

const HISS := preload("res://assets/music/sounds/steam_hiss.wav")
const TORCH_MODEL := preload("res://scenes/props/fackel.tscn")
## Oberkante der Flamme im Modell (Modellmeter), für die Lichtposition.
const MODEL_FLAME_Y := 1.5
const STICK_LENGTH := 1.2

var _light: OmniLight3D
## Schwaches Fülllicht an der Kamera. Die Fackel leuchtet vom Spieler aus nach vorn; Felsflächen,
## die zur Kamera, aber von der Flamme weg zeigen, waren sonst völlig schwarz und wirkten wie
## Löcher oder halb unsichtbare Wände (Level 5, Labyrinth).
var _fill: OmniLight3D
var _flame_time := 0.0
var _player: Node3D
const CARRIED := preload("res://scripts/carried_prop.gd")
var _hand: CARRIED
var _hand_model: Node3D
var _hand_flames: Array[Node3D] = []
var _snuffed := false
var _smoke: CPUParticles3D


func _ready() -> void:
	add_to_group("player_torch")
	# Nach dem Spieler und seiner Animation laufen, damit die Fackel nicht hinterherhinkt.
	process_priority = 100
	_light = OmniLight3D.new()
	_light.name = "Flame"
	_light.light_color = light_color
	_light.light_energy = energy
	_light.omni_range = range_m
	_light.omni_attenuation = attenuation
	_light.shadow_enabled = false
	_light.position.y = height
	add_child(_light)
	_light.visible = is_lit
	_fill = OmniLight3D.new()
	_fill.name = "KameraFuelllicht"
	_fill.light_color = light_color
	_fill.light_energy = 0.32
	_fill.light_specular = 0.0
	_fill.omni_range = 6.0
	_fill.omni_attenuation = 1.2
	_fill.shadow_enabled = false
	_fill.top_level = true
	add_child(_fill)
	_fill.visible = is_lit
	GameState.torch_changed.connect(_on_torch_changed)
	GameState.torch_snuffed.connect(_on_torch_snuffed)
	_follow()
	_update_hand()


## Der Knoten läuft dem Spieler nach, nicht umgekehrt. (Ein RemoteTransform3D an der
## Fackel hätte die Fackel-Transform auf den Spieler geschrieben und ihn zum Ursprung gezogen.)
func _process(delta: float) -> void:
	_follow()
	if _light.visible:
		_flame_time += delta
		# Überlagerte, weiche Schwankungen begrenzen das Flackern auf ±5 %.
		var t := _flame_time
		var flicker := 0.025 * sin(t * 9.0) + 0.016 * sin(t * 16.7) + 0.009 * sin(t * 27.3)
		_light.light_energy = energy * (1.0 + flicker)


func _on_torch_changed(lit: bool) -> void:
	_snuffed = false
	_light.visible = lit
	_fill.visible = lit
	_update_hand()
	lit_changed.emit(lit)


func _on_torch_snuffed() -> void:
	_snuffed = true
	_update_hand()
	var hiss := AudioStreamPlayer.new()
	hiss.stream = HISS
	hiss.pitch_scale = 1.5
	hiss.volume_db = -6.0
	hiss.finished.connect(hiss.queue_free)
	add_child(hiss)
	hiss.play()


## Dünner Rauchfaden über dem gelöschten Fackelkopf.
func _make_smoke() -> CPUParticles3D:
	var soft := Gradient.new()
	soft.set_color(0, Color.WHITE)
	soft.set_color(1, Color(1, 1, 1, 0))
	var round_soft := GradientTexture2D.new()
	round_soft.gradient = soft
	round_soft.width = 32
	round_soft.height = 32
	round_soft.fill = GradientTexture2D.FILL_RADIAL
	round_soft.fill_from = Vector2(0.5, 0.5)
	round_soft.fill_to = Vector2(0.5, 0.0)
	var puff := QuadMesh.new()
	puff.size = Vector2(0.22, 0.22)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_texture = round_soft
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	puff.material = mat
	var fade := Gradient.new()
	fade.set_color(0, Color(0.3, 0.29, 0.28, 0.3))
	fade.set_color(1, Color(0.2, 0.2, 0.2, 0.0))
	var smoke := CPUParticles3D.new()
	smoke.name = "Rauch"
	smoke.mesh = puff
	smoke.amount = 14
	smoke.lifetime = 1.6
	smoke.direction = Vector3.UP
	smoke.spread = 12.0
	smoke.gravity = Vector3(0, 0.25, 0)
	smoke.initial_velocity_min = 0.25
	smoke.initial_velocity_max = 0.45
	smoke.scale_amount_min = 0.7
	smoke.scale_amount_max = 1.8
	smoke.color_ramp = fade
	smoke.emitting = false
	return smoke


func _exit_tree() -> void:
	# Die Handfackel hängt am Skelett des Spielers, nicht unter diesem Knoten.
	if is_instance_valid(_hand):
		_hand.queue_free()


func _follow() -> void:
	if not is_instance_valid(_player) or not _player.is_inside_tree():
		_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player == null:
			return
		_update_hand()
	global_position = _player.global_position
	var cam := get_viewport().get_camera_3d()
	if cam:
		_fill.global_position = cam.global_position
	if is_instance_valid(_hand_model) and _hand_model.visible:
		_light.global_position = _hand_model.to_global(Vector3(0, MODEL_FLAME_Y, 0))
	elif _sling_in_hands():
		# Fackel beim Schleudern weggelegt (scripts/sling_hand.gd): Licht über dem Kopf, nicht
		# im Körper, sonst leuchtet es die Figur von innen an und sie wird schwarz.
		_light.position = Vector3(0, height + 0.9, 0)
	else:
		_light.position = Vector3(0, height, 0)


func _sling_in_hands() -> bool:
	var sling := get_node_or_null("/root/Sling")
	return sling != null and sling.get("hands_busy") == true


## Fackel in der Hand: sichtbar, solange sie ausgerüstet (eingeschaltet) ist.
func _update_hand() -> void:
	if not is_instance_valid(_hand_model):
		_build_hand()
	if not is_instance_valid(_hand_model):
		return
	_hand.show_item(GameState.has_torch and (GameState.torch_on or _snuffed))
	var lit := GameState.is_torch_lit()
	for flame in _hand_flames:
		flame.visible = lit
	_smoke.emitting = _snuffed


func _build_hand() -> void:
	if not is_instance_valid(_player):
		return
	var skeletons := _player.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return
	var skeleton := skeletons[0] as Skeleton3D
	if skeleton.find_bone("mixamorig_RightHand") < 0:
		return
	_hand = CARRIED.new()
	_hand_model = TORCH_MODEL.instantiate() as Node3D
	_hand_model.name = "Fackel"
	_hand.equip(_player, skeleton, false, _hand_model, STICK_LENGTH * grip_fraction, hand_scale)
	_smoke = _make_smoke()
	_smoke.position.y = STICK_LENGTH
	_hand_model.add_child(_smoke)
	_hand_flames.clear()
	for mesh in _hand_model.find_children("Flame*", "MeshInstance3D", true, false):
		_hand_flames.append(mesh)
