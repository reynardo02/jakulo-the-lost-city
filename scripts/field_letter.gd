extends Area3D
## Logbuchblatt des Kapitäns: ein leuchtendes Blatt am Boden (wie die Seite im Lager des
## Kapitäns in Level 4). Wer es berührt, nimmt es mit, der Text steht danach im Buch
## (GameState.NOTES[note_id], Reiter Notizen). Bereits gefundene Blätter liegen beim erneuten
## Laden des Levels nicht mehr da.
## Es gibt sie nur in Level 1 bis 5.
@export var note_id: String
## Blatt beim Start auf den Boden darunter legen (Gelände, Felsboden).
@export var snap_to_ground := true

const CAMERA_LAYER := 1 << 9   ## sichtbarer Fels in Level 4 und 5 (cave_dressing.gd)

var _page: MeshInstance3D
var _glow: OmniLight3D
var _t := 0.0


func _ready() -> void:
	if GameState.has_note(note_id):
		_remove_pickup()
		return
	_build_page()
	body_entered.connect(_collect)
	if snap_to_ground:
		_snap.call_deferred()


func _process(delta: float) -> void:
	# Das Blatt schimmert, damit man es im Halbdunkel und im Gras bemerkt.
	if _page == null:
		return
	_t += delta
	var m := _page.material_override as StandardMaterial3D
	m.emission_energy_multiplier = 0.35 + 0.2 * sin(_t * 2.2)
	if _glow:
		_glow.light_energy = 0.45 + 0.12 * sin(_t * 2.2)


func _collect(body: Node3D) -> void:
	if body.is_in_group("player") and GameState.unlock_note(note_id):
		_remove_pickup()


func _remove_pickup() -> void:
	hide()
	set_deferred("monitoring", false)
	queue_free()


func _snap() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 1.5
	var query := PhysicsRayQueryParameters3D.create(from, global_position + Vector3.DOWN * 3.0, 1 | CAMERA_LAYER)
	query.collide_with_areas = false
	var hit := space.intersect_ray(query)
	if hit.is_empty() or _page == null:
		return
	_page.global_position = (hit.position as Vector3) + Vector3.UP * 0.02


func _build_page() -> void:
	_page = MeshInstance3D.new()
	_page.name = "Logbuchblatt"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.32, 0.42)
	quad.orientation = PlaneMesh.FACE_Y
	_page.mesh = quad
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color(0.88, 0.82, 0.66)
	paper.albedo_texture = _page_texture()
	paper.emission_enabled = true
	paper.emission = Color(1.0, 0.92, 0.7)
	paper.emission_energy_multiplier = 0.35
	paper.cull_mode = BaseMaterial3D.CULL_DISABLED
	_page.material_override = paper
	_page.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_page.position = Vector3(0, 0.02, 0)
	_page.rotation.y = deg_to_rad(-14)
	add_child(_page)
	# kleiner warmer Schein, im Dunkeln der Höhlen auf ein paar Meter zu sehen
	_glow = OmniLight3D.new()
	_glow.name = "Schein"
	_glow.light_color = Color(1.0, 0.88, 0.62)
	_glow.light_energy = 0.45
	_glow.omni_range = 1.6
	_glow.shadow_enabled = false
	_glow.position = Vector3(0, 0.35, 0)
	_page.add_child(_glow)


## Papier mit Tintenzeilen und einem Wasserrand, wie aus einem Logbuch gerissen.
func _page_texture() -> ImageTexture:
	var w := 64
	var h := 88
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(note_id)
	# Kopfzeile mit Datum, dann Zeilen
	for x in range(6, 30):
		img.set_pixel(x, 6, Color(0.3, 0.22, 0.18))
	for line in range(14, h - 8, 6):
		var end := w - 6 - rng.randi_range(0, 18)
		for x in range(6, end):
			if rng.randf() < 0.78:
				img.set_pixel(x, line, Color(0.22, 0.18, 0.2))
	# vergilbter Rand
	for y in h:
		for x in w:
			var edge := mini(mini(x, w - 1 - x), mini(y, h - 1 - y))
			if edge < 3:
				var c := img.get_pixel(x, y)
				img.set_pixel(x, y, c * Color(0.85, 0.78, 0.62))
	return ImageTexture.create_from_image(img)
