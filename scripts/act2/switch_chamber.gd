extends "res://scripts/act1/temple_kit.gd"
## Level „Die Schaltkammer“ (Akt 2, nach der Mine). Pauls Ablauf vom 22.12.:
##
## 1. Höhle hinter der Mine: James wartet, behauptet, er erinnere sich an nichts, kenne aber
##    einen Weg in die Lost City. Der Spieler wählt: folgen oder allein gehen
##    (Decisions.choose_james, Flags james_followed / james_refused).
## 2. Gang der Pfeile (gleicher Weg für beide): Gefolgt führt James an den Fallen vorbei, die
##    dann still sind. Allein schießen die Steinköpfe, und in einer Nische hängt die zweite
##    Hälfte der Logbuchseite des Kapitäns.
## 3. Die Schaltkammer: Die Tür zur Höhlenfabrik öffnet nur, wenn Hebel und Druckplatte
##    gleichzeitig unten sind. Gefolgt: James steht auf der Platte, bittet den Spieler an den
##    Hebel und schlägt ihn dabei mit dem Knüppel nieder. Allein: James taucht auf, es kommt zum
##    Kampf, den man nicht gewinnen kann (40 s oder drei Treffer, kein Leben geht verloren),
##    dann weicht James Leos nächstem Tritt aus und schlägt ihn sofort nieder, ohne Schnitt.
## 4. Käfig (beide Wege): James gesteht Schiffbruch und Kapitänsmord, aus Neid, sperrt die
##    Ausrüstung in die Truhe und geht durch die Tür. Ausbruch: Knochen im Stroh, damit die
##    losen Stangen aufhebeln; Code aus den Kratzern an der Wand für die Truhe; die Kiste auf
##    die Platte, Hebel ziehen, durch die Tür.
## 5. Dahinter James' Spur (rote Feder) und das Portal. Die Höhlenfabrik gibt es noch nicht,
##    deshalb führt es vorerst nach Level 6.
##
## Alles wird hier im Code gebaut (wie Inside the Temple). Die Szene enthält nur Spieler,
## Umgebung und Portal. Bilder: tools/preview_switch_chamber.gd, Test: tools/test_switch_chamber.gd.

const JamesNpc := preload("res://scripts/act2/james_npc.gd")
const CodeLock := preload("res://scripts/act2/code_lock_dialog.gd")
const CratePush := preload("res://scripts/act2/crate_push.gd")
const ChoiceDialog := preload("res://scripts/choice_dialog.gd")
const DartTrap := preload("res://scripts/dart_trap.gd")
const PlateDartTrap := preload("res://scripts/act2/plate_dart_trap.gd")
const TrapdoorPit := preload("res://scripts/act2/trapdoor_pit.gd")
const LANTERN := preload("res://scenes/props/wall_lantern.tscn")
const LEVER_BASE := preload("res://assets/temple/inside/lever_base.glb")
const LEVER_ARM := preload("res://assets/temple/inside/lever_arm.glb")
const GATE := preload("res://assets/temple/inside/meshy/gate.glb")
## Pfeilfalle wie in Level 3 (Geheimer Pfad): Steinsockel mit Kopf (scenes/level3/rescue_paths.tscn).
const DART_PEDESTAL := preload("res://assets/ruins/ruin_pedestal.glb")
const DART_HEAD := preload("res://assets/ruins/statue_head.glb")
const FlickerLight := preload("res://scripts/flicker_light.gd")
const STONE := preload("res://assets/music/sounds/stone_hit.wav")
const WHOOSH := preload("res://assets/music/sounds/stone_whoosh.wav")
const CHIME := preload("res://assets/music/sounds/coin.wav")

const CODE: Array[int] = [4, 2, 7]
const FIGHT_TIME := 40.0
const FIGHT_HITS := 3
const LEVER_HOLD := 6.0   # so lange bleibt der Hebel unten, dann springt er zurück
const DOOR_TIME := 1.4

## Rasterzellen des Gangs (x = 4 * i, Zelle j reicht von z = -4j bis -4j - 4).
const CORRIDOR := [
	Vector2i(0, 5), Vector2i(0, 6), Vector2i(0, 7), Vector2i(0, 8), Vector2i(0, 9), Vector2i(0, 10),
	Vector2i(1, 10), Vector2i(1, 11), Vector2i(1, 12), Vector2i(1, 13), Vector2i(1, 14), Vector2i(1, 15),
	Vector2i(0, 15), Vector2i(0, 16), Vector2i(0, 17),
]
## Fallen im Gang, auf beiden Wegen scharf: Druckplatten (Pfeile aus der Wand) und Falltüren.
## y der Platten = Seite, aus der die Pfeile kommen (-1 links, 1 rechts).
const PLATE_TRAPS := [Vector3(0, -1, -26), Vector3(0, 1, -38.5), Vector3(4, -1, -46.5)]
## Mitten der Falltür-Gruben (je mitten in einer Gangzelle, 2,6 m lang).
const PITS := [Vector3(0, 0, -34), Vector3(4, 0, -58)]
const PIT_LENGTH := 2.6
const CHAMBER_START := 72.0
const CHAMBER_END := 104.0
const CHAMBER_HALF := 12.0
const EXIT_END := 120.0

const JAMES_FORK := Vector3(0, 0, -15)
const LEVER_POS := Vector3(-3.5, 0, -101)
const PLATE_POS := Vector3(3.5, 0, -101)
const CAGE_POS := Vector3(-10.0, 0, -84)
const CAGE_SIZE := 3.0
const CHEST_POS := Vector3(10.8, 0, -86)
const CRATE_START := Vector3(4.5, 0.0, -80.0)
const CRATE_KICKED := Vector3(7.5, 0.0, -92.0)
const STRAW_POS := Vector3(-11.0, 0, -85.0)
const SCRATCH_POS := Vector3(-11.95, 1.35, -83.2)
## Strohlager im Käfig (nur Deko).
const STRAW_BED := Vector3(-9.4, 0, -82.95)
## Fußkette, im Käfigboden verankert. Ihr Eisenbolzen hebelt das Gitter auf.
const CHAIN_POS := Vector3(-10.9, 0, -82.9)
const CHAIN_PULLS := 3
## Kamera der Aufwachszene: Kopf des Spielers im Käfig (liegend, dann sitzend).
const WAKE_LYING := Vector3(-10.35, 0.38, -83.7)
const WAKE_SITTING := Vector3(-10.25, 1.15, -83.75)
## Weg, den James beim Folgen geht (endet auf der Druckplatte). Er geht seitlich an den
## Druckplatten vorbei (PLATE_TRAPS, 1,6 m breit) und springt über die Falltüren, die den
## ganzen Gang einnehmen (Paul, 23.12.: früher lief er mitten über die Platten).
const ROUTE := [
	Vector3(0, 0, -21), Vector3(1.4, 0, -24), Vector3(1.4, 0, -28), Vector3(0, 0, -30.5),
	Vector3(0, 0, -36.6), Vector3(-1.4, 0, -37.4), Vector3(-1.4, 0, -40), Vector3(0, 0, -42),
	Vector3(4, 0, -42), Vector3(5.4, 0, -45), Vector3(5.4, 0, -48), Vector3(4, 0, -50),
	Vector3(4, 0, -62), Vector3(0, 0, -62), Vector3(0, 0, -78), Vector3(3.5, 0, -96),
	Vector3(3.5, 0, -101),
]
## Was James unterwegs sagt (Index im Weg -> Satz).
const ROUTE_LINES := {
	0: "James: „Nicht auf die hellen Platten treten. Und siehst du Fugen quer im Boden: drüberspringen, da ist es hohl.“",
	12: "James: „Die Steinköpfe schießen nur, wenn man den Mechanismus weckt. Glaub ich.“",
	14: "James: „Da vorn. Siehst du die Tür? Dahinter geht es weiter.“",
}

@onready var player: CharacterBody3D = $Player
@onready var chase: Camera3D = $Player/CameraPivot/SpringArm3D/Camera3D

var james: Node3D
var view := Camera3D.new()
var prompt: Label3D
var lever_arm: Node3D
var plate: Node3D
var gate: StaticBody3D
var crate: StaticBody3D
var chest: Node3D
var bars_body: StaticBody3D
var loose_bars: Array[Node3D] = []
var bone_prop: Node3D
var chain_bolt: Node3D
var chain_pulls := 0
var pusher: Node
## Folgt die Szenenkamera einem Knoten (Blick aus dem Käfig), sonst null.
var cam_follow: Node3D
var traps: Array[Node3D] = []
var plate_traps: Array[Node3D] = []
var pits: Array[Node3D] = []
var log_page: Node3D
var feather: Node3D
var clock := 0.0

var stage := "meet"   # meet, lead, alone, trap, fight, cage, free
var route_index := 0
var route_wait := 0.0
var spoken := {}
var lever_until := -1.0
var door_open := false
var fight_time := 0.0
var fight_hits := 0
var james_state := "approach"
var james_timer := 0.0
var james_hit_lock := 0.0
var james_body: StaticBody3D
var james_push: Tween
var swing_impact := 0.75
## Schlussphase: Leo hat James dreimal getroffen und steht starr da, bis James ihn niederschlägt.
var fight_final := false
var final_time := 0.0
## Der nächste Treffer von James beendet den Kampf.
var final_strike := false
var fight_grate: StaticBody3D
## Im Kampf schlägt James schneller zu als in den Szenen (Paul, 23.12.: noch schneller).
const FIGHT_SWING_SPEED := 1.85
## Pause nach einem Schlag, bevor er wieder angreift.
const FIGHT_RECOVER := 0.32
## Schlussphase: So schnell holt James zum letzten Schlag aus, damit man ihn kommen sieht.
const FINAL_SWING_SPEED := 1.25
## Sicherung: Kommt James nicht nah genug heran, schlägt er nach dieser Zeit trotzdem zu.
const FINAL_LIMIT := 6.0
## Sprung über die Falltüren (Meshy "Regular Jump", Clip "Hop"): Abschnitte als
## [Clip von, Clip bis, Tempo der Animation, Weg in m].
const HOP_PHASES := [
	[0.12, 0.55, 1.6, 0.25],   # in die Knie
	[0.55, 1.12, 0.78, 3.4],   # in der Luft, über das Loch
	[1.12, 1.6, 1.5, 0.35],    # abfedern
]
## Absprung so weit vor der Mitte der Falltür (Loch: 1,3 m).
const HOP_START := 1.95
var hop_phase := -1
var hop_time := 0.0
var hop_dir := Vector3.ZERO
var hopped := {}

# Cutscene
var in_scene := false
var skipping := false
var scene_ui: CanvasLayer
var speaker_label: Label
var text_label: Label
var black: ColorRect


func _ready() -> void:
	rng.seed = 2212
	camera_walls = true
	# Direkt gestartet (F6) fehlt sonst, was man bis hierher hat.
	if not GameState.has_item(GameState.SHIELD_ITEM) and GameState.stashed_gear.is_empty():
		GameState.add_item(GameState.SHIELD_ITEM)
	_build_cave()
	_build_corridor()
	_build_chamber()
	_build_exit()
	_build_backstops()
	prompt = label_at(Vector3.ZERO, "")
	prompt.visibility_range_end = 0
	view.name = "SzenenKamera"
	add_child(view)
	james = JamesNpc.new()
	james.name = "James"
	add_child(james)
	james.kicked.connect(james_kicked)
	pusher = CratePush.new()
	pusher.name = "KisteSchieben"
	add_child(pusher)
	pusher.setup(player, crate)
	pusher.moved.connect(_crate_moved)
	_restore_stage()


# ---------- Ablauf ----------

func _restore_stage() -> void:
	if GameState.has_flag("sk_captured"):
		stage = "free" if GameState.has_flag("sk_bars_open") else "cage"
		james.hide()
		_set_crate(CRATE_KICKED)
		if GameState.has_flag("sk_bars_open"):
			_open_bars(true)
		# Nach Tod oder Weiterspielen: im Käfig bzw. gleich davor weiter, nicht am Gang.
		player.global_position = CAGE_POS + Vector3(0.6 if stage == "cage" else 2.8, 0.1, 0)
		player.reset_physics_interpolation()
		return
	_set_crate(CRATE_START)
	if Decisions.james_followed():
		stage = "lead"
		james.global_position = ROUTE[0]
		route_index = 0
		_set_traps(false)
	elif Decisions.james_refused():
		stage = "alone"
		james.global_position = JAMES_FORK
		james.face(Vector3(0, 0, 0))
		_set_traps(true)
	else:
		stage = "meet"
		james.global_position = JAMES_FORK
		james.face(Vector3(0, 0, 0))
		_set_traps(false)


func _physics_process(delta: float) -> void:
	clock += delta
	if in_scene and cam_follow:
		var look := cam_follow.global_position + Vector3.UP * 1.3
		var want := view.global_transform.looking_at(look, Vector3.UP)
		view.global_basis = view.global_basis.slerp(want.basis, minf(1.0, delta * 1.2)).orthonormalized()
	if lever_until > 0.0 and clock >= lever_until:
		_release_lever()
	# Am Kampfende steht Leo starr (_hold_leo), James muss trotzdem weitermachen.
	var held := stage == "fight" and fight_final
	if in_scene or (not player.is_physics_processing() and not held):
		prompt.text = ""
		return
	var depth := -player.global_position.z
	match stage:
		"meet":
			if player.global_position.distance_to(james.global_position) < 4.5:
				_meet()
		"lead":
			_lead(delta)
		"alone":
			_alone(depth)
		"fight":
			_fight(delta)
	_update_prompt()
	if feather and feather.visible and player.global_position.distance_to(feather.global_position) < 1.6:
		feather.hide()
		sound(player.global_position, CHIME)
		GameState.unlock_note("james_trail")
		GameState.flash_event("Eine rote Feder, wie an James' Pfeilen. Seine Spur führt bergauf.", 4)


func _meet() -> void:
	stage = "talk"
	await _scene_begin()
	james.face(player.global_position)
	player.global_position = james.global_position + Vector3(0, 0.05, 3.0)
	_face_player(james.global_position)
	_cam(james.global_position + Vector3(2.6, 1.7, 3.6), james.global_position + Vector3(0, 1.4, 0.6))
	james.play("Talk")
	await _say("James", "„Leo?! Dem Himmel sei Dank, ein bekanntes Gesicht!“", 2.6)
	await _say("Leo", "„James! Du lebst! Ich dachte, das Meer hätte dich geholt.“", 2.6)
	james.play("Talk2")
	await _say("James", "„Ehrlich gesagt … ich weiß nicht, wie ich hergekommen bin. Alles seit dem Sturm ist weg.“", 3.4)
	await _say("James", "„Aber ich bin ein Stück vorausgegangen. Da hinten liegt eine alte Kammer, und dahinter ein Weg nach Jakulo, in die verlorene Stadt!“", 3.8)
	james.play("Idle")
	await _scene_end()
	var dialog := ChoiceDialog.new()
	add_child(dialog)
	dialog.ask("James folgen?", "James will dich durch den Gang zur Kammer führen. Du kannst ihm folgen oder allein gehen.", "Folgen", "Allein gehen")
	var follow: bool = await dialog.chosen
	dialog.queue_free()
	Decisions.choose_james(follow)
	GameState.pin_checkpoint("sk_gang", Vector3(0, 0.1, -10),
			[Decisions.JAMES_FOLLOWED, Decisions.JAMES_REFUSED])
	if follow:
		GameState.flash_message("James: „Gut. Bleib dicht hinter mir.“", 3)
		stage = "lead"
		route_index = 0
	else:
		GameState.flash_message("James: „Das ist ein Fehler. Du wirst schon sehen.“", 3)
		_set_traps(true)
		stage = "alone"


func _lead(delta: float) -> void:
	if hop_phase >= 0:
		_james_hop(delta)
		return
	if route_index >= ROUTE.size():
		# Er steht auf der Platte und wartet am Hebel auf den Spieler.
		james.face(player.global_position)
		james.play("Idle")
		_press_plate(true)
		if not spoken.has("plate"):
			spoken["plate"] = true
			GameState.flash_event("James: „Ich halte die Platte. Leg du den Hebel da drüben um, allein schaffe ich das nicht!“", 5)
		return
	var target: Vector3 = ROUTE[route_index]
	var gap := player.global_position.distance_to(james.global_position)
	# Er wartet, wenn der Spieler zurückbleibt, und geht weiter, wenn er aufschließt. Ist der
	# Spieler vorausgelaufen, geht er weiter (früher wartete er dann ewig auf ihn).
	var behind := -player.global_position.z < -james.global_position.z
	if gap > 7.0 and route_index > 0 and behind:
		james.play("Idle")
		james.turn_toward(player.global_position, delta)
		route_wait += delta
		if route_wait > 6.0:
			route_wait = -4.0
			GameState.flash_message("James: „Kommst du? Wir haben nicht ewig Zeit.“", 2.5)
		return
	var to := target - james.global_position
	to.y = 0.0
	if to.length() < 0.15:
		if ROUTE_LINES.has(route_index) and not spoken.has(route_index):
			spoken[route_index] = true
			GameState.flash_message(ROUTE_LINES[route_index], 4)
		route_index += 1
		return
	james.turn_toward(target, delta, 10.0)
	james.global_position += to.normalized() * minf(JamesNpc.WALK_SPEED * delta, to.length())
	# Über die Falltüren springt er (sie klappen nur unter dem Spieler weg).
	for i in PITS.size():
		var pit: Vector3 = PITS[i]
		var ahead := james.global_position.z - pit.z
		if not hopped.has(i) and absf(james.global_position.x - pit.x) < 2.0 and ahead > 0.0 and ahead <= HOP_START:
			hopped[i] = true
			hop_dir = Vector3(0, 0, -1)
			_start_hop_phase(0)
			return
	james.play("Walk", 0.12)


func _start_hop_phase(index: int) -> void:
	hop_phase = index
	hop_time = 0.0
	if index >= HOP_PHASES.size():
		hop_phase = -1
		james.global_position.y = 0.0
		if james.anim:
			james.anim.speed_scale = 1.0
		james.play("Walk", 0.2)
		return
	if index == 0:
		james.play_from("Hop", HOP_PHASES[0][0], 0.12)
	if james.anim:
		james.anim.speed_scale = HOP_PHASES[index][2]


## Ein Sprung: Die Figur hebt die Animation selbst, der Weg nach vorn und etwas Höhe kommen von hier.
func _james_hop(delta: float) -> void:
	var phase: Array = HOP_PHASES[hop_phase]
	var length: float = (phase[1] - phase[0]) / phase[2]
	var step := minf(delta, length - hop_time)
	hop_time += step
	james.turn_toward(james.global_position + hop_dir, delta, 14.0)
	james.global_position += hop_dir * (phase[3] * step / length)
	james.global_position.y = sin(hop_time / length * PI) * 0.3 if hop_phase == 1 else 0.0
	if hop_time >= length - 0.0001:
		_start_hop_phase(hop_phase + 1)


func _alone(depth: float) -> void:
	if james.visible and depth > 26.0:
		james.hide()
	if james.visible:
		james.face(player.global_position)
	if log_page and log_page.visible and player.global_position.distance_to(log_page.global_position) < 1.7:
		log_page.hide()
		sound(player.global_position, CHIME)
		GameState.unlock_note("captain_log_2")
		GameState.flash_event("Die zweite Hälfte der Logbuchseite des Kapitäns! (Buch)", 4)
	if depth > CHAMBER_START + 5.0:
		_ambush()


# ---------- Gefolgt: der Schalter ----------

func _trap_scene() -> void:
	stage = "trap"
	await _scene_begin()
	player.global_position = LEVER_POS + Vector3(0.9, 0.05, 1.0)
	_face_player(LEVER_POS)
	james.global_position = PLATE_POS
	james.face(LEVER_POS)
	_cam(Vector3(0.5, 2.3, -93.5), Vector3(0, 1.0, -100.5))
	_tween_lever(true, 0.35)
	sound(LEVER_POS, STONE)
	await _wait(0.4)
	_move(gate, "position:y", 3.45, 0.5)
	sound(gate.position, STONE, 0.0)
	await _say("", "Die Tür ruckelt ein Stück nach oben …", 1.4)
	await _say("James", "„Ja! Halt ihn fest, genau so …“", 1.6)
	james.play("Sneak")
	var behind := player.global_position + Vector3(1.0, 0, 1.2)
	james.face(behind)
	await _move(james, "global_position", behind, 1.6)
	james.face(player.global_position)
	james.play("Idle")
	james.club.visible = true
	await _say("James", "„Tut mir leid, alter Freund. Eigentlich nicht.“", 1.8)
	await _wait(_james_swing())
	await _knock_out()
	await _cage_scene(true)


# ---------- Allein: Hinterhalt und Kampf ----------

func _ambush() -> void:
	stage = "fight_intro"
	await _scene_begin()
	var drop := Vector3(0, 0, -90)
	james.show()
	james.global_position = drop + Vector3(0, 3.2, 0)
	james.face(player.global_position)
	_cam(drop + Vector3(3.2, 1.7, 4.2), drop + Vector3(0, 1.5, 0))
	james.play("Jump")
	await _move(james, "global_position", drop, 0.55)
	sound(drop, STONE, -2.0)
	james.play("Talk")
	james.club.visible = true
	await _say("James", "„Du hättest auf mich hören sollen, Leo.“", 2.4)
	await _say("Leo", "„Was soll der Knüppel, James?“", 1.8)
	await _say("James", "„Das wirst du gleich merken.“", 1.6)
	james.play("Idle")
	await _scene_end()
	stage = "fight"
	fight_time = 0.0
	fight_hits = 0
	fight_final = false
	final_strike = false
	final_time = 0.0
	james_state = "approach"
	james_timer = 0.0
	james.add_to_group("kick_target")
	james_body = _solid(james.global_position + Vector3.UP * 0.9, Vector3(0.7, 1.8, 0.7))
	_drop_fight_grate()
	GameState.flash_event("Wehr dich! Treten: %s · Ausweichen: %s" % [GameState.action_label("kick"), GameState.action_label("dodge")], 4)


## Fallgitter im Kammereingang, solange gekämpft wird. Sonst landet Leo durch James' Rückstöße
## (oder auf der Flucht) im Gang, wohin James nicht folgt, und der Kampf endet nie.
func _drop_fight_grate() -> void:
	fight_grate = _solid(Vector3(0, 2.2, -CHAMBER_START - 0.6), Vector3(4.8, 4.4, 0.3))
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.2, 0.17, 0.15)
	iron.metallic = 0.6
	iron.roughness = 0.6
	var bars := Node3D.new()
	fight_grate.add_child(bars)
	for i in 13:
		_grate_bar(bars, Vector3(-2.28 + i * 0.38, 0, 0), Vector3(0.07, 4.4, 0.07), iron)
	for y in [-1.6, -0.2, 1.2]:
		_grate_bar(bars, Vector3(0, y, 0), Vector3(4.8, 0.09, 0.05), iron)
	bars.position.y = 4.4
	bars.create_tween().tween_property(bars, "position:y", 0.0, 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	sound(fight_grate.position, STONE, 2.0)


func _grate_bar(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	var bar := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	box.material = mat
	bar.mesh = box
	bar.position = pos
	parent.add_child(bar)


func _fight(delta: float) -> void:
	fight_time += delta
	james_timer += delta
	james_hit_lock = maxf(james_hit_lock - delta, 0.0)
	var to := player.global_position - james.global_position
	to.y = 0.0
	var dist := to.length()
	match james_state:
		"approach":
			james.turn_toward(player.global_position, delta, 8.0)
			if dist > 1.9 and final_time < FINAL_LIMIT:
				james.play("Run")
				var step := to.normalized() * minf(JamesNpc.RUN_SPEED * delta, dist - 1.8)
				james.global_position = _inside_chamber(james.global_position + step)
			else:
				james.play("Idle")
				if james_timer > 0.08 or fight_final:
					james_state = "windup"
					james_timer = 0.0
					swing_impact = _james_swing(FINAL_SWING_SPEED if fight_final else FIGHT_SWING_SPEED)
		"windup":
			# Bis kurz vor dem Einschlag dreht er sich noch mit, danach nicht mehr (ausweichen!).
			if james_timer < swing_impact - 0.3:
				james.turn_toward(player.global_position, delta, 5.0)
			if james_timer >= swing_impact:
				james_state = "strike"
				james_timer = 0.0
				_james_swing_hits(to, dist)
		"strike":
			if james_timer > 0.25:
				james_state = "recover"
				james_timer = 0.0
				if james.anim:
					james.anim.speed_scale = 1.0
				james.pose(JamesNpc.POSE_REST, 0.3)
				james.play("Idle", 0.35)
		"recover":
			if james_timer > FIGHT_RECOVER:
				james_state = "approach"
				james_timer = 0.0
		"stagger":
			if james_timer > 1.0:
				if james.anim:
					james.anim.speed_scale = 1.0
				james_state = "approach"
				james_timer = 0.0
	if stage != "fight":
		return   # der Schlag eben war der letzte (_finisher_hit)
	james_body.global_position = james.global_position + Vector3.UP * 0.9
	if fight_final:
		final_time += delta
		_hold_leo(delta)
	elif fight_time >= FIGHT_TIME and not final_strike:
		# Ohne drei Treffer: Der nächste Schlag, der sitzt, beendet den Kampf.
		final_strike = true
		GameState.flash_message("James: „Jetzt reicht's.“", 1.6)


## Nach dem dritten Treffer: Leo steht starr da (keine Steuerung), sobald sein Tritt zu Ende ist.
func _hold_leo(delta: float) -> void:
	# Die Kamera schwenkt schräg hinter Leo, damit man James kommen und zuschlagen sieht.
	var pivot := player.get_node("CameraPivot") as Node3D
	var gap := james.global_position - player.global_position
	var weight := 1.0 - exp(-4.0 * delta)
	pivot.global_rotation.y = lerp_angle(pivot.global_rotation.y, atan2(gap.x, gap.z) + 0.6, weight)
	var arm := pivot.get_node("SpringArm3D") as Node3D
	arm.rotation.x = lerp_angle(arm.rotation.x, -0.2, weight)
	player.stagger_left = maxf(player.stagger_left, 0.5)
	var kick := player.get_node_or_null("Tritt")
	if (kick and kick.get("kicking")) or not player.is_on_floor() or not player.is_physics_processing():
		return
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	player.reset_to_idle()
	_face_player(james.global_position)



## Startet den Knüppelschlag und gibt zurück, wie lange es bis zum Einschlag dauert.
## Mit dem Meshy-Hammerschlag (Einschlag bei 1,45 s, Start ab 0,55 s), sonst mit der Armhaltung.
## speed > 1 macht den Schlag schneller (im Kampf).
func _james_swing(speed := 1.0) -> float:
	james.club.visible = true
	if james.has_clip("Swing"):
		james.pose(JamesNpc.POSE_REST, 0.0)
		james.play_from("Swing", 0.55, 0.1)
		if james.anim:
			james.anim.speed_scale = speed
		get_tree().create_timer(0.7 / speed).timeout.connect(func() -> void: sound(james.global_position, WHOOSH, -4.0))
		return 0.9 / speed
	james.pose(JamesNpc.POSE_RAISED, 0.4 / speed)
	get_tree().create_timer(0.6 / speed).timeout.connect(func() -> void:
		james.pose(JamesNpc.POSE_STRUCK, 0.15 / speed)
		sound(james.global_position, WHOOSH, -4.0))
	return 0.75 / speed


func _james_swing_hits(to: Vector3, dist: float) -> void:
	if fight_final:
		_finisher_hit(to)   # Leo steht starr: Der Schlag sitzt immer.
		return
	var forward := james.global_basis.z
	forward.y = 0.0
	var reach := 3.2 if final_strike else 2.6
	if dist > reach or forward.normalized().dot(to.normalized()) < 0.3:
		return
	if player.has_method("is_dodging") and player.is_dodging():
		return
	if GameState.try_block(player, james.global_position):
		return
	if final_strike:
		_finisher_hit(to)
		return
	# Kein Leben weg: Der Kampf ist nicht zu gewinnen, aber man soll nicht glauben, man hätte versagt.
	player.stagger(to.normalized() * 6.0, 0.45)
	GameState.flash_message("James trifft dich!", 1.0)


## Tritt des Spielers (kick_attack.gd ruft das an allem in der Gruppe "kick_target" auf).
func james_kicked(from: Vector3) -> void:
	if stage != "fight" or james_hit_lock > 0.0:
		return
	if fight_final:
		return
	james_hit_lock = 0.6
	fight_hits += 1
	GameState.set_flag(Decisions.JAMES_WOUNDED)
	var away := james.global_position - from
	away.y = 0.0
	if james_push:
		james_push.kill()
	james_push = create_tween()
	james_push.tween_property(james, "global_position", _inside_chamber(james.global_position + away.normalized() * 1.4), 0.3)
	james.pose(JamesNpc.POSE_REST, 0.15)
	james.play_from("Hit")
	james_state = "stagger"
	james_timer = 0.0
	var lines := ["James: „Na warte!“", "James: „Das wirst du bereuen!“", "James: „Genug gespielt!“"]
	GameState.flash_message("Treffer! " + lines[mini(fight_hits - 1, lines.size() - 1)], 1.6)
	if fight_hits >= FIGHT_HITS:
		# Dritter Treffer: Leo erstarrt, James fängt sich, kommt heran und schlägt ihn nieder.
		fight_final = true
		final_time = 0.0
		james.remove_from_group("kick_target")


## Der Schlag, der Leo niederstreckt: Treffer, kurze Zeitlupe, er geht zu Boden, Weiß, Schwarz.
func _finisher_hit(to: Vector3) -> void:
	stage = "fight_end"
	if fight_grate:
		fight_grate.queue_free()
		fight_grate = null
	james.remove_from_group("kick_target")
	if james_body:
		james_body.queue_free()
		james_body = null
	sound(player.global_position, STONE, 2.0)
	# Aus der Starre lösen, sonst kann er nicht umfallen.
	player.set_physics_process(true)
	if player.has_method("knock_down"):
		player.knock_down(to.normalized() * 4.0)
	GameState.show_message("")
	Engine.time_scale = 0.35
	var overlay := CanvasLayer.new()
	overlay.layer = 16
	add_child(overlay)
	var flash := ColorRect.new()
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.color = Color(1, 1, 1, 0.0)
	overlay.add_child(flash)
	var fade := create_tween().set_ignore_time_scale()
	fade.tween_property(flash, "color", Color(1, 1, 1, 0.8), 0.06)
	fade.tween_property(flash, "color", Color(1, 1, 1, 0.0), 0.25)
	await get_tree().create_timer(0.35, true, false, true).timeout
	Engine.time_scale = 1.0
	# Erst schwarz, wenn Leo wirklich am Boden liegt (knockdown.gd, FALL_TIME).
	await get_tree().create_timer(1.15).timeout
	fade = create_tween().set_ignore_time_scale()
	fade.tween_property(flash, "color", Color(0, 0, 0, 1), 0.45)
	await fade.finished
	if james.anim:
		james.anim.speed_scale = 1.0
	await _scene_begin()
	black.color = Color(0, 0, 0, 1)
	overlay.queue_free()
	await _wait(1.0)
	await _cage_scene(false)


func _end_fight() -> void:
	# Nur noch für Vorschau/Tests: beendet den Kampf sofort mit dem Gegenschlag.
	fight_final = true
	_finisher_hit(player.global_position - james.global_position)


# ---------- Käfig ----------

## Kurzer weißer Blitz beim Treffer, vor dem Schwarz.
func _flash_white() -> void:
	if black == null:
		return
	black.color = Color(1, 1, 1, 0.85)
	black.create_tween().tween_property(black, "color", Color(0, 0, 0, 1), 0.08)


func _knock_out() -> void:
	sound(player.global_position, STONE, 2.0)
	if player.has_method("knock_down"):
		player.knock_down(Vector3.ZERO)
	black.color.a = 1.0
	await _wait(1.2)


## Unschärfe der Szenenkamera (0 = scharf): benommen aufwachen.
func _blur(amount: float, seconds: float) -> void:
	if view.attributes == null:
		var attrs := CameraAttributesPractical.new()
		attrs.dof_blur_far_enabled = true
		attrs.dof_blur_far_distance = 0.6
		attrs.dof_blur_far_transition = 2.0
		attrs.dof_blur_near_enabled = false
		view.attributes = attrs
	var attrs := view.attributes as CameraAttributesPractical
	if amount <= 0.0 and (skipping or seconds <= 0.0):
		view.attributes = null
		return
	var tween := create_tween()
	tween.tween_property(attrs, "dof_blur_amount", amount, 0.0 if skipping else seconds)
	if amount <= 0.0:
		tween.tween_callback(func() -> void: view.attributes = null)


## Kamera im Käfig (Kopf des Spielers), Blick folgt `target`.
func _cage_view(pos: Vector3, target: Node3D) -> void:
	view.global_position = pos
	view.fov = 58.0
	view.look_at(target.global_position + Vector3.UP * 1.3)
	cam_follow = target


func _cage_scene(followed: bool) -> void:
	stage = "cage_scene"
	# Hinter dem Schwarzbild: Spieler in den Käfig, Tür zu, James davor.
	_tween_lever(false, 0.0)
	lever_until = -1.0
	gate.position.y = 3.0
	door_open = false
	_press_plate(false)
	pusher.release()
	james.club.visible = false
	james.pose(JamesNpc.POSE_REST, 0.0)
	player.global_position = CAGE_POS + Vector3(-0.4, 0.05, 0.3)
	_face_player(CAGE_POS + Vector3(5, 0, 0))
	player.reset_physics_interpolation()
	# Die Szene ist aus den Augen des Spielers: seine Figur wäre der Kamera im Weg.
	player.visuals.hide()
	var outside := CAGE_POS + Vector3(2.9, 0, 0.4)
	james.global_position = outside
	james.face(CAGE_POS)
	james.play("Idle")
	_set_crate(CRATE_START)
	# Aufwachen: lange schwarz, dann blinzeln (hell, wieder dunkel), alles verschwommen,
	# der Blick liegt schief auf dem Boden und richtet sich langsam auf.
	_cage_view(WAKE_LYING, james)
	view.rotate_object_local(Vector3.FORWARD, 0.45)
	_blur(0.22, 0.0)
	await _wait(2.4)
	await _say("Leo", "„…“", 1.6)
	_fade(0.55, 1.4)
	await _wait(1.6)
	_fade(0.95, 0.7)
	await _wait(1.0)
	_fade(0.3, 1.6)
	await _say("Leo", "„Wo … bin ich?“", 2.0)
	_fade(0.75, 0.6)
	await _wait(0.8)
	_fade(0.0, 2.4)
	_blur(0.08, 3.0)
	await _move(view, "global_position", WAKE_SITTING, 3.0 if not skipping else 0.0)
	await _say("Leo", "„Mein Kopf … James?“", 2.2)
	_blur(0.0, 2.0)
	james.play("Talk")
	if followed:
		await _say("James", "„Du hast mir vertraut. Wie immer.“", 2.4)
	else:
		await _say("James", "„Du hast mir nie getraut. Hat dir auch nichts gebracht.“", 2.8)
	await _say("James", "„Das mit dem Gedächtnis? Gespielt. Ich weiß sehr genau, wie ich hergekommen bin.“", 3.4)
	await _say("James", "„Ich habe das Schiff auf die Klippen gesteuert. Ein Dreh am Kompass, mehr brauchte es nicht.“", 3.6)
	await _say("James", "„Und der Kapitän hat zu viel herausgefunden. Ein Pfeil, und er war still.“", 3.2)
	await _say("Leo", "„Warum, James? Wir waren Freunde!“", 2.2)
	james.play("Talk2")
	await _say("James", "„Freunde? Du warst immer der Held, Leo. Jede Expedition, jede Zeitung, jeder Trinkspruch galt dir.“", 3.8)
	await _say("James", "„Ich habe die Karten gelesen und die Routen gefunden. Und wer bekam die Anerkennung? Du. Immer du.“", 3.8)
	await _say("James", "„Diesmal nicht. Jakulo gehört mir.“", 2.4)
	james.play("Walk")
	var at_chest := CHEST_POS + Vector3(-1.3, 0, 0)
	james.face(at_chest)
	await _move(james, "global_position", at_chest, 2.4 if not skipping else 0.0)
	james.face(CHEST_POS)
	james.play("Idle")
	GameState.take_gear(0.5 if followed else 0.0)
	sound(CHEST_POS, STONE, -4.0)
	if followed:
		await _say("James", "„Deine Ausrüstung kommt in die Truhe. Und die Münzen nehme ich als Lohn für die Führung.“", 3.6)
	else:
		await _say("James", "„Deine Ausrüstung kommt in die Truhe. Den Schlüssel? Gibt es nicht. Nur ein Zahlenschloss.“", 3.6)
	# Er schiebt die Kiste auf die Platte, legt den Hebel um, tritt die Kiste weg und geht.
	# Alles vom Gitter aus gesehen: Der Spieler steht auf und schaut ihm nach.
	_cage_view(CAGE_POS + Vector3(1.35, 1.62, 1.0), james)
	james.play("Walk")
	var push_from := CRATE_START + (CRATE_START - PLATE_POS).normalized() * 1.1
	james.face(push_from)
	await _move(james, "global_position", push_from, 2.0)
	james.face(PLATE_POS)
	james.play("Push")
	_move(crate, "global_position", PLATE_POS, 3.0)
	await _move(james, "global_position", PLATE_POS + (CRATE_START - PLATE_POS).normalized() * 1.1, 3.0)
	_press_plate(true)
	james.play("Walk")
	await _move(james, "global_position", LEVER_POS + Vector3(0.9, 0, 1.0), 1.6)
	james.face(LEVER_POS)
	_tween_lever(true, 0.35)
	sound(LEVER_POS, STONE)
	await _move(gate, "position:y", 9.0, DOOR_TIME)
	# Am Hebel steht er hinter der vorderen Säule: aus der hinteren Käfigecke sieht man ihn.
	_cage_view(CAGE_POS + Vector3(-1.2, 1.62, -1.2), james)
	james.play("Idle")
	james.face(CAGE_POS)
	await _say("James", "„Ich hoffe, du verrottest hier drin, Leo.“", 2.6)
	james.play("Walk")
	await _move(james, "global_position", PLATE_POS + Vector3(-0.9, 0, 0.6), 1.0)
	sound(PLATE_POS, WHOOSH, -2.0)
	_move(crate, "global_position", CRATE_KICKED, 0.7)
	_press_plate(false)
	await _move(james, "global_position", Vector3(0, 0, -108), 1.6)
	james.hide()
	_tween_lever(false, 0.3)
	await _move(gate, "position:y", 3.0, DOOR_TIME)
	sound(gate.position, STONE, 0.0)
	_set_crate(CRATE_KICKED)
	cam_follow = null
	_blur(0.0, 0.0)
	player.visuals.show()
	GameState.set_flag("sk_captured")
	GameState.unlock_note("james_confession")
	await _scene_end()
	stage = "cage"
	GameState.flash_event("Gefangen! Sieh dich im Käfig genau um. (%s)" % _interact_label(), 4)


func _open_bars(instant := false) -> void:
	for i in loose_bars.size():
		var bar := loose_bars[i]
		var lean := Vector3(0, 0, (1 if i >= loose_bars.size() / 2 else -1) * 0.5)
		if instant:
			bar.rotation = lean
		else:
			create_tween().tween_property(bar, "rotation", lean, 0.5).set_trans(Tween.TRANS_BACK)
	var gap := bars_body.get_node_or_null("Luecke")
	if gap:
		gap.queue_free()


# ---------- Interaktion ----------

class Spot:
	var pos: Vector3
	var radius: float
	var label: Callable
	var action: Callable


func _spots() -> Array[Spot]:
	var list: Array[Spot] = []
	if stage == "lead" and route_index >= ROUTE.size():
		list.append(_spot(LEVER_POS, 1.9, func() -> String: return "Hebel umlegen", _trap_scene))
	if stage in ["cage", "free"]:
		if not GameState.has_flag("sk_rib_found"):
			list.append(_spot(STRAW_POS, 1.3, func() -> String: return "Knochen durchsuchen", _search_bones))
		if not GameState.has_flag("sk_bolt_found"):
			list.append(_spot(CHAIN_POS, 1.0, _chain_label, _pull_chain))
		list.append(_spot(Vector3(SCRATCH_POS.x + 0.6, 0, SCRATCH_POS.z), 1.0, func() -> String: return "Kratzer ansehen", _read_scratches))
		if not GameState.has_flag("sk_bars_open"):
			list.append(_spot(CAGE_POS + Vector3(CAGE_SIZE / 2 - 0.5, 0, 0), 1.0, func() -> String: return "Lose Gitterstangen", _pry_bars))
	if stage == "free":
		if not GameState.has_flag("sk_gear_back"):
			list.append(_spot(CHEST_POS, 1.8, func() -> String: return "Zahlenschloss", _open_chest))
		if pusher.active:
			list.append(_spot(player.global_position, 99.0, func() -> String: return "Kiste loslassen", _release_crate))
		else:
			list.append(_spot(crate.global_position, 1.6, func() -> String: return "Kiste schieben", _grab_crate))
			if lever_until < 0.0:
				list.append(_spot(LEVER_POS, 1.9, func() -> String: return "Hebel umlegen", _pull_lever))
	return list


func _spot(pos: Vector3, radius: float, label: Callable, action: Callable) -> Spot:
	var spot := Spot.new()
	spot.pos = pos
	spot.radius = radius
	spot.label = label
	spot.action = action
	return spot


func _nearest_spot() -> Spot:
	var best: Spot
	var best_dist := INF
	for spot in _spots():
		var flat := spot.pos - player.global_position
		flat.y = 0.0
		var d := flat.length()
		if d < spot.radius and d < best_dist:
			best = spot
			best_dist = d
	return best


func _update_prompt() -> void:
	var spot := _nearest_spot()
	if spot == null:
		prompt.text = ""
		return
	prompt.text = "%s  %s" % [_interact_label(), spot.label.call()]
	prompt.global_position = player.global_position + Vector3.UP * 2.3 if pusher.active else spot.pos + Vector3.UP * 1.9


func _unhandled_input(event: InputEvent) -> void:
	# Beim Schieben steht die Spielerphysik still: Benutzen lässt die Kiste dann los.
	if in_scene or not event.is_action_pressed("interact") or GameState.ui_just_closed() \
			or not (player.is_physics_processing() or pusher.active):
		return
	var spot := _nearest_spot()
	if spot:
		get_viewport().set_input_as_handled()
		spot.action.call()


func _interact_label() -> String:
	var key := GameState.action_label("interact")
	return key + " kurz" if GameState.using_gamepad else key


func _search_bones() -> void:
	GameState.set_flag("sk_rib_found")
	GameState.add_item("brittle_rib")
	if bone_prop:
		bone_prop.hide()
	sound(STRAW_POS, CHIME, -8.0)
	GameState.flash_event("Zwischen den Knochen steckt eine lange Rippe. Taugt sie als Hebel?", 3)


func _chain_label() -> String:
	return "An der Kette reißen" if GameState.has_flag("sk_rib_broken") else "Fußkette"


func _pull_chain() -> void:
	if not GameState.has_flag("sk_rib_broken"):
		sound(CHAIN_POS, STONE, -12.0)
		GameState.flash_message("Eine schwere Fußkette, mit einem Eisenbolzen im Boden verankert.", 3)
		return
	chain_pulls += 1
	sound(CHAIN_POS, STONE, -4.0)
	if chain_bolt:
		var shake := create_tween()
		shake.tween_property(chain_bolt, "rotation:z", 0.25 * chain_pulls, 0.08)
		shake.tween_property(chain_bolt, "position:y", chain_bolt.position.y + 0.03, 0.08)
	if chain_pulls < CHAIN_PULLS:
		GameState.flash_message(["Der rostige Bolzen knirscht im Stein …", "Er gibt ein Stück nach. Noch einmal!"][chain_pulls - 1], 2)
		return
	GameState.set_flag("sk_bolt_found")
	GameState.add_item("iron_bolt")
	if chain_bolt:
		chain_bolt.hide()
	sound(CHAIN_POS, CHIME)
	GameState.flash_event("Der Eisenbolzen reißt aus dem Boden. Der hält was aus!", 3)


func _read_scratches() -> void:
	GameState.flash_event("In den Stein geritzt: vier Striche, zwei Striche, sieben Striche.\nDarunter ein kleines Schloss.", 5)
	GameState.unlock_note("sk_numbers")


func _pry_bars() -> void:
	if GameState.has_item("iron_bolt"):
		GameState.use_item("iron_bolt")
		GameState.set_flag("sk_bars_open")
		stage = "free"
		sound(CAGE_POS, STONE)
		_open_bars()
		GameState.flash_event("Mit dem Eisenbolzen hebelst du die Stangen auseinander. Raus hier!", 3)
	elif GameState.has_item("brittle_rib"):
		GameState.use_item("brittle_rib")
		GameState.set_flag("sk_rib_broken")
		sound(CAGE_POS, WHOOSH, -4.0)
		GameState.flash_event("Knack! Die Rippe bricht entzwei. Du brauchst etwas aus Eisen.", 4)
	else:
		GameState.flash_message("Zwei Stangen sitzen locker. Mit bloßen Händen bekommst du sie nicht auseinander.", 3)


func _open_chest() -> void:
	var lock := CodeLock.new()
	add_child(lock)
	lock.ask(CODE)
	var opened: bool = await lock.closed
	lock.queue_free()
	if not opened:
		return
	GameState.return_gear()
	GameState.set_flag("sk_gear_back")
	sound(CHEST_POS, CHIME)
	GameState.flash_event("Die Truhe springt auf. Deine Ausrüstung ist wieder da!", 3)


func _grab_crate() -> void:
	if pusher.grab():
		_press_plate(false)


func _release_crate() -> void:
	pusher.release()


## Rutscht die geschobene Kiste nah an die Platte, rastet sie ein und drückt sie.
func _crate_moved() -> void:
	var off := Vector2(crate.global_position.x - PLATE_POS.x, crate.global_position.z - PLATE_POS.z)
	if off.length() < 0.45:
		pusher.release()
		_set_crate(PLATE_POS)
		_press_plate(true)
		sound(PLATE_POS, STONE, -6.0)
		GameState.flash_message("Die Platte senkt sich unter der Kiste.", 2)
	else:
		_press_plate(false)


func _set_crate(pos: Vector3) -> void:
	crate.global_position = Vector3(pos.x, 0.0, pos.z)
	crate.global_rotation = Vector3.ZERO
	(crate.get_node("Form") as CollisionShape3D).disabled = false


func _pull_lever() -> void:
	if not GameState.has_flag("sk_gear_back"):
		GameState.flash_message("Ohne deine Ausrüstung gehst du nirgendwohin. Erst die Truhe.", 3)
		return
	_tween_lever(true, 0.35)
	sound(LEVER_POS, STONE)
	lever_until = clock + LEVER_HOLD
	if _plate_weighted():
		door_open = true
		create_tween().tween_property(gate, "position:y", 9.0, DOOR_TIME)
		GameState.flash_event("Die Tür geht auf! Schnell, bevor der Hebel zurückspringt.", 3)
	else:
		GameState.flash_message("Die Tür rührt sich nicht. Die Platte rechts braucht Gewicht.", 3)


func _release_lever() -> void:
	# Steht der Spieler unter dem Tor, wartet es, bis er durch ist (sonst schöbe es sich in ihn).
	if door_open and _in_doorway(player.global_position):
		lever_until = clock + 0.4
		return
	lever_until = -1.0
	_tween_lever(false, 0.3)
	sound(LEVER_POS, STONE, -6.0)
	if door_open:
		door_open = false
		create_tween().tween_property(gate, "position:y", 3.0, DOOR_TIME)


func _in_doorway(pos: Vector3) -> bool:
	return absf(pos.x) < 2.6 and absf(pos.z + CHAMBER_END) < 1.4


func _plate_weighted() -> bool:
	if pusher.active:
		return false
	return Vector2(crate.global_position.x - PLATE_POS.x, crate.global_position.z - PLATE_POS.z).length() < 0.3


func _press_plate(down: bool) -> void:
	plate.position.y = -0.06 if down else 0.0


func _tween_lever(down: bool, time: float) -> void:
	var tilt := Vector3(0.62, 0, 0) if down else Vector3(-0.62, 0, 0)
	if time <= 0.0:
		lever_arm.rotation = tilt
	else:
		create_tween().tween_property(lever_arm, "rotation", tilt, time)


func _set_traps(on: bool) -> void:
	for trap in traps:
		trap.set("active", on)
	if log_page:
		log_page.visible = on and not GameState.has_note("captain_log_2")


func _inside_chamber(pos: Vector3) -> Vector3:
	var out := Vector3(clampf(pos.x, -CHAMBER_HALF + 1.2, CHAMBER_HALF - 1.2), pos.y,
		clampf(pos.z, -CHAMBER_END + 2.4, -CHAMBER_START - 2.0))
	# Nicht in den Käfig hinein.
	var cage := Vector2(out.x - CAGE_POS.x, out.z - CAGE_POS.z)
	if absf(cage.x) < CAGE_SIZE / 2 + 0.6 and absf(cage.y) < CAGE_SIZE / 2 + 0.6:
		out.x = CAGE_POS.x + CAGE_SIZE / 2 + 0.7
	return out


func _face_player(target: Vector3) -> void:
	var flat := target - player.global_position
	if "visuals" in player and Vector2(flat.x, flat.z).length() > 0.01:
		player.visuals.global_rotation.y = atan2(flat.x, flat.z)


# ---------- Cutscene-Werkzeug ----------
# Szenen sind hier async Funktionen. Überspringen (X halten) setzt `skipping`: Dann kehren
# alle Wartezeiten sofort zurück und Bewegungen springen ans Ziel, die Szene läuft bis zum
# Ende durch und hinterlässt denselben Zustand wie ohne Überspringen.

func _scene_begin() -> void:
	in_scene = true
	skipping = false
	prompt.text = ""
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO
	if player.has_method("reset_to_idle"):
		player.reset_to_idle()
	GameState.show_message("")
	view.make_current()
	scene_ui = CanvasLayer.new()
	scene_ui.layer = 15
	add_child(scene_ui)
	for top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		bar.custom_minimum_size = Vector2(0, 90)
		if not top:
			bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
		scene_ui.add_child(bar)
	black = ColorRect.new()
	black.color = Color(0, 0, 0, 0)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	scene_ui.add_child(black)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.offset_bottom = -108.0
	box.alignment = BoxContainer.ALIGNMENT_END
	scene_ui.add_child(box)
	speaker_label = _caption(26, Color(1.0, 0.85, 0.45))
	text_label = _caption(30, Color.WHITE)
	box.add_child(speaker_label)
	box.add_child(text_label)
	var skip := preload("res://scripts/cutscene_skip.gd").new()
	skip.requested.connect(func() -> void: skipping = true)
	scene_ui.add_child(skip)
	await get_tree().process_frame


func _scene_end() -> void:
	if scene_ui:
		scene_ui.queue_free()
		scene_ui = null
	chase.make_current()
	player.set_physics_process(true)
	in_scene = false
	skipping = false


func _caption(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 10)
	return label


func _say(who: String, text: String, seconds: float) -> void:
	if speaker_label:
		speaker_label.text = who
		text_label.text = text
	await _wait(maxf(seconds, 0.0 if skipping else VoiceOver.play(text) + 0.25))
	if skipping:
		VoiceOver.stop()
	if speaker_label:
		speaker_label.text = ""
		text_label.text = ""


func _wait(seconds: float) -> void:
	var left := seconds
	while left > 0.0 and not skipping:
		await get_tree().process_frame
		left -= get_process_delta_time()


## Bewegt eine Eigenschaft weich zum Ziel und wartet, bis sie da ist (beim Überspringen sofort).
func _move(node: Object, property: String, value: Variant, seconds: float) -> void:
	if skipping or seconds <= 0.0:
		node.set_indexed(property, value)
		return
	var tween := create_tween()
	tween.tween_property(node, property, value, seconds)
	while tween.is_running():
		if skipping:
			tween.kill()
			node.set_indexed(property, value)
			return
		await get_tree().process_frame


func _cam(pos: Vector3, look: Vector3) -> void:
	view.global_position = pos
	view.look_at(look)
	view.fov = 50.0


func _fade(alpha: float, seconds: float) -> void:
	if black:
		create_tween().tween_property(black, "color:a", alpha, 0.0 if skipping else seconds)


# ---------- Bau: Höhle ----------

## Wandstück der Vorkammer: Meshy-Bruchsteinmauer, sonst die Tempelwand.
const STONE_WALL_ASSET := "res://assets/props/stone_wall.glb"
const RUBBLE_ASSET := "props/stone_rubble"


func _cave_wall(x: float, distance: float, yaw := 0.0, width := 4.0) -> void:
	if not ResourceLoader.exists(STONE_WALL_ASSET):
		_wall(x, distance, yaw, false, width)
		return
	var body := _solid(Vector3(x, 4, -distance), Vector3(width, 8, 0.8))
	body.rotation.y = yaw
	var scene := load(STONE_WALL_ASSET) as PackedScene
	# Zwei Lagen übereinander (je 4 m hoch), Vorder- und Rückseite.
	for y in [0.0, 4.0]:
		for turn in [0.0, PI]:
			var part := _fitted(scene, AABB(Vector3(-width / 2 - 0.05, 0, -0.4), Vector3(width + 0.1, 4.05, 0.8)),
				Vector3(0, y - 4.0, 0), 0.0, body, turn)
			_dim(part)


func _build_cave() -> void:
	# Vorkammer am Ausgang der Mine: Steinboden, Bruchsteinmauern, Steindecke.
	# 12 m breit (x = -6 bis 6), von z = 4 bis zum Gang bei z = -20.
	for x in [-4.0, 0.0, 4.0]:
		for d in [-2.0, 2.0, 6.0, 10.0, 14.0, 18.0]:
			_floor(x, d)
	for d in [-2.0, 2.0, 6.0, 10.0, 14.0, 18.0]:
		_roof(d, 13.0, 4.0)
	for x in [-4.0, 0.0, 4.0]:
		_cave_wall(x, -4.4)
	for side in [-1, 1]:
		for d in [-2.0, 2.0, 6.0, 10.0, 14.0, 18.0]:
			_cave_wall(side * 6.4, d, PI / 2)
		# Stirnwand neben dem Gang (der Gang ist 4 m breit, x = -2 bis 2).
		_cave_wall(side * 4.25, 20.4, 0.0, 4.5)
		# Zwei Säulen und Jademasken wie im Tempel, damit die Kammer dazugehört.
		_pillar(Vector3(side * 4.6, 0, -4.0))
		_solid(Vector3(side * 4.6, 4, -4.0), Vector3(1.35, 8, 1.35))
		_jade_mask(Vector3(side * 5.95, 3.4, -10.0), -side * PI / 2)
	# Geröll aus eingestürzten Blöcken (Meshy) statt Erdbrocken.
	if ResourceLoader.exists("res://assets/" + RUBBLE_ASSET + ".glb"):
		for spot in [[Vector3(-4.3, 0, 2.6), 1.3, 0.6], [Vector3(4.6, 0, -8.5), 1.1, 2.2], [Vector3(-4.6, 0, -17.6), 1.0, -0.8]]:
			prop(RUBBLE_ASSET, spot[0], spot[1], spot[2])
			_solid(spot[0] + Vector3.UP * 0.5, Vector3(1.6, 1.0, 1.6))
	else:
		for spot in [Vector3(-4.3, 0, 2.6), Vector3(4.6, 0, -8.5), Vector3(-4.6, 0, -17.6)]:
			prop("props/cave_boulders", spot, 0.8, rng.randf() * TAU)
	prop("props/mine_cart", Vector3(-4.2, 0, -1.0), 1.3, 0.4)
	# James' Lager neben der Gabelung (Meshy): Schlafrolle, Rucksack, kalte Feuerstelle.
	prop("props/explorer_camp", Vector3(3.4, 0, -14.5), 0.95, -0.9)
	for pos in [Vector3(-5.9, 2.6, 0), Vector3(5.9, 2.6, -9), Vector3(-5.9, 2.6, -16)]:
		var lamp := LANTERN.instantiate() as Node3D
		lamp.position = pos
		lamp.rotation.y = PI / 2 if pos.x < 0 else -PI / 2
		add_child(lamp)
	light(Vector3(0, 4, -6), Color("ffb36b"), 12, 1.2)
	light(Vector3(0, 3, -16), Color("ffb36b"), 9, 1.0)


# ---------- Bau: Gang ----------

func _cell_center(cell: Vector2i) -> Vector3:
	return Vector3(cell.x * 4, 0, -cell.y * 4 - 2)


func _build_corridor() -> void:
	var cells := {}
	for cell: Vector2i in CORRIDOR:
		cells[cell] = true
	for cell: Vector2i in CORRIDOR:
		var c := _cell_center(cell)
		var pit_here := false
		for pit: Vector3 in PITS:
			if absf(pit.x - c.x) < 0.1 and absf(pit.z - c.z) < 0.1:
				pit_here = true
		if pit_here:
			# Vor und hinter der Grube je ein Streifen Boden.
			var strip := (4.0 - PIT_LENGTH) / 2
			for side in [-1, 1]:
				var z: float = c.z + side * (PIT_LENGTH / 2 + strip / 2)
				_model(TILE, Vector3(c.x, 0, z)).scale.z = strip / 4
				_solid(Vector3(c.x, -0.25, z), Vector3(4, 0.5, strip))
		else:
			_floor(c.x, -c.z)
		# Decke über der Zelle selbst (früher immer bei x = 0: über dem Gangstück bei x = 4
		# fehlte sie, man sah nach oben ins Leere).
		_roof(-c.z, 4.4, 4.0, c.x)
		for side: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var other := cell + side
			if cells.has(other):
				continue
			if cell == Vector2i(0, 5) and side == Vector2i(0, -1):
				continue   # offen zur Höhle
			if cell == Vector2i(0, 17) and side == Vector2i(0, 1):
				continue   # offen zur Kammer
			if side.x != 0:
				_wall(c.x + side.x * 2.4, -c.z, PI / 2, (cell.y % 3) == 0)
			else:
				_wall(c.x, -c.z + side.y * 2.4)
		if cell.y % 2 == 0:
			light(c + Vector3(0, 3.2, 0), GOLD, 7, 1.6)
		if cell.y % 3 == 1 and not cells.has(cell + Vector2i(-1, 0)):
			prop("props/wall_chains", c + Vector3(-1.95, 1.3, 0), 1.5, PI / 2)
	# Druckplatten: Pfeile aus der Wand quer über den Gang.
	for spot: Vector3 in PLATE_TRAPS:
		var plate_trap := PlateDartTrap.new()
		plate_trap.position = Vector3(spot.x, 0, spot.z)
		plate_trap.rotation.y = 0.0 if spot.y < 0 else PI
		add_child(plate_trap)
		plate_traps.append(plate_trap)
		# Meshy-Steinplatte, abgedunkelt wie der Boden: fällt kaum auf, nur der feine Rand.
		plate_trap.dress(func(holder: Node3D, size: float) -> void:
			var slab := _fitted(load("res://assets/props/pressure_plate.glb") as PackedScene,
				AABB(Vector3(-size / 2, -0.06, -size / 2), Vector3(size, 0.085, size)), Vector3.ZERO, 0.0, holder)
			_dim(slab))
	# Falltüren über tiefen Schächten.
	for spot: Vector3 in PITS:
		var pit := TrapdoorPit.new()
		pit.position = spot
		pit.width = 4.0
		pit.length = PIT_LENGTH
		pit.safe_spot = spot + Vector3(0, 0, PIT_LENGTH / 2 + 1.2)
		add_child(pit)
		pits.append(pit)
		# Klappen sehen aus wie der übrige Gangboden; nur die feinen Fugen verraten sie.
		pit.dress_flaps(func(hinge: Node3D, center: Vector3, size: Vector2) -> void:
			var tile := _model(TILE, center, 0.0, hinge)
			tile.scale = Vector3(size.x / 4.0, 1.0, size.y / 4.0))
	# Steinköpfe am Ende der beiden langen Gangstücke schießen dem Spieler entgegen. Gleiches
	# Modell wie die Pfeilfallen in Level 3 (Sockel mit Kopf), Paul 23.12.
	for spot in [Vector3(0, 0, -43.5), Vector3(4, 0, -63.5)]:
		var trap := DartTrap.new()
		trap.position = spot
		trap.rotation.y = PI
		trap.interval = 1.3
		trap.range = 20.0
		trap.active = false
		add_child(trap)
		traps.append(trap)
		_dart_trap_model(trap)
		_solid(spot + Vector3(0, 0.6, 0.2), Vector3(1.1, 1.2, 1.1))
		light(spot + Vector3(0, 2.6, 1.2), Color("f38854"), 6, 1.2)
	# Nische mit der zweiten Hälfte der Logbuchseite (nur, wenn man allein geht).
	log_page = Node3D.new()
	log_page.position = Vector3(5.85, 1.3, -50)
	add_child(log_page)
	var paper := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.32, 0.42)
	var paper_mat := StandardMaterial3D.new()
	paper_mat.albedo_color = Color(0.92, 0.86, 0.68)
	paper_mat.emission_enabled = true
	paper_mat.emission = Color(0.35, 0.3, 0.2)
	paper_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = paper_mat
	paper.mesh = quad
	paper.rotation.y = -PI / 2
	log_page.add_child(paper)
	log_page.add_child(_red_arrow(Vector3(0, 0.12, 0), -PI / 2))
	light(Vector3(5.2, 2.0, -50), Color("ffd28a"), 3, 1.0)


## Sockel und Kopf der Level-3-Pfeilfalle, Werte aus scenes/level3/rescue_paths.tscn.
func _dart_trap_model(trap: Node3D) -> void:
	var base := DART_PEDESTAL.instantiate() as Node3D
	base.position = Vector3(0, 0.4527, 0.2)
	base.scale = Vector3.ONE * 1.586
	trap.add_child(base)
	var head_pivot := Node3D.new()
	head_pivot.position = Vector3(0, 0.85, 0.15)
	head_pivot.rotation.y = PI
	trap.add_child(head_pivot)
	var head := DART_HEAD.instantiate() as Node3D
	head.position = Vector3(-0.0395, 0, -0.0493)
	head.scale = Vector3.ONE * 0.4693
	head_pivot.add_child(head)
	for body in trap.find_children("*", "StaticBody3D", true, false):
		body.queue_free()


func _red_arrow(pos: Vector3, yaw: float) -> Node3D:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = yaw
	var shaft := MeshInstance3D.new()
	var stick := CylinderMesh.new()
	stick.top_radius = 0.012
	stick.bottom_radius = 0.012
	stick.height = 0.6
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.32, 0.2)
	stick.material = wood
	shaft.mesh = stick
	shaft.rotation.x = PI / 2
	shaft.position.z = 0.25
	holder.add_child(shaft)
	var fletch := MeshInstance3D.new()
	var vane := PrismMesh.new()
	vane.size = Vector3(0.09, 0.16, 0.01)
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.85, 0.08, 0.06)
	red.emission_enabled = true
	red.emission = Color(0.4, 0.02, 0.0)
	vane.material = red
	fletch.mesh = vane
	fletch.rotation.x = PI / 2
	fletch.position.z = 0.52
	holder.add_child(fletch)
	return holder


# ---------- Bau: Kammer ----------

func _build_chamber() -> void:
	var mid := (CHAMBER_START + CHAMBER_END) / 2.0
	for x in range(-10, 11, 4):
		for d in range(int(CHAMBER_START) + 2, int(CHAMBER_END), 4):
			_floor(x, d)
	_roof(mid, CHAMBER_HALF * 2 + 1, CHAMBER_END - CHAMBER_START)
	for side in [-1, 1]:
		for d in range(int(CHAMBER_START) + 2, int(CHAMBER_END), 4):
			_wall(side * (CHAMBER_HALF + 0.4), d, PI / 2, posmod(d / 4, 3) == 1)
		# Stirnwände: in der Mitte je eine Öffnung, 4 m breit (x = -2 bis 2), vorn zum Gang,
		# hinten die Tür. Neben der Öffnung je ein 2 m breites Wandstück (früher stand hinten
		# eine durchgehende Wand hinter dem Tor, vorn klaffte neben dem Gang ein Spalt nach draußen).
		for x in range(6, int(CHAMBER_HALF), 4):
			_wall(side * x, CHAMBER_START)
			_wall(side * x, CHAMBER_END)
		_wall(side * 3, CHAMBER_START, 0.0, false, 2.0)
		_wall(side * 3, CHAMBER_END, 0.0, false, 2.0)
		# Säulen und Jadelichter
		for d in [CHAMBER_START + 5, mid, CHAMBER_END - 6]:
			_pillar(Vector3(side * 7.5, 0, -d))
			_solid(Vector3(side * 7.5, 4, -d), Vector3(1.35, 8, 1.35))
			light(Vector3(side * 6.4, 3.4, -d + 0.8), GOLD, 8, 2.2)
		_jade_mask(Vector3(side * (CHAMBER_HALF - 0.15), 4.4, -mid - 4), -side * PI / 2)
		light(Vector3(side * (CHAMBER_HALF - 2.5), 4.0, -mid - 4), JADE, 8, 1.6)
	# Über der Tür: ein großes Steinrad, das "seltsame" Herz der Kammer.
	_panel(Vector3(0, 5.85, -CHAMBER_END)).scale.y = 0.28
	# Meshy-Zahnradwerke (assets/props/gear_wall.glb): über der Tür, neben ihr und an den Seiten.
	prop("props/gear_wall", Vector3(0, 6.15, -CHAMBER_END + 0.55), 1.8)
	for side in [-1, 1]:
		prop("props/gear_wall", Vector3(side * 6.0, 0, -CHAMBER_END + 0.6), 4.4)
		prop("props/gear_wall", Vector3(side * (CHAMBER_HALF - 0.05), 0.6, -mid + 4), 3.6, -side * PI / 2)
		light(Vector3(side * 6.0, 4.6, -CHAMBER_END + 2.4), JADE, 6, 1.2)
	# Feuerschalen in den Ecken der Kammer
	for spot in [Vector3(-9.6, 0, -CHAMBER_START - 3), Vector3(9.6, 0, -CHAMBER_START - 3),
			Vector3(-9.6, 0, -CHAMBER_END + 3), Vector3(9.6, 0, -CHAMBER_END + 3)]:
		_brazier(spot, 1.25)
	light(Vector3(0, 6, -CHAMBER_END + 3), JADE, 10, 2.0)
	light(Vector3(0, 4, -CHAMBER_START - 4), GOLD, 9, 1.6)
	# Tür zur Höhlenfabrik (öffnet, wenn Hebel und Platte gleichzeitig unten sind)
	gate = _solid(Vector3(0, 3, -CHAMBER_END), Vector3(4, 6, 0.7))
	gate.name = "Tuer"
	# Sturz über der Tür: fest für Kamera und Spieler, damit niemand über das offene Tor klettert.
	_solid(Vector3(0, 7.0, -CHAMBER_END), Vector3(4, 2.0, 0.8))
	_fitted(GATE, AABB(Vector3(-2, 0, -0.35), Vector3(4, 6, 0.9)), Vector3.DOWN * 3, 0, gate)
	# Hebel (links der Tür)
	_model(LEVER_BASE, LEVER_POS)
	_solid(LEVER_POS + Vector3.UP * 0.4, Vector3(1.1, 0.8, 1.1))
	lever_arm = _model(LEVER_ARM, LEVER_POS + Vector3.UP * 0.8)
	_tween_lever(false, 0.0)
	light(LEVER_POS + Vector3(0, 3.0, 1.5), GOLD, 5, 2.0)
	# Druckplatte (rechts der Tür)
	plate = Node3D.new()
	plate.position = PLATE_POS
	add_child(plate)
	var slab := MeshInstance3D.new()
	var slab_mesh := BoxMesh.new()
	slab_mesh.size = Vector3(1.5, 0.12, 1.5)
	var slab_mat := StandardMaterial3D.new()
	slab_mat.albedo_color = Color("b59a63")
	slab_mat.metallic = 0.5
	slab_mat.roughness = 0.45
	slab_mesh.material = slab_mat
	slab.mesh = slab_mesh
	slab.position.y = 0.03
	plate.add_child(slab)
	light(PLATE_POS + Vector3(0, 3.0, 1.5), GOLD, 5, 2.0)
	# Kiste
	crate = StaticBody3D.new()
	crate.name = "Kiste"
	add_child(crate)
	var form := CollisionShape3D.new()
	form.name = "Form"
	var crate_box := BoxShape3D.new()
	# Meshy-Expeditionskiste: 1,33 m lang, 0,8 m hoch, 0,72 m tief.
	crate_box.size = Vector3(1.33, 0.8, 0.72)
	form.shape = crate_box
	form.position.y = 0.4
	crate.add_child(form)
	prop("props/crate_expedition", Vector3.ZERO, 0.8, 0.0, crate)
	# Truhe mit Zahlenschloss
	# Meshy-Truhe mit Zahlenschloss (ersetzt die alte Feldtruhe).
	chest = prop("props/lock_chest", CHEST_POS, 0.95, -PI / 2)
	_solid(CHEST_POS + Vector3(0, 0.47, 0), Vector3(0.95, 0.95, 1.25))
	light(CHEST_POS + Vector3(-1.4, 2.4, 0), GOLD, 4, 1.4)
	_build_cage()


func _brazier(pos: Vector3, height: float) -> void:
	prop("props/stone_brazier", pos, height, rng.randf() * TAU)
	_solid(pos + Vector3.UP * height / 2, Vector3(1.0, height, 1.0))
	var top := pos + Vector3.UP * (height - 0.05)
	var flame := GPUParticles3D.new()
	flame.position = top
	flame.amount = 40
	flame.lifetime = 0.7
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	motion.emission_sphere_radius = 0.22
	motion.direction = Vector3.UP
	motion.spread = 12
	motion.gravity = Vector3(0, 1.2, 0)
	motion.initial_velocity_min = 0.5
	motion.initial_velocity_max = 1.1
	motion.scale_min = 0.6
	motion.scale_max = 1.2
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 0.75, 0.3, 1.0))
	fade.set_color(1, Color(0.9, 0.2, 0.02, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	motion.color_ramp = ramp
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0.2))
	var shrink_tex := CurveTexture.new()
	shrink_tex.curve = shrink
	motion.scale_curve = shrink_tex
	flame.process_material = motion
	var quad := QuadMesh.new()
	quad.size = Vector2(0.32, 0.42)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.vertex_color_use_as_albedo = true
	quad.material = mat
	flame.draw_pass_1 = quad
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flame)
	var glow := OmniLight3D.new()
	glow.set_script(FlickerLight)
	glow.position = top + Vector3.UP * 0.4
	glow.light_color = Color("ff9a48")
	glow.omni_range = 9.0
	glow.light_energy = 2.2
	glow.shadow_enabled = true
	add_child(glow)


func _build_cage() -> void:
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.17, 0.15, 0.13)
	iron.metallic = 0.7
	iron.roughness = 0.55
	var rod := CylinderMesh.new()
	rod.top_radius = 0.035
	rod.bottom_radius = 0.035
	rod.height = 2.7
	rod.radial_segments = 8
	rod.material = iron
	var half := CAGE_SIZE / 2.0
	var cage := Node3D.new()
	cage.name = "Kaefig"
	cage.position = CAGE_POS
	add_child(cage)
	var count := 11
	for side in 4:
		for i in count:
			var t := -half + CAGE_SIZE * (i + 0.5) / count
			var pos := Vector3.ZERO
			match side:
				0: pos = Vector3(half, 0, t)    # vorn, zur Kammer
				1: pos = Vector3(-half, 0, t)
				2: pos = Vector3(t, 0, half)
				3: pos = Vector3(t, 0, -half)
			var pivot := Node3D.new()
			pivot.position = pos + Vector3.UP * 2.75
			cage.add_child(pivot)
			var bar := MeshInstance3D.new()
			bar.mesh = rod
			bar.position.y = -1.35
			pivot.add_child(bar)
			# Die mittleren Stangen vorn sind lose und lassen sich aufhebeln.
			if side == 0 and i in [4, 5, 6]:
				loose_bars.append(pivot)
	for y in [0.08, 2.75]:
		for side in 4:
			var beam := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(CAGE_SIZE + 0.1, 0.1, 0.1) if side >= 2 else Vector3(0.1, 0.1, CAGE_SIZE + 0.1)
			b.material = iron
			beam.mesh = b
			beam.position = Vector3(half if side == 0 else -half if side == 1 else 0, y, half if side == 2 else -half if side == 3 else 0)
			cage.add_child(beam)
	var roof := MeshInstance3D.new()
	var roof_mesh := BoxMesh.new()
	roof_mesh.size = Vector3(CAGE_SIZE, 0.06, CAGE_SIZE)
	roof_mesh.material = iron
	roof.mesh = roof_mesh
	roof.position.y = 2.8
	cage.add_child(roof)
	bars_body = StaticBody3D.new()
	bars_body.name = "Gitter"
	cage.add_child(bars_body)
	var walls := [
		[Vector3(-half, 1.5, 0), Vector3(0.12, 3, CAGE_SIZE)],
		[Vector3(0, 1.5, half), Vector3(CAGE_SIZE, 3, 0.12)],
		[Vector3(0, 1.5, -half), Vector3(CAGE_SIZE, 3, 0.12)],
		[Vector3(half, 1.5, -1.05), Vector3(0.12, 3, 0.9)],
		[Vector3(half, 1.5, 1.05), Vector3(0.12, 3, 0.9)],
		[Vector3(0, 2.85, 0), Vector3(CAGE_SIZE, 0.1, CAGE_SIZE)],
	]
	for wall in walls:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = wall[1]
		shape.shape = box
		shape.position = wall[0]
		bars_body.add_child(shape)
	var gap := CollisionShape3D.new()
	gap.name = "Luecke"
	var gap_box := BoxShape3D.new()
	gap_box.size = Vector3(0.12, 3, 1.2)
	gap.shape = gap_box
	gap.position = Vector3(half, 1.5, 0)
	bars_body.add_child(gap)
	# Stroh mit den Knochen eines früheren Gefangenen (Meshy), darin der lose Knochen.
	prop("props/bone_pile", STRAW_POS + Vector3(-0.1, 0, 0.1), 0.34, PI / 2)
	for z in [-2.6, 2.6]:
		prop("props/wall_chains", Vector3(-CHAMBER_HALF + 0.05, 0.9, CAGE_POS.z + z), 1.7, PI / 2)
	bone_prop = MeshInstance3D.new()
	var bone_mesh := CapsuleMesh.new()
	bone_mesh.radius = 0.04
	bone_mesh.height = 0.5
	var bone_mat := StandardMaterial3D.new()
	bone_mat.albedo_color = Color(0.9, 0.86, 0.74)
	bone_mesh.material = bone_mat
	(bone_prop as MeshInstance3D).mesh = bone_mesh
	bone_prop.position = STRAW_POS + Vector3(0.75, 0.08, 0.45)
	bone_prop.rotation = Vector3(PI / 2, 0.6, 0)
	add_child(bone_prop)
	bone_prop.visible = not GameState.has_flag("sk_rib_found")
	# Kratzer in der Wand hinter dem Käfig: 4, 2, 7 Striche (Code der Truhe).
	var marks := Label3D.new()
	marks.text = "| | | |     | |     | | | | | | |"
	marks.font_size = 64
	marks.pixel_size = 0.006
	marks.modulate = Color(0.95, 0.9, 0.78, 0.85)
	marks.outline_size = 0
	marks.position = SCRATCH_POS
	marks.rotation.y = PI / 2
	add_child(marks)
	var lock_mark := Label3D.new()
	lock_mark.text = "⌂"
	lock_mark.font_size = 64
	lock_mark.pixel_size = 0.006
	lock_mark.modulate = marks.modulate
	lock_mark.outline_size = 0
	lock_mark.position = SCRATCH_POS + Vector3(0, -0.4, 0)
	lock_mark.rotation.y = PI / 2
	add_child(lock_mark)
	light(CAGE_POS + Vector3(1.5, 3.2, 0.5), Color("ffc98a"), 6, 1.4)
	_build_straw_bed()
	_build_floor_chain(iron)


## Strohlager in der Käfigecke: flache, schief übereinanderliegende Halmbündel.
func _build_straw_bed() -> void:
	var straw := StandardMaterial3D.new()
	straw.albedo_color = Color(0.62, 0.5, 0.26)
	straw.roughness = 1.0
	for i in 9:
		var bundle := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(rng.randf_range(0.5, 0.9), 0.07, rng.randf_range(0.12, 0.22))
		mesh.material = straw
		bundle.mesh = mesh
		bundle.position = STRAW_BED + Vector3(rng.randf_range(-0.35, 0.35), 0.04 + 0.03 * (i % 3), rng.randf_range(-0.3, 0.3))
		bundle.rotation = Vector3(0, rng.randf() * PI, rng.randf_range(-0.08, 0.08))
		add_child(bundle)


## Fußkette: Ring mit Eisenbolzen im Boden, ein paar Glieder, eine offene Schelle.
func _build_floor_chain(iron: StandardMaterial3D) -> void:
	chain_bolt = Node3D.new()
	chain_bolt.position = CHAIN_POS
	add_child(chain_bolt)
	var plate_mesh := CylinderMesh.new()
	plate_mesh.top_radius = 0.09
	plate_mesh.bottom_radius = 0.11
	plate_mesh.height = 0.05
	plate_mesh.material = iron
	var base := MeshInstance3D.new()
	base.mesh = plate_mesh
	base.position.y = 0.025
	chain_bolt.add_child(base)
	var link_mesh := TorusMesh.new()
	link_mesh.inner_radius = 0.035
	link_mesh.outer_radius = 0.06
	link_mesh.rings = 12
	link_mesh.ring_segments = 6
	link_mesh.material = iron
	for i in 6:
		var link := MeshInstance3D.new()
		link.mesh = link_mesh
		link.position = Vector3(0.09 * (i + 1), 0.03, 0.05 * sin(i * 1.3))
		link.rotation = Vector3(PI / 2 if i % 2 == 0 else 0.0, 0, PI / 2 if i % 2 == 0 else 0.0)
		chain_bolt.add_child(link)
	var cuff_mesh := TorusMesh.new()
	cuff_mesh.inner_radius = 0.07
	cuff_mesh.outer_radius = 0.1
	cuff_mesh.material = iron
	var cuff := MeshInstance3D.new()
	cuff.mesh = cuff_mesh
	cuff.position = Vector3(0.66, 0.02, 0.06)
	chain_bolt.add_child(cuff)
	chain_bolt.visible = not GameState.has_flag("sk_bolt_found")





## Dunkle Flächen unter dem Boden und über der Decke, über das ganze Level: Fugen zwischen
## Platten und Wänden zeigen dann Stein statt Leere.
func _build_backstops() -> void:
	for top in [false, true]:
		var sheet := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(44, 140)
		plane.flip_faces = top
		plane.material = _core_material()
		sheet.mesh = plane
		# Unten tiefer als die Schächte der Falltüren, sonst sähe man nicht in die Grube.
		sheet.position = Vector3(0, 8.45 if top else -7.6, -58)
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(sheet)


# ---------- Bau: hinter der Tür ----------

func _build_exit() -> void:
	for d in range(int(CHAMBER_END) + 2, int(EXIT_END), 4):
		_floor(0, d)
		_roof(d, 4.4, 4.0)
		for side in [-1, 1]:
			_wall(side * 2.4, d, PI / 2)
	_wall(0, EXIT_END)
	light(Vector3(0, 3.2, -CHAMBER_END - 4), GOLD, 7, 1.4)
	light(Vector3(0, 3.2, -EXIT_END + 4), JADE, 8, 1.6)
	# Fußspuren im Staub und eine rote Feder.
	var step_mat := StandardMaterial3D.new()
	step_mat.albedo_color = Color(0.16, 0.12, 0.08, 0.7)
	step_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in 10:
		var step := MeshInstance3D.new()
		var print_mesh := QuadMesh.new()
		print_mesh.size = Vector2(0.14, 0.3)
		print_mesh.orientation = PlaneMesh.FACE_Y
		print_mesh.material = step_mat
		step.mesh = print_mesh
		step.position = Vector3(0.18 if i % 2 == 0 else -0.18, 0.012, -CHAMBER_END - 1.5 - i * 0.75)
		add_child(step)
	feather = _red_arrow(Vector3(0.4, 0.06, -CHAMBER_END - 7.5), 0.8)
	feather.scale = Vector3.ONE * 1.4
	add_child(feather)
	feather.visible = not GameState.has_note("james_trail")
	$MagicPortal.position = Vector3(0, 0, -EXIT_END + 4)
