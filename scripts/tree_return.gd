extends Node
## Rückkehr zum großen Baum (Pauls Akt-1-Plan: "Großer Baum 2"). Hängt als Knoten "Rueckkehr"
## in scenes/level_3_return.tscn, einer geerbten Szene von level_3.tscn: Die Karte ist dieselbe,
## nur sind die Affen weg. Stattdessen lauern feindliche Dorfbewohner mit Pfeil und Bogen
## (scripts/tree_archer.gd, Kinder von "Bogenschuetzen"), unten im Sumpf und oben im Baum.
## Das Wespennest ist weg, die Schlinge hat der Spieler schon (vom ersten Besuch).
## Pfeile blockt man mit dem Schild, die Schützen schaltet ein Tritt aus.
##
## Anders als beim ersten Besuch scheint die Sonne (_sunny: hellerer Himmel, warmes Licht, kaum
## Nebel) und es gibt keine Flut. Den Rest regelt level_3_flow.gd mit return_mode = true: Auf der
## Lichtung ruft die Wache ihre Schützen, oben in der Krone der Hebel, danach die alte Cutscene
## mit dem Dorfbewohner, der den Höhleneingang zeigt. Das Portal dort führt nach Akt 2 (Level 4).

const MONKEY_SCRIPT := "res://scripts/sleeping_monkey.gd"
## Was zu den Affen gehört und bei der Rückkehr verschwindet (Pfade relativ zur Levelwurzel).
const MONKEY_NODES := [
	"Teil1_Sumpf/HinweisAffe",
	"Teil1_Sumpf/HinweisAst",
	"Teil1_Sumpf/HinweisBande",
	"Teil1_Sumpf/Notiz_monkey",
	"Teil2_Baum/AffeAufAst",
	# Pauls Wunsch: bei der Rückkehr kein Wespennest mehr im Baum
	"Teil2_Baum/Wespennest",
	"Teil2_Baum/NestAst",
	# Die Schlinge hat der Spieler schon vom ersten Besuch: sie liegt nicht noch einmal da.
	"Teil2_Baum/Schlinge",
	"Teil2_Baum/Notiz_sling",
]
const SLING := "sling"
## Ohne Wespennest bleiben zwei Schlingen-Ziele: Seil und Zielscheibe.
const HINTS := {
	"Teil2_Baum/HinweisHebel": "Oben ist der Hebel für den Weg zur Höhle!",
	"Teil2_Baum/HinweisSeil": "Ziel 1 von 2: der rote Knoten am Seil.\n%s halten, zielen, loslassen.",
	"Teil2_Baum/HinweisScheibe": "Ziel 2 von 2: die Zielscheibe am Stamm.\n%s halten, zielen, loslassen.",
}
const WATER := "Wasser"
## Diesen Schützen lockt der befreite Dorfbewohner weg.
const FRIEND_LURES := "WipfelSchuetze"

@onready var archers: Node3D = $Bogenschuetzen


func _ready() -> void:
	var level := get_parent()
	_remove_monkeys(level)
	_sunny(level)
	var water := level.get_node_or_null(WATER)
	for archer in archers.get_children():
		if water and archer.get("water") != null:
			archer.set("water", archer.get_path_to(water))
	if not GameState.has_item(SLING):
		GameState.add_item(SLING)
	_friend_helps()
	for path in HINTS:
		var hint := level.get_node_or_null(path)
		if hint:
			hint.set("hint", HINTS[path])
	if GameState.checkpoint_id == "":
		var text := "Zurück am großen Baum.\nDie feindlichen Dorfleute lauern jetzt mit Pfeil und Bogen!"
		if Decisions.villager_freed():
			text += "\nDer Dorfbewohner aus dem Käfig lockt den Schützen im Wipfel weg."
		GameState.flash_message.call_deferred(text, 5.0)


## Folge der Entscheidung in Level 2 (scripts/decisions.gd): Wer den Gefangenen befreit hat,
## hat einen Freund. Er lockt den Schützen im Wipfel weg, der Weg nach oben ist leichter.
func _friend_helps() -> void:
	if not Decisions.villager_freed():
		return
	var top := archers.get_node_or_null(FRIEND_LURES)
	if top:
		top.queue_free()


## Sonniger Tag statt Regenwetter: eigener Himmel und eigenes Licht (Kopien, die Szene von
## Level 3 bleibt unverändert).
func _sunny(level: Node) -> void:
	var world := level.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world and world.environment:
		var env := world.environment.duplicate() as Environment
		if env.sky and env.sky.sky_material is ProceduralSkyMaterial:
			env.sky = env.sky.duplicate() as Sky
			var sky := env.sky.sky_material.duplicate() as ProceduralSkyMaterial
			sky.sky_top_color = Color(0.24, 0.48, 0.82)
			sky.sky_horizon_color = Color(0.68, 0.8, 0.9)
			# Unterhalb des Horizonts (hinter dem Wasserrand) blau wie das Wasser statt dunkel.
			sky.ground_horizon_color = Color(0.5, 0.68, 0.82)
			sky.ground_bottom_color = Color(0.2, 0.42, 0.6)
			sky.sun_angle_max = 40.0
			env.sky.sky_material = sky
		env.ambient_light_energy = 1.0
		# Kein Dunst im Level: Nebel gibt es nur noch am Rand (EdgeFog).
		env.fog_enabled = false
		env.adjustment_saturation = 1.0
		env.adjustment_brightness = 1.05
		world.environment = env
	var sun := level.get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	if sun:
		sun.light_color = Color(1.0, 0.94, 0.82)
		sun.light_energy = 1.35
		sun.directional_shadow_max_distance = 90.0


func _remove_monkeys(level: Node) -> void:
	for path in MONKEY_NODES:
		var node := level.get_node_or_null(path)
		if node:
			node.get_parent().remove_child(node)
			node.queue_free()
	for node in level.find_children("*", "Node3D", true, false):
		var script := node.get_script() as Script
		if script and script.resource_path == MONKEY_SCRIPT:
			node.get_parent().remove_child(node)
			node.queue_free()


## Wie viele Bogenschützen noch stehen (für Tests und Hinweise).
func archers_left() -> int:
	var count := 0
	for archer in archers.get_children():
		if not archer.get("is_defeated"):
			count += 1
	return count
