extends "res://scripts/act3/city_part.gd"
## Grabviertel von Jakulo (Level 8), im Osten unter den Terrassen. Stockdunkel, nur Fackel und
## Sonnenstrahlen. Halle 1: Leo lenkt das Sonnenlicht mit drei Bronzespiegeln auf das Auge der
## ersten Tür. In Halle 2 fehlt ein Spiegel; er liegt in der Gasgruft hinter der verschütteten
## Wand (Dynamit, Gasmaske). Dort kommt der Strahl aus einem Kohlebecken, das Leo mit der Fackel
## anzündet. Dahinter liegt die tiefste Gruft mit Siegel und Jaguarschrein. Zurück geht es über
## den Glyphenboden: nur Platten mit dem richtigen Zeichen tragen.

const Plaza := preload("res://scripts/act3/city_plaza.gd")
const BatSwarm := preload("res://scripts/act3/bat_swarm.gd")
const SulfurGas := preload("res://scripts/sulfur_gas.gd")
const SteamVent := preload("res://scripts/steam_vent.gd")
const HintZone := preload("res://scripts/hint_zone.gd")
const GlyphFloor := preload("res://scripts/act3/glyph_floor.gd")

const Y := -9.0
const TOP := -1.2
const DEEP := -12.0
const EYE_HIGH := 1.35
const SUN := Vector3(43, Y, -42)
const MIRRORS_1 := [[Vector3(43, Y, -42), 1], [Vector3(56, Y, -42), 4], [Vector3(48, Y, -34), 0]]
const FIRE := Vector3(69, Y, -23)
const MIRRORS_2 := [[Vector3(85, Y, -23), 2], [Vector3(77, Y, -31), 1], [Vector3(85, Y, -39), 2]]
const GAS_GREEN := Color(0.5, 1.0, 0.35)
const LOOSE_MIRROR := Vector3(47, Y, -6.6)
const SEAL := Vector3(84.0, DEEP, -63.0)
const SHRINE_POS := Vector3(89.6, DEEP, -58.0)
const DOOR := Vector3(24.6, 0, -42)
const PIT := Vector2(50.0, 62.0)      ## Glyphenboden im Gang zurück, x von bis

var beams: Node3D
var mirrors: Array[StaticBody3D] = []
var eye_door: AnimatableBody3D
var eye_door2: AnimatableBody3D
var door: AnimatableBody3D
var seal: Node3D
var guards: Array[CharacterBody3D] = []
var bowl: Node3D
var loose: Node3D
var glyphs: Node3D
var _fire: Node3D
var _dirty := 0


func build() -> void:
	_stairs()
	_hall_one()
	_gas_crypt()
	_hall_two()
	_deep_crypt()
	_way_back()
	_light_paths()


## Raum mit Mauern, Boden und Decke. `gaps` je Seite: n, s, w, e.
func _room(x0: float, x1: float, z0: float, z1: float, low: float, top: float, gaps := {}) -> void:
	_slab(x0 - 0.6, x1 + 0.6, z0 - 0.6, z1 + 0.6, low, 0.8)
	_block(Vector3(x0 - 1.2, top, z0 - 1.2), Vector3(x1 + 1.2, top + 0.7, z1 + 1.2), _rock_mat)
	_rampart(Vector2(x0 - 0.6, z0 - 0.6), Vector2(x1 + 0.6, z0 - 0.6), low, top, gaps.get("n", []))
	_rampart(Vector2(x0 - 0.6, z1 + 0.6), Vector2(x1 + 0.6, z1 + 0.6), low, top, gaps.get("s", []))
	_rampart(Vector2(x0 - 0.6, z0), Vector2(x0 - 0.6, z1), low, top, gaps.get("w", []))
	_rampart(Vector2(x1 + 0.6, z0), Vector2(x1 + 0.6, z1), low, top, gaps.get("e", []))


func _stairs() -> void:
	_steps(Vector3(24, 0, -34), Vector3(37.6, Y, -34), 4.0, 2.4)
	for z in [-36.6, -31.4]:
		_block(Vector3(24.6, Y - 1, z - 0.6), Vector3(37.4, 4.9, z + 0.6), _wall_mat)
	_block(Vector3(25.2, 4.4, -37.2), Vector3(31.0, 5.0, -30.8), _wall_mat)
	_block(Vector3(30.4, -0.2, -36.0), Vector3(31.0, 4.4, -32.0), _wall_mat)
	_block(Vector3(30.4, -0.4, -37.2), Vector3(37.4, 0.2, -30.8), _wall_mat)
	_lantern(Vector3(29.0, -0.4, -35.95), 0.0)


# ---------- Halle 1 ----------

func _hall_one() -> void:
	_room(38, 62, -46, -22, Y, TOP, {"w": [[-36.0, -32.0, Y + 4.4]], "e": [[-35.6, -32.4, Y + 4.2]], "s": [[48.0, 52.0, Y + 3.8]]})
	for p: Vector3 in [Vector3(47.5, Y, -38.5), Vector3(52, Y, -29.0), Vector3(42, Y, -26), Vector3(57.5, Y, -36.4)]:
		_pillar(p)
		_solid(p + Vector3.UP * 3.5, Vector3(1.5, 7, 1.5))
	for p: Array in [[Vector3(45, Y, -25.5), 0.0], [Vector3(57, Y, -25.4), 0.0], [Vector3(59.4, Y, -39.6), PI / 2]]:
		_tomb(p[0], p[1])
	# Loch in der Decke: hier fällt die Sonne auf den ersten Spiegel
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.42
	shaft.bottom_radius = 0.42
	shaft.height = -Y + TOP - EYE_HIGH
	shaft.cap_top = false
	shaft.cap_bottom = false
	var glow := ShaderMaterial.new()
	var code := Shader.new()
	code.code = SunBeam.SHADER_CODE
	glow.shader = code
	glow.set_shader_parameter("tint", Color(0.55, 0.42, 0.2))
	_mesh_part(self, shaft, SUN + Vector3.UP * (EYE_HIGH + shaft.height / 2), glow).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hole := CylinderMesh.new()
	hole.top_radius = 0.6
	hole.bottom_radius = 0.6
	hole.height = 0.05
	var sky := StandardMaterial3D.new()
	sky.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sky.albedo_color = Color(1.0, 0.95, 0.8)
	_mesh_part(self, hole, Vector3(SUN.x, TOP - 0.03, SUN.z), sky)
	light(SUN + Vector3(0, 4.5, 0), Color(1.0, 0.86, 0.6), 9.0, 1.3)
	eye_door = _stone_door(Vector3(62.6, Y, -34), 3.4, 4.3, false)
	_jade_mask(Vector3(50, Y + 5.6, -22.05), PI)
	var bats := BatSwarm.new()
	bats.name = "Fledermaeuse"
	bats.radius = 5.0
	bats.push = Vector3(-5, 0, 0)
	bats.position = Vector3(57, TOP - 0.6, -31)
	add_child(bats)
	_coin(Vector3(40.0, Y, -44.4))
	_paper(Vector3(41, Y + 0.05, -32), 0.3)
	_note_area(Vector3(41, Y, -33.5), "light_mirrors", Vector3(4, 3, 5))


## Sarkophag mit Sonnenzeichen.
func _tomb(pos: Vector3, yaw: float) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = yaw
	add_child(holder)
	_block(Vector3(-1.4, 0, -0.75), Vector3(1.4, 0.8, 0.75), _wall_mat, true, holder)
	_block(Vector3(-1.55, 0.8, -0.9), Vector3(1.55, 1.05, 0.9), _floor_mat, true, holder)
	_symbol("sonne", holder, Vector3(0, 0.42, 0.78), 0.6, _gold_mat)


# ---------- Gasgruft ----------

func _gas_crypt() -> void:
	_room(42, 58, -19.4, -4, Y, TOP, {"n": [[48.0, 52.0, Y + 3.8]]})
	_slab(47, 53, -23, -19, Y, 0.8)
	var wall := Plaza.rubble_wall(self, Vector3(50, Y, -20.7), 4.0, 3.8, 0.0, "l8_tomb_blasted", _rock_mat)
	wall.half_depth = 0.9
	for p: Array in [[Vector3(45.2, Y, -11.5), PI / 2], [Vector3(54.6, Y, -11.5), PI / 2], [Vector3(54.6, Y, -16.2), PI / 2]]:
		_tomb(p[0], p[1])
	_pillar(Vector3(50, Y, -10.5))
	_solid(Vector3(50, Y + 3.5, -10.5), Vector3(1.5, 7, 1.5))
	var gas := Area3D.new()
	gas.name = "Giftnebel"
	gas.set_script(SulfurGas)
	gas.collision_layer = 0
	gas.collision_mask = 2
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(15.6, 5.0, 14.4)
	shape.shape = box
	gas.add_child(shape)
	gas.position = Vector3(50, Y + 2.2, -11.5)
	add_child(gas)
	var cloud := FogVolume.new()
	cloud.size = Vector3(16, 4.4, 15)
	var fog := FogMaterial.new()
	fog.density = 0.06
	fog.albedo = Color(0.45, 0.82, 0.28)
	fog.emission = Color(0.03, 0.09, 0.0)
	fog.height_falloff = 0.4
	fog.edge_fade = 0.2
	cloud.material = fog
	cloud.position = Vector3(50, Y + 1.6, -11.5)
	add_child(cloud)
	# Sichtbarer grüner Rauch (Paul, 24.12.): Der Nebel oben fehlt bei Grafik "Niedrig" ganz. Eine
	# wabernde Schicht am Boden, Schwaden aus den Gräbern, und durch den Schutt zieht es schon in
	# Halle 1, damit man die Maske vor der Tür aufsetzt.
	_smoke("RauchBoden", Vector3(50, Y + 0.7, -11.5), Vector3(7.4, 0.5, 6.8), 120, 0.12, 0.24, 3.4)
	for at: Vector3 in [Vector3(45.2, Y + 1.0, -13.5), Vector3(54.6, Y + 1.0, -10.0), Vector3(54.6, Y + 1.0, -16.8), Vector3(52.6, Y + 0.2, -6.2)]:
		_smoke("Rauchsaeule", at, Vector3(0.7, 0.1, 0.9), 30, 0.6, 0.24, 2.2)
	_smoke("RauchTuer", Vector3(50, Y + 0.5, -22.2), Vector3(1.8, 0.4, 0.7), 46, 0.45, 0.38, 2.0)
	light(Vector3(46, Y + 2.4, -8), GAS_GREEN, 9.0, 1.3)
	light(Vector3(55, Y + 2.4, -14), GAS_GREEN, 9.0, 1.1)
	light(Vector3(50, Y + 1.0, -22.6), GAS_GREEN, 4.5, 0.8)
	# Der fehlende Spiegel liegt auf einem Podest, das Juwel hinter dem Sarkophag
	_block(LOOSE_MIRROR + Vector3(-0.7, 0, -0.5), LOOSE_MIRROR + Vector3(0.7, 0.7, 0.5), _wall_mat)
	loose = Node3D.new()
	loose.position = LOOSE_MIRROR + Vector3(0, 0.82, 0)
	add_child(loose)
	if _has_model("bronze_mirror"):
		var mirror: Node3D = LightMirror.model_part("Scheibe")
		loose.add_child(mirror)
		mirror.rotation.x = -PI / 2 + 0.12
		mirror.position = Vector3(0, 0.02, 1.35)
	else:
		var disc := CylinderMesh.new()
		disc.top_radius = 0.5
		disc.bottom_radius = 0.5
		disc.height = 0.08
		var bronze := StandardMaterial3D.new()
		bronze.albedo_color = Color(0.95, 0.68, 0.35)
		bronze.metallic = 0.8
		bronze.roughness = 0.2
		bronze.emission_enabled = true
		bronze.emission = Color(0.5, 0.3, 0.1)
		_mesh_part(loose, disc, Vector3.ZERO, bronze, Vector3(0.15, 0, 0))
	loose.visible = not GameState.has_flag("l8_mirror_taken")
	light(LOOSE_MIRROR + Vector3(0, 2.0, 0.4), GOLD, 4.0, 1.0)
	_jewel(Vector3(56.6, Y, -5.4), "jewel_l8_2", true)


## Aufsteigender grüner Giftrauch in einem Quader (`half` = halbe Maße) um `at`.
func _smoke(id: String, at: Vector3, half: Vector3, amount: int, rise: float, alpha: float, puff: float) -> void:
	var smoke := GPUParticles3D.new()
	smoke.name = id
	smoke.amount = amount
	smoke.lifetime = 6.0
	smoke.preprocess = 6.0
	var how := ParticleProcessMaterial.new()
	how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	how.emission_box_extents = half
	how.direction = Vector3.UP
	how.spread = 40.0
	how.initial_velocity_min = rise * 0.6
	how.initial_velocity_max = rise * 1.2
	how.gravity = Vector3.ZERO
	how.scale_min = 0.6
	how.scale_max = 1.2
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	fade.colors = PackedColorArray([Color(0.3, 0.55, 0.12, 0.0), Color(0.36, 0.62, 0.16, alpha), Color(0.46, 0.7, 0.24, 0.0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	how.color_ramp = ramp
	smoke.process_material = how
	var quad := QuadMesh.new()
	quad.size = Vector2(puff, puff * 0.8)
	quad.material = SteamVent.puff_material()
	smoke.draw_pass_1 = quad
	smoke.visibility_aabb = AABB(-half - Vector3(3, 2, 3), half * 2.0 + Vector3(6, 8, 6))
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.position = at
	add_child(smoke)


# ---------- Halle 2 ----------

func _hall_two() -> void:
	_slab(62, 67, -37, -31, Y, 0.8)
	for z in [-36.0, -31.4]:
		_block(Vector3(63.0, Y, z - 0.6), Vector3(66.0, Y + 4.8, z + 0.6), _wall_mat)
	_block(Vector3(63.0, Y + 4.2, -36.6), Vector3(66.0, Y + 4.9, -30.8), _wall_mat)
	_room(66, 88, -44, -20, Y, TOP, {"w": [[-35.6, -32.4, Y + 4.2]], "n": [[83.3, 86.7, Y + 4.2]]})
	# Steinblock zwischen dem ersten und dem letzten Spiegel: Der kurze Weg ist versperrt
	_block(Vector3(83.6, Y, -31.8), Vector3(86.4, Y + 5.0, -30.2), _wall_mat)
	_symbol("auge", self, Vector3(83.5, Y + 2.8, -31.0), 1.2, _gold_mat, Vector3(0, -PI / 2, 0))
	for p: Vector3 in [Vector3(72, Y, -39.5), Vector3(77.0, Y, -26.2), Vector3(71.0, Y, -28.4)]:
		_pillar(p)
		_solid(p + Vector3.UP * 3.5, Vector3(1.5, 7, 1.5))
	_tomb(Vector3(77, Y, -42.2), 0.0)
	_tomb(Vector3(68.2, Y, -41.0), PI / 2)
	# Kohlebecken mit Linse: wirft sein Licht nach Osten
	prop("props/stone_brazier", FIRE, 1.2, 0.4)
	_solid(FIRE + Vector3.UP * 0.6, Vector3(0.9, 1.2, 0.9))
	_block(FIRE + Vector3(0.7, 0, -0.5), FIRE + Vector3(0.95, 1.0, 0.5), _wall_mat)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.26
	ring.outer_radius = 0.4
	_mesh_part(self, ring, FIRE + Vector3(0.82, EYE_HIGH, 0), _gold_mat, Vector3(0, 0, PI / 2))
	_fire = Node3D.new()
	_fire.position = FIRE + Vector3.UP * 1.25
	add_child(_fire)
	var glow := OmniLight3D.new()
	glow.set_script(FlickerLight)
	glow.light_color = Color("ff9a48")
	glow.omni_range = 9.0
	glow.light_energy = 2.2
	glow.position.y = 0.6
	_fire.add_child(glow)
	_fire.add_child(_flames())
	_fire.visible = GameState.has_flag("l8_fire")
	for g: Array in [["l8_guard_tomb1", Vector3(74.5, Y + 0.05, -34.0), -PI / 2], ["l8_guard_tomb2", Vector3(81.0, Y + 0.05, -36.5), 0.4]]:
		var guard := StoneGuard.new()
		guard.name = "Waechter_" + g[0]
		guard.flag_name = g[0]
		guard.leash = 16.0
		guard.position = g[1]
		guard.rotation.y = g[2]
		add_child(guard)
		guards.append(guard)
	eye_door2 = _stone_door(Vector3(85, Y, -44.6), 3.4, 4.3, true)
	_coin(Vector3(86.8, Y, -21.4))
	light(Vector3(77, Y + 5.6, -31), JADE, 9.0, 0.5)


func _flames() -> CPUParticles3D:
	var fire := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.4, 0.5)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	var soft := GradientTexture2D.new()
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	soft.gradient = fade
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	mat.albedo_texture = soft
	quad.material = mat
	fire.mesh = quad
	fire.amount = 26
	fire.lifetime = 0.7
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fire.emission_sphere_radius = 0.22
	fire.direction = Vector3.UP
	fire.spread = 12.0
	fire.gravity = Vector3(0, 1.5, 0)
	fire.initial_velocity_min = 0.5
	fire.initial_velocity_max = 1.2
	fire.scale_amount_curve = _shrink()
	fire.color = Color(1.0, 0.5, 0.15, 0.8)
	return fire


func _shrink() -> Curve:
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0.1))
	return curve


# ---------- Tiefste Gruft ----------

func _deep_crypt() -> void:
	# Treppe hinunter
	_steps(Vector3(85, Y, -45.2), Vector3(85, DEEP, -50.4), 3.4, 1.4)
	for x in [82.7, 87.3]:
		_block(Vector3(x - 0.6, DEEP - 0.5, -50.6), Vector3(x + 0.6, Y + 4.6, -45.1), _wall_mat)
	_block(Vector3(82, Y + 4.0, -50.6), Vector3(88, Y + 4.7, -45.1), _wall_mat)
	_room(76, 93, -66, -51.0, DEEP, DEEP + 7.4, {"s": [[83.3, 86.7, DEEP + 4.4]], "w": [[-56.6, -53.4, DEEP + 3.8]]})
	_slab(83, 87, -51.4, -50.0, DEEP, 0.8)
	for p: Vector3 in [Vector3(79.4, DEEP, -62.5), Vector3(79.4, DEEP, -58.6), Vector3(88.6, DEEP, -53.0)]:
		_pillar(p)
		_solid(p + Vector3.UP * 3.5, Vector3(1.5, 7, 1.5))
	for x in [81.4, 86.6]:
		_brazier(Vector3(x, DEEP, -64.6))
	_block(SEAL + Vector3(-1.5, 0, -1.2), SEAL + Vector3(1.5, 0.35, 1.2), _wall_mat)
	_block(SEAL + Vector3(-0.6, 0.35, -0.5), SEAL + Vector3(0.6, 1.0, 0.5), _wall_mat)
	seal = _seal_disc(self, SEAL + Vector3(0, 1.55, 0), 1.0)
	seal.visible = not GameState.has_flag("l8_seal_tomb")
	light(SEAL + Vector3(0, 2.8, 0.6), GOLD, 7.0, 1.3)
	_symbol("sonne", self, SEAL + Vector3(0, 4.2, -2.35), 3.0, _gold_mat)
	# Jaguarschrein mit der Schale Schreinwasser
	var carved := _city_model("jaguar_shrine", 3.4, SHRINE_POS, -PI / 2) != null
	if carved:
		_solid(SHRINE_POS + Vector3(0.3, 1.0, 0), Vector3(3.6, 2.0, 3.5))
	else:
		_jade_mask(SHRINE_POS + Vector3(1.6, 2.6, 0), -PI / 2, 2.0)
		_solid(SHRINE_POS + Vector3(0.6, 1.4, 0), Vector3(1.8, 2.8, 2.6))
		_block(SHRINE_POS + Vector3(-1.75, 0, -0.45), SHRINE_POS + Vector3(-0.95, 0.75, 0.45), _wall_mat)
	light(SHRINE_POS + Vector3(-1.4, 2.0, 0), JADE, 6.0, 1.6)
	bowl = Node3D.new()
	# Die Schale schwimmt im Becken des Schreins
	bowl.position = SHRINE_POS + (Vector3(-0.75, 1.12, 0) if carved else Vector3(-1.35, 0.78, 0))
	add_child(bowl)
	var dish := TorusMesh.new()
	dish.inner_radius = 0.14
	dish.outer_radius = 0.27
	_mesh_part(bowl, dish, Vector3(0, 0.08, 0), _gold_mat)
	var pool := CylinderMesh.new()
	pool.top_radius = 0.2
	pool.bottom_radius = 0.12
	pool.height = 0.1
	_mesh_part(bowl, pool, Vector3(0, 0.06, 0), _jade_mat)
	bowl.visible = not GameState.has_flag("baro_helped")
	_feather(Vector3(82.2, DEEP + 0.06, -53.6), 1.0)


# ---------- Rückweg ----------

func _way_back() -> void:
	# Langer Gang nach Westen, dann Treppe hinauf zum Platz
	for part: Array in [[37.0, PIT.x], [PIT.y, 76.0]]:
		_slab(part[0], part[1], -57.0, -53.0, DEEP, 0.8)
		var end: float = minf(part[1], 75.4)
		_rampart(Vector2(part[0], -57.2), Vector2(end, -57.2), DEEP, DEEP + 4.2)
		_rampart(Vector2(part[0], -52.8), Vector2(end, -52.8), DEEP, DEEP + 4.2)
		_block(Vector3(maxf(part[0], 38.8), DEEP + 3.8, -57.8), Vector3(end, DEEP + 4.6, -52.2), _wall_mat)
	for x in [68.0, 40.0]:
		_lantern(Vector3(x, DEEP + 2.3, -56.58), 0.0)
	_glyph_hall()
	# Treppe: 12 m Höhe in zwei Läufen über den Vorraum am Platz
	_steps(Vector3(39.6, DEEP, -55), Vector3(28.6, -4.0, -55), 4.0, 2.0)
	_block(Vector3(24.8, DEEP, -58), Vector3(28.6, -4.0, -53.0), _floor_mat)
	_steps(Vector3(27.0, -4.0, -53.2), Vector3(27.0, 0, -46.0), 3.0, 2.0)
	_block(Vector3(25.2, -1.0, -46.0), Vector3(28.6, 0, -40), _floor_mat)
	for z in [-57.4, -52.6]:
		_block(Vector3(28.9 if z > -55.0 else 24.8, DEEP - 0.5, z - 0.6), Vector3(39.4, 3.0, z + 0.6), _wall_mat)
	_block(Vector3(24.4, DEEP, -58), Vector3(25.4, 4.4, -46.6), _wall_mat)
	_block(Vector3(28.5, DEEP, -53.2), Vector3(29.5, 4.4, -39.6), _wall_mat)
	_block(Vector3(24.8, -1, -40.2), Vector3(29.5, 4.4, -39.4), _wall_mat)
	_block(Vector3(24.8, 3.7, -58), Vector3(29.5, 4.4, -39.4), _wall_mat)
	_block(Vector3(28.9, 0.6, -58), Vector3(29.5, 4.4, -53.0), _wall_mat)
	_block(Vector3(29.0, 0.6, -58), Vector3(39.4, 1.2, -52.0), _wall_mat)
	_block(Vector3(38.8, DEEP + 3.8, -57.8), Vector3(39.4, 1.2, -52.2), _wall_mat)
	_lantern(Vector3(25.45, -1.6, -55.0), PI / 2)
	_lantern(Vector3(28.45, 2.2, -43.4), -PI / 2)
	door = _stone_door(DOOR, 3.0, 3.6, false)
	if GameState.has_flag("l8_door_tomb"):
		_open_door(door, false)


## Breite Kammer im Gang: eine Grube, darüber der Glyphenboden.
func _glyph_hall() -> void:
	var low := DEEP - 4.0
	_block(Vector3(PIT.x - 0.6, low - 0.6, -59.2), Vector3(PIT.y + 0.6, low, -50.8), _rock_mat)
	_block(Vector3(PIT.x - 0.6, DEEP + 5.0, -59.2), Vector3(PIT.y + 0.6, DEEP + 5.7, -50.8), _rock_mat)
	for z in [-58.6, -51.4]:
		_rampart(Vector2(PIT.x - 0.6, z), Vector2(PIT.y + 0.6, z), low, DEEP + 5.0)
	for x: float in [PIT.x - 0.3, PIT.y + 0.3]:
		_block(Vector3(x - 0.3, low, -58.6), Vector3(x + 0.3, DEEP - 0.01, -51.4), _wall_mat)
		for z: Array in [[-58.6, -56.6], [-53.4, -51.4]]:
			_block(Vector3(x - 0.3, DEEP - 0.01, z[0]), Vector3(x + 0.3, DEEP + 5.0, z[1]), _wall_mat)
		_block(Vector3(x - 0.3, DEEP + 3.8, -56.6), Vector3(x + 0.3, DEEP + 5.0, -53.4), _wall_mat)
	for i in 14:
		prop("props/stalagmites", Vector3(rng.randf_range(PIT.x + 0.6, PIT.y - 0.6), low, rng.randf_range(-57.4, -52.6)), rng.randf_range(0.9, 1.7), rng.randf() * TAU)
	for p: Vector3 in [Vector3(52.5, low, -54), Vector3(58, low, -56.4)]:
		prop("props/bone_pile", p, 0.5, rng.randf() * TAU)
	glyphs = GlyphFloor.new()
	glyphs.name = "Glyphenboden"
	glyphs.position = Vector3(PIT.y, DEEP, -55.0)
	glyphs.solved = GameState.has_flag("l8_glyphs")
	add_child(glyphs)
	glyphs.setup(_floor_mat, func(kind: String, parent: Node3D, pos: Vector3, size: float, turn: Vector3) -> void:
		_symbol(kind, parent, pos, size, _gold_mat, turn))
	glyphs.crossed.connect(func() -> void:
		GameState.set_flag("l8_glyphs")
		level.pin()
		GameState.flash_event("Drüben! Den Weg kennst du jetzt.", 2.5))
	# Fries mit der Reihenfolge, an beiden Enden zum Ablesen (im Westen rückwärts)
	for side: Array in [[PIT.y + 2.4, ["sonne", "wasser", "auge"], Vector3(PIT.y + 2.4, DEEP, -55)], [PIT.x - 2.4, ["auge", "wasser", "sonne"], Vector3(PIT.x - 2.4, DEEP, -55)]]:
		var x: float = side[0]
		var signs: Array = side[1]
		_block(Vector3(x - 2.0, DEEP + 1.0, -56.62), Vector3(x + 2.0, DEEP + 2.3, -56.4), _floor_mat, false)
		for i in 3:
			# Der Leser schaut nach Norden: links ist Westen. Gelesen wird in Laufrichtung.
			var along: float = (1.2 - i * 1.2) if x > PIT.y else (i * 1.2 - 1.2)
			_symbol(signs[i], self, Vector3(x + along, DEEP + 1.65, -56.36), 0.8, _gold_mat)
			if i < 2:
				var tip := PrismMesh.new()
				tip.size = Vector3(0.16, 0.16, 0.05)
				_mesh_part(self, tip, Vector3(x + along + (-0.6 if x > PIT.y else 0.6), DEEP + 1.65, -56.36), _jade_mat, Vector3(0, 0, PI / 2 if x > PIT.y else -PI / 2))
		light(Vector3(x, DEEP + 2.8, -55.6), GOLD, 5.0, 0.9)
		_note_area(side[2], "glyph_floor", Vector3(3, 3, 3.4))


# ---------- Licht ----------

func _light_paths() -> void:
	beams = SunBeam.new()
	beams.name = "Lichtstrahlen"
	add_child(beams)
	for entry: Array in MIRRORS_1 + MIRRORS_2:
		var mirror := LightMirror.new()
		mirror.name = "Spiegel%d" % (mirrors.size() + 1)
		mirror.present = mirrors.size() != 4 or GameState.has_flag("l8_mirror_set")
		add_child(mirror)
		mirror.setup(entry[0], entry[1], _iron_mat, _wall_mat)
		mirror.turned.connect(func() -> void: _dirty = 1)
		mirrors.append(mirror)
		beams.mirrors.append(mirror)
	# Was schon gelöst ist, steht nach dem Laden gelöst da
	if GameState.has_flag("l8_eye_1"):
		_set_steps(0, [2, 7, 2])
	if GameState.has_flag("l8_eye_2"):
		_set_steps(3, [5, 3, 4])
	beams.add_source(SUN + Vector3(0, EYE_HIGH + 5.0, 0), Vector3.DOWN, func() -> bool: return true)
	beams.add_source(FIRE + Vector3(0.9, EYE_HIGH, 0), Vector3.RIGHT, func() -> bool: return GameState.has_flag("l8_fire"), Color(1.0, 0.55, 0.2))
	beams.add_eye("l8_eye_1", Vector3(62.2, Y + EYE_HIGH, -34))
	beams.add_eye("l8_eye_2", Vector3(85, Y + EYE_HIGH, -44.2))
	for eye: Array in [[Vector3(62.25, Y + EYE_HIGH, -34), -PI / 2], [Vector3(85, Y + EYE_HIGH, -44.25), 0.0]]:
		_symbol("auge", eye_door if eye[1] != 0.0 else eye_door2, Vector3(0, EYE_HIGH, -0.32 if eye[1] != 0.0 else 0.32), 1.1, _jade_mat)
	beams.eye_lit.connect(_eye_lit)
	if GameState.has_flag("l8_eye_1"):
		_open_door(eye_door, false)
	if GameState.has_flag("l8_eye_2"):
		_open_door(eye_door2, false)
	_dirty = 3


func _set_steps(first: int, wanted: Array) -> void:
	for i in wanted.size():
		var mirror: StaticBody3D = mirrors[first + i]
		while mirror.step != wanted[i]:
			mirror.turn()


func _eye_lit(id: String) -> void:
	if GameState.has_flag(id):
		return
	GameState.set_flag(id)
	var which := eye_door if id == "l8_eye_1" else eye_door2
	sound(which.global_position, CHIME, 2.0)
	_open_door(which)
	GameState.flash_event("Das Auge leuchtet auf. Die Tür versinkt im Boden.", 3.0)


# ---------- Ablauf ----------

func tick(_delta: float) -> void:
	if _dirty > 0:
		_dirty -= 1
		if _dirty == 0:
			beams.trace()
	if not level.scene_free():
		return
	var p := player.global_position
	if p.y < -7.0 and p.x > 38.0 and not GameState.has_flag("l8_torch_hint"):
		GameState.set_flag("l8_torch_hint")
		if not GameState.is_torch_lit():
			GameState.flash_message("Hier ist es stockdunkel. Fackel: %s" % GameState.action_label("torch"), 3.5)
	if not GameState.has_flag("l8_james_tomb") and p.x > 67.0 and p.z > -44 and p.y > Y - 1:
		level.james_far("l8_james_tomb", Vector3(81.4, Y, -41.4), Vector3(86.6, Y, -41.8), Vector3(76.5, Y + 2.2, -37.0), "tomb")


func fallen(p: Vector3) -> String:
	return "Falsches Zeichen! Die Reihenfolge steht an der Wand." if p.y < DEEP - 1.6 and p.x > PIT.x - 1.0 and p.x < PIT.y + 1.0 else ""


func safe_points() -> Array[Vector3]:
	return [Vector3(PIT.y + 1.6, DEEP + 0.1, -55), Vector3(PIT.x - 1.6, DEEP + 0.1, -55)]


func checkpoints() -> Array:
	return [["l8_grab", Vector3(40, Y, -34), 3.4, Vector3(40, Y + 0.15, -34)],
		["l8_grab2", Vector3(64.5, Y, -34), 2.4, Vector3(64.6, Y + 0.15, -34)],
		["l8_grab3", Vector3(85, DEEP, -52), 2.4, Vector3(85, DEEP + 0.15, -53)],
		["l8_grab4", Vector3(66, DEEP, -55), 2.4, Vector3(66, DEEP + 0.15, -55)]]


func _spots() -> Array[Spot]:
	var list: Array[Spot] = []
	for i in mirrors.size():
		var solved := GameState.has_flag("l8_eye_1" if i < 3 else "l8_eye_2")
		if mirrors[i].present and not solved:
			list.append(_spot(mirrors[i].position, 1.7, "Spiegel drehen", mirrors[i].turn))
	if not GameState.has_flag("l8_mirror_taken"):
		list.append(_spot(LOOSE_MIRROR, 2.4, "Bronzespiegel nehmen", _take_mirror))
	if not mirrors[4].present:
		list.append(_spot(mirrors[4].position, 1.8, "Spiegel einsetzen" if GameState.has_flag("l8_mirror_taken") else "Leerer Spiegelfuß", _set_mirror))
	if not GameState.has_flag("l8_fire"):
		list.append(_spot(FIRE, 1.9, "Kohlebecken anzünden", _light_fire))
	if not GameState.has_flag("l8_seal_tomb"):
		list.append(_spot(SEAL, 2.4, "Sonnensiegel nehmen", func() -> void: level.take_seal(1, seal, Vector3(84, DEEP + 0.15, -59.5))))
	if not GameState.has_flag("baro_helped"):
		list.append(_spot(SHRINE_POS + Vector3(-1.6, 0, 0), 2.2, "Schale mit Schreinwasser nehmen", _take_bowl))
	if not GameState.has_flag("l8_door_tomb"):
		list.append(_spot(DOOR + Vector3(1.2, 0, 0), 2.4, "Tor entriegeln", _unlock))
	return list


func _take_mirror() -> void:
	GameState.set_flag("l8_mirror_taken")
	loose.hide()
	sound(LOOSE_MIRROR, CHIME, 0.0)
	GameState.flash_event("Ein Bronzespiegel ohne Fuß. Irgendwo fehlt er.", 3.0)


func _set_mirror() -> void:
	if not GameState.has_flag("l8_mirror_taken"):
		GameState.flash_event("Hier fehlt die Spiegelscheibe. Vielleicht liegt sie in einer anderen Gruft.", 3.5)
		return
	GameState.set_flag("l8_mirror_set")
	mirrors[4].set_present(true)
	sound(mirrors[4].position, STONE, 0.0)
	_dirty = 1


func _light_fire() -> void:
	if not GameState.is_torch_lit():
		GameState.flash_event("Dafür muss die Fackel brennen (%s)." % GameState.action_label("torch"), 2.5)
		return
	GameState.set_flag("l8_fire")
	_fire.show()
	sound(FIRE, preload("res://assets/music/sounds/steam_hiss.wav"), -4.0)
	GameState.flash_event("Die Linse bündelt das Feuer zu einem Strahl.", 2.5)
	_dirty = 1


func _take_bowl() -> void:
	bowl.hide()
	sound(SHRINE_POS, CHIME, 2.0)
	GameState.set_flag("baro_helped")
	GameState.grant_purchase("shrine_water")
	GameState.unlock_note("jakulo_shrine")
	level.pin()
	GameState.flash_event("Eine Schale mit Schreinwasser. Baro wartet darauf, wieder ein Mensch zu sein.", 4.5)


func _unlock() -> void:
	GameState.set_flag("l8_door_tomb")
	_open_door(door)
	GameState.flash_event("Die Abkürzung zum Platz ist offen.", 2.5)
