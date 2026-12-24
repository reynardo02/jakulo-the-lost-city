extends Node3D

const TARGET := preload("res://scripts/village_target.gd")
const CUTSCENE := preload("res://scripts/cutscene.gd")
const SECRET_PATH := preload("res://scripts/village_secret_path.gd")
const TREE := preload("res://assets/nature/tree_large.glb")
const PALM := preload("res://assets/nature/palm.glb")
const BUSH := preload("res://assets/nature/jungle/jungle_bush_dense.glb")
const FERN := preload("res://assets/nature/fern_large.glb")
const FLOWER := preload("res://assets/nature/jungle/heliconia.glb")
const ROCK := preload("res://assets/nature/rock_moss.glb")
## Zeit für beide Runden des Zielschießens zusammen
const GAME_TIME := 30.0
## So oft darf man das Zielschießen nach dem Sieg noch spielen. Jeder Start zählt, auch ein Abbruch.
const MAX_REPLAYS := 3
const REPLAY_FLAG := "village_range_replay_%d"
const TARGET_COUNT := 5

var rng := RandomNumberGenerator.new()
var nearby: Node3D
var targets: Array[Node3D] = []
var round_number := 0
var remaining := 0.0
var hits := 0
var counter := preload("res://scripts/page_note.gd").new(23)
var stand_label: Label3D
var result_time := 0.0
## Der Dorfbewohner aus dem Käfig in Level 2, nur wenn er befreit wurde (scripts/decisions.gd).
var friend: Node3D
const FRIEND_SPOT := Vector3(4.2, 0, -5.2)
@onready var player: Node3D = $Player
@onready var stand: Node3D = $Schiesstand


func _ready() -> void:
	GameState.add_hint_page(counter, self)
	rng.seed = 1812
	_plant_jungle()
	_label($Chief, "Häuptling", 3.65)
	_label($Prinzessin, "Prinzessin")
	_label($Schamane, "Tränke & Geschichten", 3.65)
	stand_label = _label(stand, "Schleuder-Zielschießen")
	_label($Geheimweg, "Geheimweg", 3.4)
	if GameState.has_item(GameState.GAS_MASK_ITEM):
		GameState.set_flag("village_mask")
	if Decisions.villager_freed():
		_add_friend()
		$Schamane.set("discount", Decisions.FRIEND_DISCOUNT)
	for actor in [$Chief, $Prinzessin, $Schamane, $Schiesstand/Spielleiter] + ([friend] if friend else []):
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.35
		capsule.height = 1.8
		shape.shape = capsule
		body.position = actor.global_position + Vector3.UP * 0.9
		body.add_child(shape)
		add_child(body)
	for actor in [$Prinzessin, $Schiesstand/Spielleiter]:
		for animator in actor.find_children("*", "AnimationPlayer", true, false):
			for clip in animator.get_animation_list():
				if "idle" in String(clip).to_lower():
					animator.play(clip)
					break
	for i in TARGET_COUNT:
		var target := TARGET.new()
		target.hide()
		stand.add_child(target)
		target.struck.connect(_score_hit)
		targets.append(target)


func _label(actor: Node3D, title: String, height := 2.55) -> Label3D:
	var label := Label3D.new()
	label.text = title
	label.position.y = height
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 48
	label.outline_size = 12
	label.modulate = Color("ffe6a4")
	label.visibility_range_end = 24
	label.visibility_range_end_margin = 3
	actor.add_child(label)
	return label


func _plant(asset: PackedScene, point: Vector3, size: float) -> void:
	if SECRET_PATH.blocks(point, size):
		return   # hier beginnt der Geheimgang
	var plant := asset.instantiate() as Node3D
	plant.position = point
	plant.rotation.y = rng.randf_range(0, TAU)
	plant.scale *= size
	$Dschungel.add_child(plant)


func _plant_jungle() -> void:
	for side in 4:
		var angle := side * PI / 2
		for i in 16:
			var x := -20.0 + i * 2.5
			var edge := Vector3(x, 0, 20.5).rotated(Vector3.UP, angle)
			var outward := Vector3.BACK.rotated(Vector3.UP, angle)
			if i % 2 == 0:
				_plant(ROCK, edge + outward * 6, rng.randf_range(4.0, 5.8))
				_plant(BUSH, edge + outward * 4, 3.2)
			_plant(BUSH, edge, rng.randf_range(1.3, 1.8))
			_plant(FERN if i % 3 else FLOWER, edge - outward * 1.6, rng.randf_range(0.9, 1.5))
			_plant(PALM if i % 2 else TREE, edge + outward * rng.randf_range(1, 4), rng.randf_range(1.4, 2.3))
	for hut in $Huetten.get_children():
		for sign_x in [-1, 1]:
			var p: Vector3 = hut.position + hut.basis.x * sign_x * 3.8
			_plant(FERN, p, 1.1)
			_plant(FLOWER, p, 0.85)
		_plant(PALM, hut.position - hut.basis.z * 3.5, 1.35)
	for x in [-13, -7]:
		_plant(FERN, Vector3(x, 0, -8.6), 1.3)
	for x in [-5, 5]:
		_plant(PALM, Vector3(x, 0, 11), 1.4)
		_plant(ROCK, Vector3(x, -0.5, 11), 1.0)
		_plant(FERN, Vector3(x, 0, 11.6), 1.1)
		_plant(FLOWER, Vector3(x, 0, 10.5), 1.0)


func _process(delta: float) -> void:
	if round_number > 0:
		remaining -= delta
		if player.global_position.distance_to(stand.global_position) > 4:
			_finish("Schießstand verlassen.")
		elif remaining <= 0:
			_finish("Zeit um! %d von %d getroffen." % [hits, TARGET_COUNT])
		else:
			_place_targets()
			counter.text = "Runde %d   •   %d / %d Treffer   •   %d s" % [round_number, hits, TARGET_COUNT, ceili(remaining)]
		return
	if result_time > 0:
		result_time -= delta
		if result_time <= 0:
			counter.text = ""
		return
	var current: Node3D
	for actor in [$Chief, $Prinzessin, stand, friend]:
		if actor == null:
			continue
		if player.global_position.distance_to(actor.global_position) < 3.1:
			current = actor
			break
	if nearby != current:
		nearby = current
		var verb := "Zielschießen" if nearby == stand else "Sprechen"
		counter.text = "%s  •  %s" % [GameState.action_label("interact"), verb] if nearby else ""


func _unhandled_input(event: InputEvent) -> void:
	if not nearby or GameState.ui_just_closed() or not event.is_action_pressed("interact"):
		return
	if not player.is_physics_processing():
		return   # läuft schon ein Gespräch
	get_viewport().set_input_as_handled()
	var actor := nearby
	nearby = null
	counter.text = ""
	if actor == $Chief:
		if GameState.has_item(GameState.GAS_MASK_ITEM):
			await _talk(actor, [
				["Der Häuptling", "Der Geheimgang beginnt am Westrand, hinter dem Laden."],
				["Der Häuptling", "Setz die Maske auf, bevor du in den Nebel gehst (%s). Am Ende wartet das Tor zur Schwefelklamm." % GameState.action_label("gas_mask")],
			])
		else:
			await _talk(actor, [
				["Der Häuptling", _chief_greeting()],
				["Der Häuptling", "Als Jakulo, die verlorene Stadt, im Dschungel versank, blieb ein Wächter zurück: der Steinjaguar."],
				["Der Häuptling", "Man sagt, er erwacht, wenn jemand die Stadt betritt."],
				["Der Häuptling", "Der Weg dorthin führt durch unseren Geheimgang hinter dem Laden. Er ist voller Giftnebel."],
				["Der Häuptling", "Nimm diese Maske. Setz sie auf, bevor du hineingehst (%s)." % GameState.action_label("gas_mask")],
			])
			GameState.grant_purchase(GameState.GAS_MASK_ITEM)
		GameState.set_flag("village_mask")
		GameState.unlock_note("lost_city_story")
	elif actor == friend:
		await _talk(actor, [
			[Decisions.VILLAGER_NAME, "Fremder! Ohne dich säße ich immer noch in diesem Käfig."],
			[Decisions.VILLAGER_NAME, "Ich habe dem Schamanen von dir erzählt. Bei ihm zahlst du jetzt weniger."],
		])
	elif actor == $Prinzessin:
		await _talk(actor, [
			["Die Prinzessin", "Du hast es geschafft! Erinnerst du dich an die blauen Falter?"],
			["Die Prinzessin", "Links vom Sonnenhaus stürzt Wasser über den Fels. Dahinter liegt eine geflutete Kammer voller Gold."],
			["Die Prinzessin", "Hüte dich vor den Aalen! Folge unter Wasser den Luftblasen. Wenn du durch sie schwimmst, kannst du wieder Atem holen."],
		])
	else:
		await _open_range(actor.get_node("Spielleiter"))


## Vor dem ersten Sieg beliebig viele Versuche, danach noch MAX_REPLAYS.
func _open_range(host: Node3D) -> void:
	var won := _range_won()
	var left := _replays_left()
	if won and left == 0:
		await _talk(host, [["Der Spielleiter", "Du hast oft genug geschossen. Jetzt sind die anderen dran."]])
		return
	var lines := [["Der Spielleiter", "Triff in zwei Runden je fünf Scheiben. Für beide Runden zusammen hast du 30 Sekunden. Bleib am Stand."]]
	if not won:
		lines.append(["Der Spielleiter", "Halte %s zum Zielen und lass zum Schießen los. Für den ersten Sieg jeder Runde gibt es fünf Münzen." % GameState.action_label("sling")])
		lines.append(["Der Spielleiter", "Wenn du beide Runden schaffst, darfst du das Spiel noch dreimal wiederholen."])
	elif left == 1:
		lines.append(["Der Spielleiter", "Das ist deine letzte Wiederholung."])
	elif left == 2:
		lines.append(["Der Spielleiter", "Du darfst das Spiel noch zweimal wiederholen."])
	else:
		lines.append(["Der Spielleiter", "Du darfst das Spiel noch dreimal wiederholen."])
	await _talk(host, lines)
	if not GameState.has_item("sling"):
		GameState.grant_purchase("sling")
	if won:
		GameState.set_flag(REPLAY_FLAG % (MAX_REPLAYS - left + 1))
	remaining = GAME_TIME
	_start_round(1)


func _range_won() -> bool:
	return GameState.has_flag("village_range_2")


func _replays_left() -> int:
	var left := MAX_REPLAYS
	for i in MAX_REPLAYS:
		if GameState.has_flag(REPLAY_FLAG % (i + 1)):
			left -= 1
	return left


## Folge der Entscheidung in Level 2: Der Häuptling weiß, was mit dem Gefangenen geschah.
func _chief_greeting() -> String:
	if Decisions.villager_freed():
		return "Du hast meiner Tochter geholfen und unseren Bruder aus dem Käfig geholt. Dann sollst du auch die Wahrheit hören."
	if Decisions.villager_left():
		return "Du hast meiner Tochter geholfen. Dass du unseren Bruder im Käfig gelassen hast, vergesse ich nicht. Trotzdem sollst du die Wahrheit hören."
	return "Du hast meiner Tochter geholfen. Dann sollst du auch die Wahrheit hören."


func _add_friend() -> void:
	friend = Node3D.new()
	friend.name = "Befreiter"
	friend.position = FRIEND_SPOT
	friend.rotation.y = deg_to_rad(-30)
	add_child(friend)
	var model := preload("res://assets/village/villager_amaru.glb").instantiate() as Node3D
	friend.add_child(model)
	for animator in model.find_children("*", "AnimationPlayer", true, false):
		var anim := animator as AnimationPlayer
		if anim.has_animation(&"Idle"):
			anim.get_animation(&"Idle").loop_mode = Animation.LOOP_LINEAR
			anim.play(&"Idle")
	_label(friend, Decisions.VILLAGER_NAME)


## Gespräch wie in den anderen Leveln: kurze Cutscene mit Untertiteln (scripts/cutscene.gd),
## die Kamera schaut dem Spieler über die Schulter auf die Figur. X halten überspringt.
func _talk(actor: Node3D, lines: Array) -> void:
	var scene := Node3D.new()
	scene.name = "Gespraech"
	scene.set_script(CUTSCENE)
	var cam := Camera3D.new()
	cam.name = "Camera"
	cam.fov = 50.0
	scene.add_child(cam)
	var anim_player := AnimationPlayer.new()
	anim_player.name = "AnimationPlayer"
	scene.add_child(anim_player)
	var anim := Animation.new()
	var track := anim.add_track(Animation.TYPE_METHOD)
	anim.track_set_path(track, NodePath("."))
	var t := 0.2
	for line in lines:
		anim.track_insert_key(track, t, {"method": &"say", "args": [line[0], line[1]]})
		t += clampf(1.6 + String(line[1]).length() / 17.0, 3.0, 8.0)
	anim.track_insert_key(track, t - 0.1, {"method": &"clear_text", "args": []})
	anim.length = t
	var library := AnimationLibrary.new()
	library.add_animation(&"cutscene", anim)
	anim_player.add_animation_library(&"", library)
	add_child(scene)
	# Über die Schulter des Spielers auf die Figur
	var a := actor.global_position
	var p := player.global_position
	var to_player := Vector3(p.x - a.x, 0, p.z - a.z)
	if to_player.length() < 0.1:
		to_player = Vector3.BACK
	to_player = to_player.normalized()
	var side := Vector3.UP.cross(to_player)
	cam.global_position = p + to_player * 1.6 + side * 0.9 + Vector3.UP * 1.75
	cam.look_at(a + Vector3.UP * 1.45)
	# Figur und Spieler schauen sich an
	var visuals := player.get_node_or_null("visuals") as Node3D
	if visuals:
		visuals.look_at(Vector3(a.x, visuals.global_position.y, a.z), Vector3.UP, true)
	scene.call("play")
	await scene.finished
	scene.queue_free()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _start_round(number: int) -> void:
	stand_label.hide()
	round_number = number
	hits = 0
	_place_targets()
	for target in targets:
		target.show()


func _place_targets() -> void:
	for i in targets.size():
		var motion := sin(remaining * 1.8 + i) * 0.85 if round_number == 2 else 0.0
		targets[i].position = Vector3((i - 2) * 2.2, 1.85 + (i % 2) * 1.75 + motion, -11)


func _score_hit() -> void:
	hits += 1
	if hits < TARGET_COUNT:
		return
	var flag := "village_range_%d" % round_number
	var prize := not GameState.has_flag(flag)
	if prize:
		GameState.set_flag(flag)
		GameState.add_coin(5)
	if round_number == 1:
		_start_round(2)
	else:
		_finish("Beide Runden geschafft!" + ("  +5 Münzen" if prize else ""))


func _finish(message: String) -> void:
	stand_label.show()
	round_number = 0
	for target in targets:
		target.hide()
	if _range_won():
		var left := _replays_left()
		message += "\n" + ("Keine Wiederholung mehr übrig." if left == 0 else "Noch %d Wiederholung%s." % [left, "" if left == 1 else "en"])
	result_time = 3.5
	counter.text = message
