extends Node3D
## Versteckte Hinweise auf die Höhle des Schamanen (Level 6, Paul 14.12.): Wer genau hinsieht,
## soll sie finden können, ohne dass ein Schild hinzeigt.
## - Halb verwehte Fußspuren führen vom Weg (`trail_from`) zum verschütteten Durchgang mit rotem Kreuz (`trail_to`).
## - Hinter dem Geröll flackert warmes Licht (das Licht "Schimmer" der Sprengwand, `glow_light`).
## - Aus einer Ritze oben im Geröll (`smoke_at`) quillt Rauch vom Feuer dahinter, und
##   warmes Licht fällt durch die Ritzen auf den Schnee davor (`crack_light_at`).
## - Wer bei den Spuren steht, schreibt eine Notiz ins Buch (`note_id`).
## Alles wird zur Laufzeit gebaut; die Szene enthält nur diesen Knoten.

@export var trail_from := Vector3(0.6, 9.0, -63.0)
@export var trail_to := Vector3(-5.6, 9.7, -64.2)
@export var steps := 10
@export var glow_light: NodePath
## Ritze oben im Geröll; die Passwände sind zu hoch, um Rauch über der Höhle zu sehen.
@export var smoke_at := Vector3(-5.9, 12.3, -64.2)
## Warmes Licht im Spalt, fällt auf den Schnee vor der Platte.
@export var crack_light_at := Vector3(-5.7, 10.6, -64.2)
@export var note_id := "shaman_hint"
@export var note_radius := 2.5
## Optional: Mesh, das einen warm flackernden Schein bekommt (Feuer dahinter). Leer = keiner.
@export var plate_mesh: NodePath

var _warm: StandardMaterial3D
var _t := 0.0

const PRINT_COLOR := Color(0.36, 0.48, 0.66, 0.75)


func _ready() -> void:
	# erst wenn die Kollision des Levels steht: Spuren auf den Schnee legen
	await get_tree().physics_frame
	_footprints()
	_smoke()
	var light := get_node_or_null(glow_light) as Light3D
	if light and light.get_script() == null:
		light.set_script(load("res://scripts/flicker_light.gd"))
		light.set("strength", 0.45)
		light.set("speed", 7.0)
		light.set("wobble", 0.08)
		# set_script setzt _ready nicht neu in Gang, wenn der Knoten schon im Baum ist
		if light.is_inside_tree():
			light.call("_ready")
	_note_area()
	_crack_light()
	var plate := get_node_or_null(plate_mesh) as MeshInstance3D
	if plate:
		_warm = StandardMaterial3D.new()
		_warm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_warm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_warm.albedo_color = Color(0.0, 0.0, 0.0)
		plate.material_overlay = _warm


func _process(delta: float) -> void:
	if _warm == null:
		return
	# Ist die Platte zerschlagen, ist auch der Schein weg.
	if not is_instance_valid(get_node_or_null(plate_mesh)) or not (get_node(plate_mesh) as Node3D).is_visible_in_tree():
		_warm = null
		return
	_t += delta * 6.0
	var f := 0.5 + 0.3 * sin(_t) + 0.2 * sin(_t * 2.7 + 1.3)
	_warm.albedo_color = Color(1.0, 0.42, 0.12) * (0.14 + 0.16 * f)


## Abwechselnd linke und rechte Sohle, flach auf den Schnee gelegt, zum Durchgang hin dünner.
func _footprints() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = PRINT_COLOR
	mat.albedo_texture = _sole_texture()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.16, 0.32)
	quad.orientation = PlaneMesh.FACE_Y
	var dir := trail_to - trail_from
	dir.y = 0.0
	var forward := dir.normalized()
	var side := forward.cross(Vector3.UP)
	var space := get_world_3d().direct_space_state
	for i in steps:
		var k := float(i) / float(maxi(steps - 1, 1))
		var foot := trail_from.lerp(trail_to, k) + side * (0.13 if i % 2 == 0 else -0.13)
		# nur Boden (Ebene 1), nicht die Kamera-Kollision der Felsschalen
		var query := PhysicsRayQueryParameters3D.create(foot + Vector3.UP * 2.0, foot + Vector3.DOWN * 3.0, 1)
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			continue
		var print_mi := MeshInstance3D.new()
		print_mi.mesh = quad
		var own := mat.duplicate() as StandardMaterial3D
		# verweht: manche Abdrücke blasser
		own.albedo_color.a = PRINT_COLOR.a * (0.55 + 0.45 * absf(sin(float(i) * 2.7)))
		print_mi.material_override = own
		print_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(print_mi)
		var up: Vector3 = hit.normal
		var fwd := (forward - up * forward.dot(up)).normalized()
		print_mi.global_transform = Transform3D(Basis(fwd.cross(up).normalized() * -1.0, up, -fwd).orthonormalized(), (hit.position as Vector3) + up * 0.02)
		print_mi.name = "Fussspur%d" % i


## Ovale Sohle mit Absatz, weich auslaufend.
func _sole_texture() -> ImageTexture:
	var size := 32
	var img := Image.create(size, size * 2, false, Image.FORMAT_RGBA8)
	for y in size * 2:
		for x in size:
			var u := (float(x) + 0.5) / float(size) * 2.0 - 1.0
			var v := (float(y) + 0.5) / float(size * 2) * 2.0 - 1.0
			# Ballen oben (v < 0.1), Absatz unten (v > 0.35), dazwischen schmal
			var ball := Vector2(u / 0.9, (v + 0.4) / 0.6).length()
			var heel := Vector2(u / 0.7, (v - 0.62) / 0.33).length()
			var d := minf(ball, heel)
			var a := clampf((1.0 - d) * 3.0, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


func _smoke() -> void:
	var smoke := CPUParticles3D.new()
	smoke.name = "Rauch"
	smoke.amount = 34
	smoke.lifetime = 4.5
	smoke.preprocess = 4.5
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	smoke.emission_box_extents = Vector3(0.15, 0.2, 0.9)   # entlang der Ritze oben im Geröll
	smoke.direction = Vector3.UP
	smoke.spread = 8.0
	smoke.initial_velocity_min = 0.45
	smoke.initial_velocity_max = 0.75
	smoke.gravity = Vector3(0.35, 0.12, 0.0)   # zieht aus dem Riss in den Pass
	smoke.scale_amount_min = 1.0
	smoke.scale_amount_max = 1.6
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.25))
	grow.add_point(Vector2(1.0, 1.3))
	smoke.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(0.9, 0.88, 0.86, 0.0))
	fade.add_point(0.12, Color(0.78, 0.76, 0.74, 0.95))
	fade.set_color(fade.get_point_count() - 1, Color(0.92, 0.92, 0.94, 0.0))
	smoke.color_ramp = fade
	var quad := QuadMesh.new()
	quad.size = Vector2(1.1, 1.1)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _puff_texture()
	quad.material = mat
	smoke.mesh = quad
	add_child(smoke)
	smoke.global_position = smoke_at


func _crack_light() -> void:
	var light := OmniLight3D.new()
	light.name = "SpaltLicht"
	light.light_color = Color(1.0, 0.55, 0.25)
	light.light_energy = 1.4
	light.omni_range = 3.2
	light.set_script(load("res://scripts/flicker_light.gd"))
	light.set("strength", 0.4)
	light.set("speed", 8.0)
	light.set("wobble", 0.06)
	add_child(light)
	light.global_position = crack_light_at
	light.call("_ready")   # Grundlage fürs Flackern erst nach dem Platzieren


func _puff_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 64
	tex.height = 64
	return tex


func _note_area() -> void:
	if note_id == "":
		return
	var area := Area3D.new()
	area.name = "Notiz"
	area.collision_layer = 0
	area.collision_mask = 2
	area.set_script(load("res://scripts/note_trigger.gd"))
	area.set("note_id", note_id)
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = note_radius
	shape.shape = sphere
	area.add_child(shape)
	add_child(area)
	area.global_position = trail_from.lerp(trail_to, 0.35) + Vector3.UP * 1.0
