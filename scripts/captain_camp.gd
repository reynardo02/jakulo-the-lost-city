extends Node3D
## Level 4, Spuren des Kapitäns (Plan Akt 2): Er ist vor dem Spieler durch die Höhlen gegangen.
## Ein verlassenes Lager mit noch glimmender Feuerstelle, Schlafrolle und Kiste, eine Seite aus
## seinem Logbuch (Notiz `note_id`) und frische Stiefelabdrücke, die zum Ausgang der Halle führen.
## Alles wird zur Laufzeit relativ zu diesem Knoten gebaut; zum Verschieben den Knoten bewegen.

@export var note_id := "captain_log"
@export var note_radius := 1.8
## Stiefelspur in lokalen Koordinaten dieses Knotens: vom Lager weg zum Ausgang der Halle.
@export var trail: PackedVector3Array = PackedVector3Array([
	Vector3(1.0, 0, -0.9), Vector3(2.6, 0, -2.8), Vector3(4.3, 0, -5.4), Vector3(5.0, 0, -7.6),
])
@export var step_length := 0.62

const CAMERA_LAYER := 1 << 9   ## wie cave_dressing.gd
const FIRE := "res://assets/deco/campfire.glb"
const CRATE := "res://assets/props/crate.glb"
const PRINT_COLOR := Color(0.03, 0.02, 0.012, 0.9)

var _page: MeshInstance3D
var _t := 0.0


func _ready() -> void:
	_fire()
	_bedroll()
	_crate()
	_page_and_note()
	# erst wenn die Kollision des Levels steht: Abdrücke auf den Boden legen
	await get_tree().physics_frame
	await get_tree().physics_frame
	_footprints()


func _process(delta: float) -> void:
	# Die Seite schimmert leicht, damit man sie im Halbdunkel bemerkt.
	if _page == null:
		return
	_t += delta
	var m := _page.material_override as StandardMaterial3D
	m.emission_energy_multiplier = 0.25 + 0.15 * sin(_t * 2.2)


func _fire() -> void:
	if ResourceLoader.exists(FIRE):
		var fire := (load(FIRE) as PackedScene).instantiate() as Node3D
		fire.name = "Feuerstelle"
		fire.scale = Vector3.ONE * 0.75
		add_child(fire)
		# ausgegangen: keine Flammen, Holz verkohlt
		for mi in fire.find_children("Flame*", "MeshInstance3D", true, false):
			(mi as Node3D).visible = false
		var charred := StandardMaterial3D.new()
		charred.albedo_color = Color(0.07, 0.06, 0.05)
		charred.roughness = 1.0
		for mi in fire.find_children("wood*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = charred
	# Glut statt Flammen: das Feuer ist gerade erst ausgegangen.
	var glow := MeshInstance3D.new()
	glow.name = "Glut"
	var disc := CylinderMesh.new()
	disc.top_radius = 0.2
	disc.bottom_radius = 0.24
	disc.height = 0.04
	glow.mesh = disc
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.15, 0.05, 0.02)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.3, 0.05)
	mat.emission_energy_multiplier = 0.9
	glow.material_override = mat
	glow.position = Vector3(0, 0.05, 0)
	add_child(glow)
	var light := OmniLight3D.new()
	light.name = "GlutLicht"
	light.light_color = Color(1.0, 0.42, 0.15)
	light.light_energy = 0.9
	light.omni_range = 3.5
	light.position = Vector3(0, 0.35, 0)
	light.set_script(load("res://scripts/flicker_light.gd"))
	light.set("strength", 0.25)
	light.set("speed", 3.0)
	light.set("wobble", 0.02)
	add_child(light)
	# dünner Rauch aus der Asche
	var smoke := CPUParticles3D.new()
	smoke.name = "Rauch"
	smoke.amount = 8
	smoke.lifetime = 3.5
	smoke.preprocess = 3.5
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	smoke.emission_sphere_radius = 0.15
	smoke.direction = Vector3.UP
	smoke.spread = 6.0
	smoke.initial_velocity_min = 0.3
	smoke.initial_velocity_max = 0.5
	smoke.gravity = Vector3(0.05, 0.05, 0.0)
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.3))
	grow.add_point(Vector2(1.0, 1.4))
	smoke.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(0.5, 0.48, 0.46, 0.16))
	fade.set_color(1, Color(0.55, 0.52, 0.5, 0.0))
	smoke.color_ramp = fade
	var puff := QuadMesh.new()
	puff.size = Vector2(0.28, 0.28)
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	pm.vertex_color_use_as_albedo = true
	pm.albedo_texture = _soft_dot()
	puff.material = pm
	smoke.mesh = puff
	smoke.position = Vector3(0, 0.15, 0)
	add_child(smoke)


func _bedroll() -> void:
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.32, 0.26, 0.18)
	cloth.roughness = 0.95
	# ausgebreitete Decke, zerwühlt (leicht schräg), mit gerollter Kopfrolle
	var blanket := MeshInstance3D.new()
	blanket.name = "Decke"
	var box := BoxMesh.new()
	box.size = Vector3(0.8, 0.05, 1.8)
	blanket.mesh = box
	blanket.material_override = cloth
	blanket.position = Vector3(-1.8, 0.03, 0.3)
	blanket.rotation.y = deg_to_rad(12)
	add_child(blanket)
	var roll := MeshInstance3D.new()
	roll.name = "Kopfrolle"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.13
	cyl.bottom_radius = 0.13
	cyl.height = 0.75
	roll.mesh = cyl
	var dark := cloth.duplicate() as StandardMaterial3D
	dark.albedo_color = Color(0.22, 0.2, 0.17)
	roll.material_override = dark
	roll.position = Vector3(-1.95, 0.13, -0.55)
	roll.rotation = Vector3(0, deg_to_rad(12), PI / 2.0)
	add_child(roll)


func _crate() -> void:
	if not ResourceLoader.exists(CRATE):
		return
	var crate := (load(CRATE) as PackedScene).instantiate() as Node3D
	crate.name = "Kiste"
	crate.scale = Vector3.ONE * 0.7
	crate.position = Vector3(-2.2, 0, -1.5)
	crate.rotation.y = deg_to_rad(25)
	add_child(crate)


func _page_and_note() -> void:
	_page = MeshInstance3D.new()
	_page.name = "Logbuchseite"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.3, 0.4)
	quad.orientation = PlaneMesh.FACE_Y
	_page.mesh = quad
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color(0.86, 0.8, 0.64)
	paper.albedo_texture = _page_texture()
	paper.emission_enabled = true
	paper.emission = Color(1.0, 0.92, 0.7)
	paper.emission_energy_multiplier = 0.3
	_page.material_override = paper
	_page.position = Vector3(0.85, 0.02, 0.55)
	_page.rotation.y = deg_to_rad(-20)
	add_child(_page)
	var area := Area3D.new()
	area.name = "NotizLogbuch"
	area.collision_layer = 0
	area.collision_mask = 2
	area.set_script(load("res://scripts/note_trigger.gd"))
	area.set("note_id", note_id)
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = note_radius
	shape.shape = sphere
	area.add_child(shape)
	area.position = _page.position + Vector3(0, 0.8, 0)
	add_child(area)


## Abwechselnd linke und rechte Sohle entlang `trail`, auf den Boden gelegt.
func _footprints() -> void:
	if trail.size() < 2:
		return
	# feuchter Lehm von der Quelle: dunkel und glänzend, damit die Fackel sie aufblitzen lässt
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = PRINT_COLOR
	mat.albedo_texture = _sole_texture()
	mat.roughness = 0.2
	mat.metallic_specular = 0.8
	var quad := QuadMesh.new()
	quad.size = Vector2(0.17, 0.34)
	quad.orientation = PlaneMesh.FACE_Y
	var space := get_world_3d().direct_space_state
	var i := 0
	for seg in trail.size() - 1:
		var a := global_transform * trail[seg]
		var b := global_transform * trail[seg + 1]
		var flat := b - a
		flat.y = 0.0
		var forward := flat.normalized()
		var side := forward.cross(Vector3.UP)
		var count := maxi(int(flat.length() / step_length), 1)
		for s in count:
			var foot := a.lerp(b, float(s) / float(count)) + side * (0.12 if i % 2 == 0 else -0.12)
			i += 1
			# Boden (Ebene 1) und sichtbarer Fels (Kamera-Ebene der Felsschalen, cave_dressing.gd):
			# Der Felsboden liegt teils über dem Kasten, auf dem man läuft; dort kommt der Abdruck hin.
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(foot + Vector3.UP * 1.0, foot + Vector3.DOWN * 2.0, 1 | CAMERA_LAYER))
			if hit.is_empty():
				continue
			var mi := MeshInstance3D.new()
			mi.name = "Stiefelabdruck%d" % i
			mi.mesh = quad
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			var up: Vector3 = hit.normal
			var fwd := (forward - up * forward.dot(up)).normalized()
			mi.global_transform = Transform3D(Basis(fwd.cross(up).normalized() * -1.0, up, -fwd).orthonormalized(), (hit.position as Vector3) + up * 0.015)


## Stiefelsohle: breiter Ballen, deutlicher Absatz, Querrillen im Profil.
func _sole_texture() -> ImageTexture:
	var w := 32
	var img := Image.create(w, w * 2, false, Image.FORMAT_RGBA8)
	for y in w * 2:
		for x in w:
			var u := (float(x) + 0.5) / float(w) * 2.0 - 1.0
			var v := (float(y) + 0.5) / float(w * 2) * 2.0 - 1.0
			var ball := Vector2(u / 0.92, (v + 0.38) / 0.62).length()
			var heel := Vector2(u / 0.78, (v - 0.64) / 0.3).length()
			var a := clampf((1.0 - minf(ball, heel)) * 4.0, 0.0, 1.0)
			if int(y / 4) % 2 == 0:
				a *= 0.6   # Profilrillen
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


## Papier mit ein paar Tintenzeilen.
func _page_texture() -> ImageTexture:
	var w := 64
	var h := 88
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for line in range(10, h - 8, 7):
		var end := w - 6 - rng.randi_range(0, 18)
		for x in range(6, end):
			if rng.randf() < 0.8:
				img.set_pixel(x, line, Color(0.25, 0.2, 0.18))
	return ImageTexture.create_from_image(img)


func _soft_dot() -> ImageTexture:
	var s := 32
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var d := Vector2(x - s / 2.0 + 0.5, y - s / 2.0 + 0.5).length() / (s / 2.0)
			img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)
