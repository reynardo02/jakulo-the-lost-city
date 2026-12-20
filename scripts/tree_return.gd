extends Node
## Rückkehr zum großen Baum (Pauls Akt-1-Plan: "Großer Baum 2"). Hängt als Knoten "Rueckkehr"
## in scenes/level_3_return.tscn, einer geerbten Szene von level_3.tscn: Die Karte ist dieselbe,
## nur sind die Affen weg. Stattdessen lauern feindliche Dorfbewohner mit Pfeil und Bogen
## (scripts/tree_archer.gd, Kinder von "Bogenschuetzen"), unten im Sumpf und oben im Baum.
## Pfeile blockt man mit dem Schild, die Schützen schaltet ein Tritt aus.
##
## Den Rest regelt level_3_flow.gd mit return_mode = true: Flut wie beim ersten Mal, oben in der
## Krone der Hebel, danach die alte Cutscene mit dem Dorfbewohner, der den Höhleneingang zeigt.
## Das Portal dort führt nach Akt 2 (Level 4).

const MONKEY_SCRIPT := "res://scripts/sleeping_monkey.gd"
## Was zu den Affen gehört und bei der Rückkehr verschwindet (Pfade relativ zur Levelwurzel).
const MONKEY_NODES := [
	"Teil1_Sumpf/HinweisAffe",
	"Teil1_Sumpf/HinweisBande",
	"Teil1_Sumpf/Notiz_monkey",
	"Teil2_Baum/AffeAufAst",
]
## Das Wespennest vertreibt jetzt den Bogenschützen auf dem Ast statt der Affen.
const NEST := "Teil2_Baum/Wespennest"
const NEST_ARCHER := "AstSchuetze"
const WATER := "Wasser"

@onready var archers: Node3D = $Bogenschuetzen


func _ready() -> void:
	var level := get_parent()
	_remove_monkeys(level)
	var water := level.get_node_or_null(WATER)
	for archer in archers.get_children():
		if water and archer.get("water") != null:
			archer.set("water", archer.get_path_to(water))
	var nest := level.get_node_or_null(NEST)
	var target := archers.get_node_or_null(NEST_ARCHER)
	if nest and target:
		nest.set("scares", nest.get_path_to(target))
		nest.set("message", "Die Wespen jagen den Bogenschützen vom Ast!")
	if GameState.checkpoint_id == "":
		GameState.flash_message.call_deferred(
			"Zurück am großen Baum.\nDie feindlichen Dorfleute lauern jetzt mit Pfeil und Bogen!", 4.0)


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
