extends "res://scripts/shaman.gd"
## Der alte Wächter-Priester auf dem Markt von Jakulo (Level 8), aus Amarus Volk. Verkauft
## Lebenstrank und Flaschentrank und zeichnet für Münzen die Stadtkarte ins Buch
## (Item "city_map", gezeichnet in book_ui.gd).

const MAP_ITEM := "city_map"

@export var map_price := 8


func _init() -> void:
	offers = PackedStringArray(["city_map", "bottle_potion", "life_potion"])
	title = "Der Wächter-Priester"
	bottle_price = 10
	life_price = 20
	discount = 0


func open_shop() -> void:
	greeting = "Du hast Amaru aus dem Käfig geholt. Dann gehörst du zu uns, fast. Womit kann ich dir helfen?" \
			if Decisions.villager_freed() else "Noch ein Fremder in der Stadt der Ahnen. Wer zahlt, wird bedient. Wer Gold stiehlt, wird begraben."
	if GameState.unlock_note("city_priest"):
		GameState.flash_message("Neuer Tagebucheintrag: Der Wächter-Priester", 1.6)
	GameState.show_message("")
	_talk()
	_shop.open(title, greeting, _offer_list())
	_speak_greeting()


## Begrüßt mit offenen Händen und steht danach wieder ruhig.
func _talk() -> void:
	for player: AnimationPlayer in find_children("*", "AnimationPlayer", true, false):
		if player.has_animation("Talk") and player.has_animation("Idle"):
			player.process_mode = Node.PROCESS_MODE_ALWAYS  # der offene Laden hält das Spiel an
			player.play("Talk", 0.3)
			player.queue("Idle")


func _show_hint() -> void:
	if _near:
		GameState.show_message("%s: mit dem Priester sprechen" % GameState.action_label("interact"))


func _offer_list() -> Array:
	var list := super()
	if MAP_ITEM in offers:
		list.push_front(_offer(MAP_ITEM, "Stadtkarte", _price(map_price),
			"Er zeichnet dir Jakulo ins Buch: Viertel, Siegel und Abkürzungen (Kapitel Karte).",
			"Steht schon in deinem Buch." if GameState.has_item(MAP_ITEM) else ""))
	return list


func buy(id: String) -> bool:
	if id != MAP_ITEM:
		return super(id)
	if GameState.has_item(MAP_ITEM) or not GameState.spend_coins(_price(map_price)):
		return false
	GameState.grant_purchase(MAP_ITEM)
	_sound.play()
	GameState.flash_message("Die Stadtkarte steht im Buch, Kapitel Karte.", 2.5)
	return true
