extends Node3D
## Schamane mit Laden (Level 6, Höhle hinter der Sprengwand; später auch woanders).
## Wer in seiner Nähe "interact" drückt, öffnet den Laden (shop_dialog.gd). Nach jedem Kauf
## öffnet er sich wieder, bis man "Gehen" wählt.
## Angebote (`offers`): spin_attack (Pickel-Wirbel), bottle_potion (Flasche auf 2 Schlucke),
## life_potion (höchstens 4 Leben), story (Tagebucheintrag zur verlorenen Stadt, kostenlos).
## Gekauftes bleibt auch nach Tod und Game Over (GameState.spend_coins / grant_purchase).

signal bought(id: String)

@export var offers: PackedStringArray = ["spin_attack", "bottle_potion", "life_potion", "story"]
## Am Pass (level_6.tscn) gelten eigene Preise: Dort hat James einem gerade alle Münzen genommen.
@export var spin_price := 60
@export var bottle_price := 20
@export var life_price := 40
@export var title := "Der Schamane"
@export var greeting := "Du kommst über den Pass? Dann brauchst du mehr als Pickel. Ich gebe dir, was ich habe, für Münzen der alten Stadt."
@export var talk_radius := 2.8
## Rabatt pro Angebot in Münzen (z. B. für Freunde des Dorfes, scripts/decisions.gd).
@export var discount := 0

const SHOP := preload("res://scripts/shop_dialog.gd")
const BUY_SOUND := preload("res://assets/music/sounds/coin.wav")

var _near := false
var _greeted := false   # Begrüßung nur einmal je Besuch sprechen, nicht nach jedem Kauf
var _shop: CanvasLayer
var _sound: AudioStreamPlayer


func _ready() -> void:
	add_to_group("shaman")
	var area := get_node_or_null("Bereich") as Area3D
	if area == null:
		area = Area3D.new()
		area.name = "Bereich"
		area.collision_layer = 0
		area.collision_mask = 2
		var shape := CollisionShape3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = talk_radius
		shape.shape = sphere
		shape.position = Vector3(0, 1.0, 0)
		area.add_child(shape)
		add_child(area)
	area.body_entered.connect(func(body: Node3D) -> void:
		if body.is_in_group("player"):
			_near = true
			_show_hint())
	area.body_exited.connect(func(body: Node3D) -> void:
		if body.is_in_group("player"):
			_near = false
			GameState.show_message(""))
	_shop = SHOP.new()
	_shop.name = "Laden"
	add_child(_shop)
	_shop.picked.connect(_on_picked)
	_sound = AudioStreamPlayer.new()
	_sound.stream = BUY_SOUND
	_sound.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_sound)
	_play_idle()


func _unhandled_input(event: InputEvent) -> void:
	if not _near or _shop.is_open() or not event.is_action_pressed("interact"):
		return
	get_viewport().set_input_as_handled()
	open_shop()


func open_shop() -> void:
	if GameState.unlock_note("shaman"):
		GameState.flash_message("Neuer Tagebucheintrag: Der Schamane", 1.6)
	GameState.show_message("")
	_shop.open(title, greeting, _offer_list())
	_speak_greeting()


func _speak_greeting() -> void:
	if not _greeted:
		_greeted = true
		VoiceOver.play(greeting, true)


func is_shop_open() -> bool:
	return _shop.is_open()


## Wählt im offenen Laden ein Angebot (für Tests; im Spiel per Knopf).
func choose(id: String) -> void:
	_shop.choose(id)


func _show_hint() -> void:
	if _near:
		GameState.show_message("%s: mit dem Schamanen sprechen" % GameState.action_label("interact"))


func _offer_list() -> Array:
	var list := []
	for id in offers:
		match id:
			"spin_attack":
				var owned := GameState.has_item(GameState.SPIN_ITEM)
				list.append(_offer(id, "Pickel-Wirbel lernen", _price(spin_price),
					"Pickel-Taste halten und loslassen: eine Drehung mit beiden Pickeln. Zerschlägt Eiswichte.",
					"Schon gelernt." if owned else ""))
			"bottle_potion":
				var reason := ""
				if not GameState.has_bottle:
					reason = "Du hast keine Flasche."
				elif GameState.bottle_charges >= GameState.BOTTLE_POTION_CHARGES:
					reason = "Deine Flasche ist schon voll mit Trank."
				list.append(_offer(id, "Flaschentrank", _price(bottle_price),
					"Füllt deine Flasche mit 2 Schlucken. Jeder gibt ein Leben.", reason))
			"life_potion":
				list.append(_offer(id, "Lebenstrank", _price(life_price),
					"Danach hast du bis zu %d Leben, und alle sind voll." % GameState.MAX_LIVES_POTION,
					"Schon getrunken." if GameState.max_lives >= GameState.MAX_LIVES_POTION else ""))
			"story":
				list.append(_offer(id, "Geschichte der Stadt", 0,
					"Er erzählt, was er über die verlorene Stadt weiß.", ""))
	return list


func _price(base: int) -> int:
	return maxi(base - discount, 1) if base > 0 else 0


func _offer(id: String, label: String, price: int, info: String, blocked: String) -> Dictionary:
	var reason := blocked
	if reason == "" and GameState.coins < price:
		reason = "Zu wenig Münzen (%d von %d)." % [GameState.coins, price]
	return {"id": id, "label": label, "price": price, "info": info, "enabled": reason == "", "reason": reason}


func _on_picked(id: String) -> void:
	if id == "":
		_greeted = false
		_show_hint()
		return
	if buy(id):
		bought.emit(id)
	# Laden bleibt offen, bis man geht
	open_shop.call_deferred()


## Kauft ein Angebot. false, wenn es gerade nicht geht (zu wenig Münzen, schon da ...).
func buy(id: String) -> bool:
	for offer in _offer_list():
		if offer.id == id and not offer.enabled:
			GameState.flash_message(offer.reason, 1.6)
			return false
	match id:
		"spin_attack":
			if not GameState.spend_coins(_price(spin_price)):
				return false
			GameState.grant_purchase(GameState.SPIN_ITEM)
			GameState.unlock_note("spin_attack")
			GameState.flash_message("Pickel-Wirbel gelernt: %s halten und loslassen." % GameState.action_label("ice_axe"), 2.5)
		"bottle_potion":
			if not GameState.spend_coins(_price(bottle_price)):
				return false
			GameState.fill_bottle_potion()
			GameState.flash_message("Die Flasche ist voll Trank: 2 Schlucke.", 2.0)
		"life_potion":
			if not GameState.spend_coins(_price(life_price)):
				return false
			GameState.raise_max_lives()
			GameState.flash_message("Du fühlst dich stärker: bis zu %d Leben." % GameState.max_lives, 2.0)
		"story":
			if GameState.unlock_note("lost_city_story"):
				GameState.flash_message("Neuer Tagebucheintrag: Die verlorene Stadt", 2.0)
			else:
				GameState.flash_message("Das hat er dir schon erzählt. Es steht im Tagebuch.", 1.8)
			return true
		_:
			return false
	_sound.play()
	return true


func _play_idle() -> void:
	for node in find_children("*", "AnimationPlayer", true, false):
		var player := node as AnimationPlayer
		for anim_name in player.get_animation_list():
			if String(anim_name).to_lower().contains("idle"):
				player.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
				player.play(anim_name)
				return
