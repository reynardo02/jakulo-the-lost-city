extends Node3D
## Ablauf des Grünen Pfads (Level nach Level 2, gebaut von tools/green_path/build_green_path.gd).
##
## Teil 1, der See: Baro, der sprechende Puma, wartet am Ufer (Cutscene "BaroTreffen"), hüpft
## dann von Stein zu Stein voraus und wartet auf den Inseln. Auf Insel B will er angeben und
## plumpst ins Wasser (Cutscene "BaroSturz"). Am anderen Ufer verabschiedet er sich
## (Cutscene "BaroAbschied") und läuft zum Dorf voraus.
## Teil 2, der Blütenpfad: Die Prinzessin wünscht sich fünf blaue Falter (Cutscene
## "PrinzessinAuftrag"), für die fünf schenkt sie den Schild (Cutscene "PrinzessinSchild").
## Das Flag "gp_shield" öffnet das Portal zu Level 3.
##
## Jeder Schritt hat ein Flag, damit nach einem Tod alles am richtigen Platz steht und
## überspringen dieselben Endzustände herstellt wie Zuschauen.

const MET := "gp_baro_met"
const ISLAND := "gp_baro_island"
const FLOP := "gp_baro_flop"
const BYE := "gp_baro_bye"
const QUEST := "gp_quest"
const SHIELD := "gp_shield"
const BUTTERFLY := "butterfly"
const GOAL := 5
const VILLAGER_WORD := "gp_villager_word"   # Prinzessin sprach über den Gefangenen aus Level 2
const VILLAGER_THANKS_COINS := 3

@onready var baro: Node3D = $Baro
@onready var princess: Node3D = $Prinzessin
@onready var talk: Area3D = $Prinzessin/Sprechen
@onready var cutscenes: Node = $Cutscenes
@onready var routes: Node = $BaroWege
@onready var spots: Node = $BaroPlaetze

var _player: Node3D
var _route_id := 0


func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player")
	_place_baro()
	_trigger("Ausloeser/BaroTreffen", MET, _meet)
	_trigger("Ausloeser/BaroInsel", ISLAND, _island)
	_trigger("Ausloeser/BaroSturz", FLOP, _flop)
	_trigger("Ausloeser/BaroAbschied", BYE, _bye)
	talk.talked.connect(_on_princess)
	_princess_anim("Idle")


# ---------- Baro ----------

func _spot(spot_name: String) -> Vector3:
	return (spots.get_node(spot_name) as Node3D).global_position


func _route(route_name: String) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for marker in routes.get_node(route_name).get_children():
		points.append((marker as Node3D).global_position)
	return points


## Wo Baro nach dem Laden steht, hängt nur an den Flags.
func _place_baro() -> void:
	var look := _player.global_position if _player else Vector3.ZERO
	if GameState.has_flag(BYE):
		baro.hide()
	elif GameState.has_flag(FLOP):
		baro.call("place", _spot("Ufer"), _spot("UferBlick"))
	elif GameState.has_flag(ISLAND):
		baro.call("place", _spot("InselB"), _spot("InselBBlick"))
	elif GameState.has_flag(MET):
		baro.call("place", _spot("InselA"), look)
	else:
		baro.call("place", _spot("Start"), look)


func _trigger(path: String, flag: String, action: Callable) -> void:
	var area := get_node_or_null(path) as Area3D
	if area == null or GameState.has_flag(flag):
		return
	area.body_entered.connect(func(body: Node3D) -> void:
		if not body.is_in_group("player") or GameState.has_flag(flag):
			return
		# erst das vorige Treffen, dann dieses (wer schneller ist als Baro, wartet auf ihn)
		if flag != MET and not GameState.has_flag(MET):
			return
		GameState.set_flag(flag)
		action.call())


func _play(scene_name: String, done: Callable) -> void:
	var scene := cutscenes.get_node_or_null(scene_name)
	if scene == null:
		done.call()
		return
	scene.connect("finished", done, CONNECT_ONE_SHOT)
	scene.call("play")


func _meet() -> void:
	GameState.unlock_note("baro")
	_play("BaroTreffen", func() -> void:
		baro.call("place", _spot("Start"), _spot("InselA"))
		_hop("ZurInselA", _spot("InselA"), _player.global_position))


func _island() -> void:
	GameState.flash_message("Baro: „Weiter so! Das Treibholz trägt, die Liane schwingt. Ich nehme die Abkürzung.“", 4.0)
	_hop("ZurInselB", _spot("InselB"), _spot("InselBBlick"))


func _flop() -> void:
	_route_id += 1
	baro.call("place", _spot("InselB"), _spot("Ufer"))
	GameState.unlock_note("lake")
	_play("BaroSturz", func() -> void:
		baro.call("place", _spot("InselB"), _spot("Ufer"))
		_hop("ZumUfer", _spot("Ufer"), _spot("UferBlick")))


func _bye() -> void:
	_play("BaroAbschied", func() -> void:
		baro.hide())


## Baro springt die Wegpunkte einer Route ab und schaut am Ende zu `look`.
func _hop(route_name: String, end: Vector3, look: Vector3) -> void:
	_route_id += 1
	var route_id := _route_id
	var points := _route(route_name)
	points.append(end)
	for p in points:
		if not is_instance_valid(baro) or not baro.visible:
			return
		var dist := baro.global_position.distance_to(p)
		baro.call("leap", p, clampf(dist * 0.16, 0.5, 1.2), clampf(dist * 0.3, 0.8, 2.2))
		await get_tree().create_timer(clampf(dist * 0.16, 0.5, 1.2) + 0.65).timeout
		if route_id != _route_id:
			return
	if is_instance_valid(baro):
		baro.call("face", look)


# ---------- Prinzessin ----------

func _on_princess() -> void:
	if not GameState.has_flag(QUEST):
		GameState.set_flag(QUEST)
		GameState.unlock_note("butterflies")
		_talk_scene("PrinzessinAuftrag", _villager_word)
	elif GameState.has_flag(SHIELD):
		_say("„Der Schild hat meiner Mutter gehört. Pass gut auf dich auf, Fremder.“")
	elif GameState.get_item_count(BUTTERFLY) >= GOAL:
		_talk_scene("PrinzessinSchild", _give_shield)
	else:
		var left := GOAL - GameState.get_item_count(BUTTERFLY)
		_say("„Noch %d blaue Falter. Und nicht rennen, sonst fliegen sie weg!“" % left)


## Folge der Entscheidung in Level 2 (scripts/decisions.gd): Die Prinzessin hat gehört, was
## mit dem Gefangenen aus ihrem Dorf passiert ist. Wer ihn befreit hat, bekommt drei Münzen.
func _villager_word() -> void:
	if GameState.has_flag(VILLAGER_WORD) or not Decisions.villager_decided():
		return
	GameState.set_flag(VILLAGER_WORD)
	if Decisions.villager_freed():
		GameState.add_coin(VILLAGER_THANKS_COINS)
		_say("„Du hast %s aus dem Käfig geholt? Danke, Fremder. Hier, %d Münzen für unterwegs.“" % [Decisions.VILLAGER_NAME, VILLAGER_THANKS_COINS])
	else:
		_say("„Man erzählt, du hättest einen von uns im Käfig gelassen … Hilf mir trotzdem.“")


func _talk_scene(scene_name: String, done: Callable) -> void:
	talk.set("enabled", false)
	# Spieler an seinen Platz vor der Prinzessin, damit die Kamera beide sieht
	var stand := princess.get_node_or_null("Spielerplatz") as Node3D
	if stand and _player:
		_player.global_position = stand.global_position + Vector3(0, 0.05, 0)
		var visuals := _player.get_node_or_null("visuals") as Node3D
		if visuals:
			var to := princess.global_position - stand.global_position
			visuals.global_rotation.y = atan2(to.x, to.z)
	_princess_anim("Talk")
	_play(scene_name, func() -> void:
		if done.is_valid():
			done.call()
		_princess_anim("Idle")
		talk.set("enabled", true)
		talk.call("refresh"))


func _say(text: String) -> void:
	_princess_anim("Talk")
	GameState.flash_message("Prinzessin: " + text, 3.5)
	get_tree().create_timer(3.0).timeout.connect(_princess_anim.bind("Idle"))


## Endzustand der Schild-Szene, auch beim Überspringen.
func _give_shield() -> void:
	if GameState.has_flag(SHIELD):
		return
	GameState.use_item(BUTTERFLY, GameState.get_item_count(BUTTERFLY))
	GameState.add_item(GameState.SHIELD_ITEM)
	GameState.set_flag(SHIELD)
	GameState.unlock_note("shield")
	GameState.flash_message("Der Schild! %s halten hebt ihn vor den Körper.\nDas Portal ist offen." % GameState.action_label("block"), 5.0)


## Methoden-Spur der Schild-Szene: fünf Falter fliegen aus den Händen der Prinzessin auf.
func release_butterflies() -> void:
	var anchors := PackedVector3Array()
	for i in 5:
		var a := TAU * i / 5.0
		anchors.append(princess.global_position + Vector3(cos(a) * 4.0, 5.0 + i * 0.4, sin(a) * 4.0 - 2.0))
	for i in 5:
		var b := Node3D.new()
		b.set_script(preload("res://scripts/butterfly.gd"))
		b.set("butterfly_id", "frei%d" % i)
		b.set("anchors", PackedVector3Array([princess.global_position + Vector3(0, 1.3, 0.3)]) + anchors)
		add_child(b)
		b.global_position = princess.global_position + Vector3(0, 1.3, 0.3)
		b.call_deferred("fly_away", anchors[i])
	_princess_anim("Wave")


func _princess_anim(anim_name: String) -> void:
	var players := princess.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		return
	var ap := players[0] as AnimationPlayer
	var pick := anim_name
	if not ap.has_animation(pick):
		pick = "Idle"
	if ap.has_animation(pick):
		ap.get_animation(pick).loop_mode = Animation.LOOP_LINEAR
		ap.play(pick, 0.3)
