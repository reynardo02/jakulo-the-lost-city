class_name Decisions
## Kleines Entscheidungs-System (Roadmap „Entscheidungen und Enden“).
##
## Jede Entscheidung liegt als Flag in _state().flags. Damit landet sie ohne eigenen Code im
## Spielstand, und ein Game Over im Hardmode setzt sie wie alle Flags auf den Stand beim Betreten des Levels
## zurück. Dieses Skript bündelt nur die Namen und liest sie aus.
##
## Level 2 – der gefangene Dorfbewohner (Pauls Akt-1-Plan): Im Dorf liegt ein Schlüssel. Er
## öffnet entweder den Käfig („villager_freed“) oder die Truhe der Wachen („villager_left“).
## In beiden Fällen ist danach das Portal offen („l2_key_used“).
##
## Folgen, wenn der Dorfbewohner befreit wurde:
## - Level 2: er öffnet das Portal und zeigt auf die Trinkflasche (die liegt in beiden Fällen da).
## - Grüner Pfad: die Prinzessin bedankt sich und schenkt drei Münzen.
## - Dorf: er steht dort und gibt einen Hinweis, der Häuptling dankt, der Schamane gibt Rabatt.
## - Level 3: freundliche Abschiedszeilen. (Den Schützen im Wipfel bei der Rückkehr zum Baum
##   lockt er seit Pauls Wunsch vom 22.12. nicht mehr weg.)
## - Level 4: freundliche Begrüßung bei der Fackel.
## Ohne Befreiung sind die Zeilen kühler und die Hilfe fehlt, dafür gab es die Münzen der Truhe.
##
## `james_followed()` / `james_refused()`: Wahl in der Schaltkammer (siehe Konstanten unten).
##
## Akt 3: `temple_treasure_taken` / `temple_treasure_left` (Level 7, weckt die Steinwächter in
## Level 8), `baro_helped` (Level 8), `james_freed` / `james_left`, `james_secret` und `eye_choice_*` (Level 9).
##
## `trust()` zählt, was für das geheime Ende nötig ist: Amaru befreit, Baro geholfen, James'
## Geheimnis bekannt (Akt-3-Plan, Version 2). Der Kapitän zählt nicht mehr, er stirbt in Level 5.

const VILLAGER_FREED := "villager_freed"
const VILLAGER_LEFT := "villager_left"
const L2_KEY_USED := "l2_key_used"
const RIVAL_RESCUED := "rival_rescued"
const RIVAL_ABANDONED := "rival_abandoned"
## Schaltkammer (Akt 2): Folgt der Spieler James oder geht er allein? Beide Wege enden im
## Käfig, und beide Male nimmt James alle Münzen ("james_coin_bag"; 5 davon liegen in der
## Höhlenfabrik, den Rest gibt es in Level 9 zurück). Folgen: James führt an den Fallen vorbei.
## Nicht folgen: scharfe Fallen, Kampf, den man nicht gewinnen kann; jeder Treffer an James
## setzt "james_wounded" (Akt 3: Verband).
const JAMES_FOLLOWED := "james_followed"
const JAMES_REFUSED := "james_refused"
const JAMES_WOUNDED := "james_wounded"

## Akt 3
const TREASURE_TAKEN := "temple_treasure_taken"
const TREASURE_LEFT := "temple_treasure_left"
const BARO_HELPED := "baro_helped"
const JAMES_FREED := "james_freed"
const JAMES_LEFT := "james_left"
const JAMES_SECRET := "james_secret"
## Wahl am goldenen Auge: "eye_choice_taken", "eye_choice_returned" oder "eye_choice_given".
const EYE_CHOICE := "eye_choice_"

## Name des Gefangenen aus Level 2 (Paul 22.12.: eigener Name, graue Haare, blaues Tuch,
## Modell assets/village/villager_amaru.glb). Die anderen Dorfbewohner nutzen villager_a/b/c.
const VILLAGER_NAME := "Amaru"

const KEY_ITEM := "village_key"
const CHEST_COINS := 20
const FRIEND_DISCOUNT := 8

## Flags, die als „geholfen“ zählen.
const HELPED := [VILLAGER_FREED, BARO_HELPED, JAMES_SECRET]


static func villager_freed() -> bool:
	return _state().has_flag(VILLAGER_FREED)


static func villager_left() -> bool:
	return _state().has_flag(VILLAGER_LEFT)


## true, sobald der Schlüssel in Level 2 benutzt ist, egal wofür.
static func villager_decided() -> bool:
	return _state().has_flag(L2_KEY_USED)


## Merkt sich die Wahl in Level 2. Ein zweites Mal ändert nichts mehr.
static func choose_villager(freed: bool) -> bool:
	if villager_decided():
		return false
	_state().use_item(KEY_ITEM)
	_state().set_flag(VILLAGER_FREED if freed else VILLAGER_LEFT)
	_state().set_flag(L2_KEY_USED)
	return true


static func james_followed() -> bool:
	return _state().has_flag(JAMES_FOLLOWED)


static func james_refused() -> bool:
	return _state().has_flag(JAMES_REFUSED)


## Merkt sich die Wahl in der Schaltkammer. Ein zweites Mal ändert nichts mehr.
static func choose_james(follow: bool) -> bool:
	if james_followed() or james_refused():
		return false
	_state().set_flag(JAMES_FOLLOWED if follow else JAMES_REFUSED)
	return true


static func treasure_decided() -> bool:
	return _state().has_flag(TREASURE_TAKEN) or _state().has_flag(TREASURE_LEFT)


## Merkt sich die Wahl beim Tempelschatz. Ein zweites Mal ändert nichts mehr.
static func choose_treasure(take: bool) -> bool:
	if treasure_decided():
		return false
	_state().set_flag(TREASURE_TAKEN if take else TREASURE_LEFT)
	return true


static func james_rescue_decided() -> bool:
	return _state().has_flag(JAMES_FREED) or _state().has_flag(JAMES_LEFT)


## Merkt sich in Level 9, ob Leo James unter der Säule hervorholt. Ein zweites Mal ändert nichts mehr.
static func choose_james_rescue(free: bool) -> bool:
	if james_rescue_decided():
		return false
	_state().set_flag(JAMES_FREED if free else JAMES_LEFT)
	return true


static func trust() -> int:
	var n := 0
	for flag in HELPED:
		if _state().has_flag(flag):
			n += 1
	return n


## GameState über den Baum holen statt über den Autoload-Namen: So lässt sich das Skript auch
## aus Werkzeug-Skripten (extends SceneTree) laden, die vor den Autoloads kompiliert werden.
static func _state() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("GameState")
