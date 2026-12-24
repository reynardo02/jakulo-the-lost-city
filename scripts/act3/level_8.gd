extends "res://scripts/act3/ruins_kit.gd"
## Level 8 „Die verlorene Stadt“ nach dem Akt-3-Plan (Version 2). Das einzige offene Level: ein
## Platz vor der Pyramide (city_plaza.gd) und drei Viertel in beliebiger Reihenfolge.
##
## - Wasserviertel (city_water.gd): Schlinge, Schild, tanzende Steine. Siegel auf der Insel.
## - Grabviertel (city_tombs.gd): Fackel, Dynamit, Gasmaske, Lichtspiegel, Glyphenboden. Siegel
##   und Jaguarschrein.
## - Hohe Terrassen (city_terraces.gd): Supersprung, Wasserrad, Flutwellen, Sonnengong. Siegel auf
##   dem Turm.
##
## Drei Häuser stehen offen (city_part.gd, _home). In dem am Platz wohnen Jori und Mara, die
## Geschwister aus der Feldpost (visit_siblings()).
##
## Drei Siegel in die Sockel am Pyramidentor, dann geht es auf. James schießt die Kette der
## Steinplatte durch und rennt hinein; Leo sprengt die Platte oder nimmt den Seitengang mit den
## Stacheln. Dahinter das Portal (bis Level 9: scenes/level_8_end.tscn).
##
## Nach jedem Siegel hält pin() den Stand fest, auch über ein Game Over. Ferne Viertel sind
## unsichtbar und stehen still. Test: tools/test_level_8.gd, Bilder: tools/preview_level_8.gd.

const JamesNpc := preload("res://scripts/act2/james_npc.gd")
const PlayerTorch := preload("res://scripts/player_torch.gd")
const Plaza := preload("res://scripts/act3/city_plaza.gd")
const Water := preload("res://scripts/act3/city_water.gd")
const Tombs := preload("res://scripts/act3/city_tombs.gd")
const Terraces := preload("res://scripts/act3/city_terraces.gd")

const SEALS := [
	{"flag": "l8_seal_water", "sign": "wasser", "name": "Wassersiegel", "place": "Wasserviertel"},
	{"flag": "l8_seal_tomb", "sign": "auge", "name": "Augensiegel", "place": "Grabviertel"},
	{"flag": "l8_seal_terrace", "sign": "sonne", "name": "Sonnensiegel der Terrassen", "place": "Hohe Terrassen"},
]
const DAY_FOG := Color(0.95, 0.86, 0.7)

var plaza: Node3D
var water: Node3D
var tombs: Node3D
var terraces: Node3D
var parts: Array[Node3D] = []
var james: Node3D
var _env: Environment
var _dark := 0.0
var _busy := false
var _safe := Vector3.ZERO
var _fall_lock := false
var _tip_turn := -1


func _ready() -> void:
	rng.seed = 808
	_env = ($WorldEnvironment as WorldEnvironment).environment
	_build_materials()
	_setup_tools()
	prompt.outline_size = 14
	prompt.outline_modulate = Color(0.08, 0.05, 0.02)
	plaza = _add_part(Plaza, "Platz")
	water = _add_part(Water, "Wasserviertel")
	tombs = _add_part(Tombs, "Grabviertel")
	terraces = _add_part(Terraces, "Terrassen")
	var torch := PlayerTorch.new()
	torch.name = "SpielerFackel"
	torch.energy = 3.2
	torch.range_m = 13.0
	torch.attenuation = 0.8
	add_child(torch)
	james = JamesNpc.new()
	james.name = "James"
	add_child(james)
	james.hide()
	_safe = player.global_position
	# Bricht das Spiel zwischen Tor und Falle ab, liegt die Platte beim Laden schon da
	if GameState.has_flag("l8_gate_open") and not GameState.has_flag("l8_slab_down"):
		GameState.set_flag("l8_slab_down")
		plaza.set_slab(true)
	_update_parts()
	_update_air(10.0)


func _add_part(script: GDScript, title: String) -> Node3D:
	var part := script.new() as Node3D
	part.name = title
	part.level = self
	part.rng.seed = 800 + parts.size()
	part._wall_mat = _wall_mat
	part._floor_mat = _floor_mat
	part._rock_mat = _rock_mat
	part._iron_mat = _iron_mat
	part._gold_mat = _gold_mat
	part._jade_mat = _jade_mat
	add_child(part)
	part.build()
	# Abgeschaltete Viertel behalten ihre Kollision, sonst fiele alles Bewegliche durch den Boden
	for body: CollisionObject3D in part.find_children("*", "CollisionObject3D", true, false):
		body.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	parts.append(part)
	return part


# ---------- Ablauf ----------

## Steht das Spiel gerade für eine Szene bereit?
func scene_free() -> bool:
	return not _busy and not in_scene and player.is_physics_processing()


func _physics_process(delta: float) -> void:
	_update_parts()
	_update_air(delta)
	for part in parts:
		if part.process_mode != Node.PROCESS_MODE_DISABLED:
			part.tick(delta)
	if not in_scene:
		_progress()
	_update_prompt()


func _update_parts() -> void:
	var p := view.global_position if in_scene else player.global_position
	var deep := p.y < -4.0 and p.x > 30.0
	_switch(water, p.x < 8.0 and p.z < 14.0)
	_switch(tombs, p.x > 10.0 and p.y < 4.0 and p.z < 6.0)
	_switch(terraces, not deep and p.x > -30.0)
	plaza.visible = not deep


func _switch(part: Node3D, on: bool) -> void:
	if part.visible == on:
		return
	part.visible = on
	part.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


func _progress() -> void:
	var p := player.global_position
	for part in parts:
		if not part.visible:
			continue
		if part.has_method("checkpoints"):
			for c: Array in part.checkpoints():
				if GameState.checkpoint_id != c[0] and absf(p.y - c[1].y) < 2.0 and Vector2(p.x - c[1].x, p.z - c[1].z).length() < c[2]:
					GameState.set_checkpoint(c[0], c[3])
		if part.has_method("safe_points"):
			for point: Vector3 in part.safe_points():
				if player.is_on_floor() and point.distance_to(p) < 3.2:
					_safe = point
		var text: String = part.fallen(p)
		if text != "" and not _fall_lock and player.is_physics_processing():
			_fall(text)
	if absf(p.x) < 6.0 and p.z < 3.0 and p.z > -6.0 and absf(p.y) < 2.0 and GameState.checkpoint_id != "l8_platz":
		GameState.set_checkpoint("l8_platz", Vector3(0, 0.15, -3))
	if p.y < -30.0:
		GameState.player_died(player)
	if scene_free() and GameState.has_flag("l8_slab_down") and not GameState.has_flag("l8_inside") and p.z < -55.0 and absf(p.x) < 6.8 and p.y > -1.0:
		GameState.set_flag("l8_inside")
		GameState.set_checkpoint("l8_pyramide", Vector3(0, 0.15, -56.5))


## Ins Wasser gefallen: ein Leben, und zurück auf das letzte sichere Ufer.
func _fall(text: String) -> void:
	_fall_lock = true
	# In der Gruft und unter dem Aquädukt liegt Stein statt Wasser
	var wet := player.global_position.x < 0.0
	sound(player.global_position, preload("res://assets/music/sounds/stone_splash.wav") if wet else STONE, 0.0)
	GameState.hurt(player, text)
	if GameState.lives > 0 and player.is_physics_processing():
		player.global_position = _safe
		player.velocity = Vector3.ZERO
		player.reset_physics_interpolation()
	await get_tree().create_timer(0.5, false).timeout
	_fall_lock = false


## Heller Mittag mit Dunst, im Grabviertel fast schwarz.
func _update_air(delta: float) -> void:
	var p := view.global_position if in_scene else player.global_position
	var want := smoothstep(-2.6, -6.5, p.y) if p.x > 24.0 else 0.0
	_dark = want if in_scene else move_toward(_dark, want, delta * 1.6)
	var shade := 0.45 if p.z < -47.5 and p.x < 13.0 and p.x > -8.0 and p.y > -1.0 and p.y < 7.0 else 1.0
	_env.ambient_light_energy = lerpf(0.8 * shade, 0.012, _dark)
	_env.background_energy_multiplier = lerpf(1.0, 0.0, _dark)
	_env.fog_density = lerpf(0.0016, 0.014, _dark)
	_env.fog_light_color = DAY_FOG.lerp(Color(0.008, 0.006, 0.005), _dark)
	_env.fog_sky_affect = lerpf(0.15, 1.0, _dark)
	($Sonne as DirectionalLight3D).light_energy = lerpf(1.35, 0.0, _dark)


func _spots() -> Array[Spot]:
	var list: Array[Spot] = []
	if _busy:
		return list
	for part in parts:
		if part.visible:
			list.append_array(part.spots())
	return list


# ---------- Siegel ----------

func seals_found() -> int:
	return SEALS.filter(func(s: Dictionary) -> bool: return GameState.has_flag(s.flag)).size()


## Alles, was in Level 8 erreicht ist, übersteht ab jetzt auch ein Game Over.
func pin(id := "", at := Vector3.ZERO) -> void:
	var keep: Array = [Decisions.BARO_HELPED]
	for flag: String in GameState.flags:
		if flag.begins_with("l8_"):
			keep.append(flag)
	if id == "":
		# Eigene ID, damit der Checkpoint auch neben dem letzten neu gesetzt wird
		id = "l8_pin_%d" % keep.size()
		at = player.global_position + Vector3.UP * 0.1
	GameState.pin_checkpoint(id, at, keep)


func take_seal(i: int, disc: Node3D, back: Vector3) -> void:
	var data: Dictionary = SEALS[i]
	if GameState.has_flag(data.flag):
		return
	GameState.set_flag(data.flag)
	GameState.items_changed.emit(GameState.items)
	disc.hide()
	sound(disc.global_position, CHIME, 3.0)
	sound(disc.global_position, RUMBLE, -8.0)
	pin(data.flag, back)
	var count := seals_found()
	GameState.flash_event("%s! %s" % [data.name, "Alle drei. Zurück zum Pyramidentor!" if count == 3 else "%d von 3 Sonnensiegeln." % count], 4.0)


func place_seal(i: int) -> void:
	var data: Dictionary = SEALS[i]
	GameState.set_flag(data.flag + "_set")
	plaza.sockets[i].show()
	sound(plaza.PEDESTALS[i], STONE, 0.0)
	sound(plaza.PEDESTALS[i], CHIME, 0.0)
	for other in SEALS:
		if not GameState.has_flag(other.flag + "_set"):
			GameState.flash_event("Das Siegel rastet ein. Der Sockel leuchtet.", 2.5)
			return
	_open_pyramid()


## Das Tor geht auf, und James war wieder schneller.
func _open_pyramid() -> void:
	_busy = true
	await get_tree().create_timer(0.7, false).timeout
	if not player.is_physics_processing():
		_busy = false
		return
	GameState.set_flag("l8_gate_open")
	_freeze(true)
	await _scene_begin()
	player.global_position = Vector3(1.4, 0.1, -39.2)
	_face_player(Vector3(0, 0, -50))
	_cam(Vector3(-5.5, 2.6, -34.5), Vector3(0.5, 3.2, -46))
	sound(plaza.gate.global_position, RUMBLE, 6.0)
	await _move(plaza.gate, "position:y", -7.0, 2.6)
	await _say("Leo", "Es ist offen. Nach all den Jahren.", 2.2)
	_cam(Vector3(-4.3, 2.0, -48.3), Vector3(1.6, 2.5, -53))
	var arrow := _red_arrow(Vector3(1.0, 1.9, -45.0), 0.0)
	add_child(arrow)
	arrow.look_at(plaza.chain.global_position + Vector3.UP * 3.0)
	await _wait(0.5)
	sound(Vector3(0, 3, -46), preload("res://assets/music/sounds/stone_whoosh.wav"), 2.0)
	await _move(arrow, "position", plaza.chain.global_position + Vector3(0, 3.0, 0.1), 0.3)
	sound(plaza.chain.global_position + Vector3.UP * 3.0, STONE, 2.0)
	var limp := GameState.has_flag(Decisions.JAMES_WOUNDED)
	james.global_position = Vector3(0.2, 0, -45.2)
	james.face(Vector3(0, 0, -58))
	james.show()
	james.play("Walk" if limp else "Run")
	await _move(james, "global_position", Vector3(0, 0, -55.6), 3.4 if limp else 2.0)
	plaza.chain.hide()
	sound(Vector3(0, 2, plaza.SLAB_Z), RUMBLE, 4.0)
	plaza.slab.show()
	await _move(plaza.slab, "position:y", 0.0, 0.3)
	sound(Vector3(0, 1, plaza.SLAB_Z), STONE, 6.0)
	GameState.set_flag("l8_slab_down")
	plaza.set_slab(true)
	arrow.queue_free()
	james.hide()
	player.global_position = Vector3(1.0, 0.1, -49.6)
	_face_player(Vector3(0, 0, -58))
	_cam(Vector3(-1.5, 1.9, -46.2), Vector3(0.6, 1.7, -53))
	if Decisions.james_followed():
		await _say("James", "Danke, Leo. Wie immer machst du die Arbeit, und ich hole mir den Ruhm.", 4.2)
	else:
		await _say("James", "Bleib, wo du bist! Du machst die Arbeit, ich hole mir den Ruhm. So war es immer!", 4.2)
	await _say("Leo", "Diese Platte hält nicht ewig.", 1.8)
	await _say("Leo", "Und neben dem Tor zieht Luft aus einem Gang.", 2.4)
	await _scene_end()
	_freeze(false)
	pin("l8_tor", Vector3(1.4, 0.15, -39.2))
	GameState.flash_event("Spreng die Platte (%s) oder nimm den Gang neben dem Tor." % GameState.action_label("dynamite"), 4.5)
	_busy = false


## In einer Szene steht Leo still: Gegner und Fallen warten so lange.
func _freeze(on: bool) -> void:
	for part in parts:
		if part.visible:
			part.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT


# ---------- Jori und Mara ----------

## Gespräch im Haus der Geschwister. Beim ersten Mal lernen sie sich kennen, danach gibt es
## Tipps, je nachdem, welches Siegel noch fehlt.
func visit_siblings() -> void:
	_busy = true
	_freeze(true)
	await _scene_begin()
	player.global_position = plaza.home_point(Vector3(1.7, 0.1, 0.9))
	_face_player(plaza.home_point(Vector3(0.2, 0, -1.4)))
	var first := not GameState.has_flag("l8_siblings")
	GameState.set_flag("l8_siblings")
	for line: Array in _first_visit() if first else [_tip()]:
		_sibling_cam(line[0])
		plaza.sibling_talks(line[0])
		await _say(line[0], line[1], line[2])
	plaza.sibling_talks("")
	await _scene_end()
	_freeze(false)
	if first:
		GameState.unlock_note("letter_home")
		pin()
	_busy = false


func _first_visit() -> Array:
	var lines := [
		["Leo", "Dreimal kurz, zweimal lang. Ist jemand zu Hause?", 2.8],
		["Jori", "Mara, hast du das gehört? Das ist unser Klopfzeichen!", 3.0],
		["Mara", "Dann ist er ein Freund. Ich bin Mara. Der mit dem Löffel am Gürtel ist mein Bruder Jori.", 4.0],
	]
	if GameState.has_note("letter_embers"):
		lines.append(["Leo", "Leo Hunter. Ich habe deinen Brief vor der Glut gefunden, Jori. Und die Schuhe.", 3.8])
		lines.append(["Jori", "Du hast sie angezogen? Und du hast noch alle Zehen? Respekt.", 3.2])
	else:
		lines.append(["Leo", "Leo Hunter. Das Zeichen habe ich unterwegs an den Rohren gehört.", 3.4])
		lines.append(["Jori", "Das war ich. Mit dem Löffel. Wochenlang.", 2.8])
	lines.append_array([
		["Mara", "Er hat mir von überall geschrieben. Und dann stand er hier in der Tür und hatte Hunger.", 4.0],
		["Jori", "Wir bleiben, bis das Tal uns wieder hergibt. Setz dich, nimm dir Suppe. Und frag uns, wenn du nicht weiterkommst.", 4.8],
	])
	return lines


## Ein Tipp, der gerade passt.
func _tip() -> Array:
	if GameState.has_flag("l8_slab_down"):
		return ["Mara", "Dein Bekannter mit der roten Feder ist in die Pyramide gerannt. Pass auf dich auf, Leo.", 3.8]
	if seals_found() == 3:
		return ["Jori", "Alle drei Siegel? Dann ab damit in die Sockel am Tor. Ich halte dir die Suppe warm.", 3.8]
	var tips := []
	if not GameState.has_flag("l8_seal_water"):
		tips.append(["Mara", "Im Wasserviertel tanzen Steine auf den Fontänen. Spring los, wenn der nächste gerade so hoch ist wie deiner.", 4.4])
	if not GameState.has_flag("l8_seal_tomb"):
		tips.append(["Jori", "Tief in den Gräbern liegt ein Boden voller Zeichen. Sonne, Wasser, Auge, dann von vorn. Frag nicht, woher ich das weiß.", 4.6])
	if not GameState.has_flag("l8_seal_terrace"):
		tips.append(["Mara", "Oben auf dem Aquädukt hängen zwei Gongs. Solange sie klingen, tragen die goldenen Steine. Danach nicht mehr.", 4.4])
	_tip_turn += 1
	return tips[_tip_turn % tips.size()]


func _sibling_cam(who: String) -> void:
	match who:
		"Jori":
			_cam(plaza.home_point(Vector3(1.3, 1.75, 0.7)), plaza.home_point(plaza.JORI + Vector3.UP * 1.35))
		"Mara":
			_cam(plaza.home_point(Vector3(0.9, 1.75, 0.9)), plaza.home_point(plaza.MARA + Vector3.UP * 1.3))
		_:
			_cam(plaza.home_point(Vector3(-1.2, 1.9, -0.9)), plaza.home_point(Vector3(1.7, 1.35, 0.9)))


# ---------- James aus der Ferne ----------

## Kurzer Blick auf James, der gerade verschwindet. `where` wählt den Satz.
func james_far(flag: String, from: Vector3, to: Vector3, cam: Vector3, where: String) -> void:
	_busy = true
	GameState.set_flag(flag)
	_freeze(true)
	await _scene_begin()
	var limp := GameState.has_flag(Decisions.JAMES_WOUNDED)
	james.global_position = from
	james.face(to)
	james.show()
	james.play("Walk" if limp else "Run")
	_cam(cam, from.lerp(to, 0.4) + Vector3.UP)
	view.fov = 34.0
	# Im Grab leuchtet James sich selbst den Weg
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.66, 0.32)
	lamp.omni_range = 7.0
	lamp.light_energy = 2.6 if where == "tomb" else 0.0
	lamp.position = Vector3(0, 1.9, 0.9)
	james.add_child(lamp)
	var bold := Decisions.james_followed()
	var lines := {
		"water": ["Schwimm schön, Leo! Ich nehme den trockenen Weg.", "Schon wieder du? Verschwinde aus meiner Stadt!"],
		"tomb": ["Hier unten riecht es nach dir, Leo. Nach Verlierer.", "Lass mich in Ruhe! Ich war zuerst hier!"],
		"terrace": ["Schöne Aussicht von hier oben. Schade, dass du unten stehst.", "Hör auf, mir zu folgen, Leo!"],
	}
	_say("James", lines[where][0 if bold else 1], 2.8)
	await _move(james, "global_position", to, 3.0 if limp else 2.4)
	await _wait(0.4)
	james.hide()
	lamp.queue_free()
	await _scene_end()
	_freeze(false)
	_busy = false
