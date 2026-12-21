extends Node3D
## Verstecktes Juwel, optional hinter einem Item-Tor (scripts/jewel_spots.gd setzt es beim
## Laden des Levels ein). Das Juwel ist ein normales scenes/pickups/jewel.tscn mit `flag`
## als pickup_flag: einmal gefunden, liegt es nie wieder da (auch nicht nach Tod oder Levelwahl).
##
## gate:
##   ""          frei, nur gut versteckt
##   "gas"       grüne Schwaden, ohne aufgesetzte Gasmaske schiebt gas_zone.gd zurück.
##               Das Gas füllt `gate_size` (Breite x Höhe x Tiefe) um den Knoten; lokales +Z
##               zeigt hinaus (dorthin wird man zurückgeschoben).
##   "dynamite"  Geröllhaufen mit rotem Kreuz (blast_wall.gd), darunter liegt das Juwel.
##   "sling"     Korb an einem Seil in `sling_height` m Höhe, ein Schlingentreffer lässt ihn
##               herunterfallen, dann liegt das Juwel am Boden.
## Ohne das passende Item sagt ein Hinweis beim Näherkommen, was fehlt.

const JEWEL := preload("res://scenes/pickups/jewel.tscn")
const BOULDERS := preload("res://scenes/props/cave_boulders.tscn")
const ITEM_FOR_GATE := {"gas": "gas_mask", "dynamite": "dynamite", "sling": "sling"}
const LOCKED_TEXT := {
	"gas": "Hinter dem Gas funkelt etwas. Ohne Gasmaske komme ich da nicht hin.",
	"dynamite": "Unter dem Geröll mit dem roten Kreuz glitzert etwas. Mit Sprengstoff käme ich heran.",
	"sling": "Da oben hängt ein Korb, und etwas darin funkelt. Mit einer Schlinge könnte ich das Seil treffen.",
}
const OPEN_TEXT := {
	"gas": "",
	"dynamite": "Ein rotes Kreuz auf dem Geröll. Hier hilft Dynamit (%s).",
	"sling": "Ein Korb am Seil. Mit der Schlinge (%s) das Seil treffen!",
}

@export var flag: String = ""
@export var gate: String = ""   ## "", "gas", "dynamite" oder "sling"
@export var gate_size := Vector3(5, 3, 6)
@export var sling_height: float = 4.5

var _jewel: Area3D
var _hint_told := false


func _ready() -> void:
	if flag == "" or GameState.has_flag(flag):
		return
	_jewel = JEWEL.instantiate() as Area3D
	_jewel.name = "Juwel"
	_jewel.set("pickup_flag", flag)
	# Hinter Schlinge und Dynamit erst greifbar, wenn das Tor offen ist (vor add_child setzen,
	# item_pickup.gd prüft es in _ready).
	if gate in ["dynamite", "sling"]:
		_jewel.set("required_flag", flag + "_frei")
	add_child(_jewel)
	match gate:
		"gas":
			_build_gas()
		"dynamite":
			_build_rubble()
		"sling":
			_build_basket()
	if gate != "":
		_build_hint_area()


# ---------- Gas ----------

func _build_gas() -> void:
	var zone := Area3D.new()
	zone.name = "Gas"
	zone.set_script(load("res://scripts/gas_zone.gd"))
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = gate_size
	shape.shape = box
	shape.position.y = gate_size.y * 0.5
	zone.add_child(shape)
	add_child(zone)
	_gas_cloud(Vector3(gate_size.x * 0.5, 1.0, gate_size.z * 0.5))
	var light := OmniLight3D.new()
	light.light_color = Color(0.55, 1.0, 0.45)
	light.light_energy = 0.8
	light.omni_range = maxf(gate_size.x, gate_size.z)
	light.position.y = 2.0
	add_child(light)


func _gas_cloud(extents: Vector3) -> void:
	var particles := GPUParticles3D.new()
	particles.name = "Schwaden"
	particles.position.y = 1.2
	particles.amount = clampi(int(extents.x * extents.z * 6.0), 24, 140)
	particles.lifetime = 6.0
	particles.preprocess = 6.0
	particles.visibility_aabb = AABB(-extents - Vector3(2, 2, 2), (extents + Vector3(2, 2, 2)) * 2.0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.initial_velocity_min = 0.05
	pm.initial_velocity_max = 0.25
	pm.gravity = Vector3(0, 0.02, 0)
	pm.scale_min = 1.6
	pm.scale_max = 3.0
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.0))
	curve.add_point(Vector2(0.25, 1.0))
	curve.add_point(Vector2(0.75, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	var alpha := CurveTexture.new()
	alpha.curve = curve
	pm.alpha_curve = alpha
	particles.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(1.6, 1.6)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(0.45, 0.85, 0.25, 0.3)
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	var puff := GradientTexture2D.new()
	puff.gradient = grad
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(1.0, 0.5)
	puff.width = 64
	puff.height = 64
	m.albedo_texture = puff
	m.disable_receive_shadows = true
	quad.material = m
	particles.draw_pass_1 = quad
	add_child(particles)


# ---------- Geröll (Dynamit) ----------

func _build_rubble() -> void:
	var blast_flag := flag + "_frei"
	var body := StaticBody3D.new()
	body.name = "Geroellhaufen"
	body.set_script(load("res://scripts/blast_wall.gd"))
	body.set("flag_name", blast_flag)
	body.set("half_depth", 1.0)
	body.set("aim_height", 0.9)
	body.set_meta("footstep_surface", "stone")
	var shape := CollisionShape3D.new()
	shape.name = "Form"
	var cyl := CylinderShape3D.new()
	cyl.radius = 1.3
	cyl.height = 1.8
	shape.shape = cyl
	shape.position.y = 0.9
	body.add_child(shape)
	var rubble := Node3D.new()
	rubble.name = "Geroell"
	body.add_child(rubble)
	var stones := [
		[Vector3(-0.7, 0, 0.5), 30.0, 0.8], [Vector3(0.7, 0, 0.55), -50.0, 0.75], [Vector3(0.0, 0.7, 0.1), 80.0, 0.7],
		[Vector3(0.6, 0, -0.6), 120.0, 0.75], [Vector3(-0.7, 0, -0.55), 200.0, 0.7], [Vector3(0.0, 0, 0.0), 260.0, 0.85],
	]
	for i in stones.size():
		var stone := BOULDERS.instantiate() as Node3D
		stone.name = "Brocken%d" % (i + 1)
		stone.position = stones[i][0]
		stone.rotation_degrees.y = stones[i][1]
		stone.scale = Vector3.ONE * float(stones[i][2])
		rubble.add_child(stone)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.78, 0.08, 0.05)
	paint.emission_enabled = true
	paint.emission = Color(0.55, 0.04, 0.02)
	paint.emission_energy_multiplier = 0.6
	for side in [0.0, 180.0]:
		for tilt in [38.0, -38.0]:
			var bar := MeshInstance3D.new()
			var mesh := BoxMesh.new()
			mesh.size = Vector3(0.16, 1.1, 0.05)
			mesh.material = paint
			bar.mesh = mesh
			var holder := Node3D.new()
			holder.rotation_degrees.y = side
			rubble.add_child(holder)
			bar.position = Vector3(0, 1.0, 1.25)
			bar.rotation_degrees.z = tilt
			bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(bar)
	add_child(body)


# ---------- Korb am Seil (Schlinge) ----------

var _basket: Node3D
var _rope: MeshInstance3D
var _sling_hit := false


func _build_basket() -> void:
	var down_flag := flag + "_frei"
	_basket = Node3D.new()
	_basket.name = "Korb"
	_basket.position.y = sling_height
	add_child(_basket)
	var wicker := StandardMaterial3D.new()
	wicker.albedo_color = Color(0.55, 0.38, 0.2)
	wicker.roughness = 0.95
	var body := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.42
	cyl.bottom_radius = 0.3
	cyl.height = 0.5
	cyl.material = wicker
	body.mesh = cyl
	_basket.add_child(body)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1, 0.2, 0.25)
	glow.light_energy = 1.2
	glow.omni_range = 2.0
	glow.position.y = 0.4
	_basket.add_child(glow)
	var gem := (load("res://assets/level3/jewel_t2.glb") as PackedScene).instantiate() as Node3D
	gem.scale = Vector3.ONE * 0.4
	gem.position.y = 0.2
	_basket.add_child(gem)
	# Seil bis in die Baumkrone bzw. 6 m höher
	_rope = MeshInstance3D.new()
	var rope_mesh := CylinderMesh.new()
	rope_mesh.top_radius = 0.03
	rope_mesh.bottom_radius = 0.03
	rope_mesh.height = 6.0
	var rope_mat := StandardMaterial3D.new()
	rope_mat.albedo_color = Color(0.7, 0.6, 0.4)
	rope_mesh.material = rope_mat
	_rope.mesh = rope_mesh
	_rope.position.y = sling_height + 0.25 + 3.0
	add_child(_rope)
	if GameState.has_flag(down_flag):
		# Schon heruntergeschossen (z. B. vor einem Tod): Korb liegt unten.
		_sling_hit = true
		_rope.visible = false
		_basket.position.y = 0.25
		_basket.rotation_degrees.z = 75.0
		gem.visible = false
		return
	add_to_group("sling_target")


func can_be_hit() -> bool:
	return gate == "sling" and not _sling_hit


func get_sling_point() -> Vector3:
	return global_position + Vector3.UP * (sling_height + 1.0)


func get_sling_radius() -> float:
	return 1.0


func sling_hit() -> void:
	if _sling_hit:
		return
	_sling_hit = true
	remove_from_group("sling_target")
	_rope.visible = false
	var tween := create_tween()
	tween.tween_property(_basket, "position:y", 0.25, 0.55).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(_basket, "rotation_degrees:z", 75.0, 0.2)
	tween.tween_callback(func() -> void:
		GameState.set_flag(flag + "_frei")
		(_basket.get_child(2) as Node3D).visible = false)


# ---------- Hinweis ----------

func _build_hint_area() -> void:
	var area := Area3D.new()
	area.name = "Hinweis"
	area.collision_layer = 0
	area.collision_mask = 2
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = maxf(maxf(gate_size.x, gate_size.z) * 0.5 + 3.0, 5.0) if gate == "gas" else 5.0
	shape.shape = sphere
	area.add_child(shape)
	add_child(area)
	area.body_entered.connect(_on_hint_body)


func _on_hint_body(body: Node3D) -> void:
	if _hint_told or not body.is_in_group("player") or GameState.has_flag(flag):
		return
	var item: String = ITEM_FOR_GATE.get(gate, "")
	if GameState.has_item(item):
		var text: String = OPEN_TEXT.get(gate, "")
		if text != "":
			_hint_told = true
			GameState.flash_message(text % GameState.action_label(gate), 3.5)
		return
	_hint_told = true
	GameState.flash_message(LOCKED_TEXT.get(gate, ""), 4.0)
