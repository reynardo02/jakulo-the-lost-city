extends RefCounted
## Juwelen von Akt 1 (und die schon vorhandenen aus Akt 2): welche es pro Level gibt und wo die
## neuen Verstecke liegen. GameState setzt beim Laden eines Levels die Verstecke aus SPOTS als
## scripts/secret_stash.gd ein, ohne dass die Level-Szenen geändert werden müssen.
##
## LEVEL_JEWELS: Level-ID -> pickup_flags aller Juwelen dieses Levels (für Zähler und Buch).
## Juwelen, die in einer Level-Szene liegen (z. B. Level 3, Akt 2) oder ein Level-Skript setzt
## (Wasserfall im Grünen Pfad), stehen hier nur mit ihrem Flag.
## "jewel_l1_3", "jewel_l2_3", "jewel_l3_3" liegen oben auf den hohen Vorsprüngen (Supersprung).
const LEVEL_JEWELS := {
	"level_1": ["jewel_l1_1", "jewel_l1_2", "jewel_l1_3"],
	"level_2": ["jewel_l2_1", "jewel_l2_2", "jewel_l2_3"],
	"green_path": ["jewel_gp_waterfall", "jewel_gp_2", "jewel_gp_3"],
	"level_3": ["jewel_l3_1", "jewel_l3_2", "jewel_l3_3"],
	"forgotten_temple": ["jewel_ft_1", "jewel_ft_2", "jewel_ft_3"],
	"inside_temple": ["jewel_it_1", "jewel_it_2", "jewel_it_3"],
	"peaceful_village": ["jewel_pv_1", "jewel_pv_2", "jewel_pv_3"],
	"sulfur_gorge": ["jewel_sg_1", "jewel_sg_2", "jewel_sg_3"],
	"level_4": ["jewel_l4_1", "jewel_l4_2"],
	"level_5": ["jewel_l5_1", "jewel_l5_2"],
	"cave_factory": ["jewel_cf_1", "jewel_cf_2"],
	"level_6": ["jewel_l6_2", "jewel_l6_3"],
	"level_7": ["jewel_l7_1", "jewel_l7_2"],
	"level_8": ["jewel_l8_1", "jewel_l8_2", "jewel_l8_3"],
	"level_9": ["jewel_l9_1", "jewel_l9_2"],
}

## Akt 1 in Spielreihenfolge (ohne Rückkehr zum Baum: die nutzt die Karte von Level 3).
const ACT_1 := ["level_1", "level_2", "green_path", "level_3", "forgotten_temple", "inside_temple",
	"peaceful_village", "sulfur_gorge"]

## Levels, die die Verstecke eines anderen Levels zeigen (gleiche Karte).
const SAME_MAP := {"tree_return": "level_3"}

## Neue Verstecke: Level-ID -> Liste von {flag, pos, rot (Grad um Y), gate, size, hint}.
## gate: "" frei, "gas" (Gasmaske), "dynamite" (Dynamit, Akt 2), "sling" (Schlinge).
## hint: Rätselhinweis im Buch (ab 18 Juwelen, Belohnung "Juwelenkompass").
const SPOTS := {
	"level_1": [
		{"flag": "jewel_l1_1", "pos": Vector3(80.0, 0, -101.5), "hint": "In einer Ecke der Jaguarlichtung."},
		{"flag": "jewel_l1_2", "pos": Vector3(-11.5, 0, -120.0), "rot": 90.0, "gate": "gas", "size": Vector3(9, 3.5, 7), "hint": "Wo der Pfad nach links in einer Sackgasse endet, steigt Gas auf."},
	],
	"level_2": [
		{"flag": "jewel_l2_1", "pos": Vector3(-20.0, 0, -189.5), "hint": "Im Dorf, in der Ecke links vom Eingang, unter den Augen der Wachen."},
		{"flag": "jewel_l2_2", "pos": Vector3(16.0, 0, -126.0), "gate": "sling", "sling_height": 5.0, "hint": "Über dem rechten Weg vor den Gruben hängt ein Korb."},
	],
	"green_path": [
		{"flag": "jewel_gp_2", "pos": Vector3(1.0, 0, -71.0), "gate": "sling", "sling_height": 5.5, "hint": "Über der kleinen Insel im See hängt ein Korb."},
		{"flag": "jewel_gp_3", "pos": Vector3(11.0, 0, -121.0), "gate": "dynamite", "hint": "Ein Geröllhaufen mit rotem Kreuz am Rand der Blumenwiese."},
	],
	"forgotten_temple": [
		{"flag": "jewel_ft_1", "pos": Vector3(-13.0, 0, -64.0), "hint": "Im Tempelhof, hinten links an der Mauer, nicht weit vom Gorillanest."},
		{"flag": "jewel_ft_2", "pos": Vector3(-20.0, 0, -200.0), "gate": "sling", "sling_height": 5.5, "hint": "Auf der Grasebene hängt links ein Korb über dem Gras."},
		{"flag": "jewel_ft_3", "pos": Vector3(20.0, 0, -246.0), "gate": "gas", "size": Vector3(6, 3.5, 10), "hint": "Rechts neben der Pyramide hängt Gas zwischen den Steinen."},
	],
	"inside_temple": [
		{"flag": "jewel_it_1", "pos": Vector3(-10.0, 0, -21.0), "hint": "Gleich in der ersten Halle, links vor dem Abgrund."},
		{"flag": "jewel_it_2", "pos": Vector3(14.0, 0, -118.0), "hint": "In der zweiten Halle hinter der Brücke, ganz rechts."},
		{"flag": "jewel_it_3", "pos": Vector3(-18.0, 0, -194.0), "gate": "dynamite", "hint": "In der dritten Halle liegt hinter der Brücke links Geröll mit rotem Kreuz."},
	],
	"peaceful_village": [
		{"flag": "jewel_pv_1", "pos": Vector3(-41.0, 0, -17.5), "hint": "Im giftigen Geheimgang, an der Biegung."},
		{"flag": "jewel_pv_2", "pos": Vector3(-6.0, 0, 15.0), "hint": "Unten am Dorfrand, hinter den Palmen."},
		{"flag": "jewel_pv_3", "pos": Vector3(13.0, 0, -6.0), "gate": "sling", "sling_height": 5.0, "hint": "Rechts im Dorf hängt ein Korb."},
	],
	"sulfur_gorge": [
		{"flag": "jewel_sg_1", "pos": Vector3(-6.5, 0, -33.5), "hint": "Im Geysirfeld, hinter dem zweiten Felsriegel ganz links."},
		{"flag": "jewel_sg_2", "pos": Vector3(5.0, 0, -234.0), "hint": "Tief in einer der Nischen im Wellengang."},
		{"flag": "jewel_sg_3", "pos": Vector3(-7.5, 0, -280.0), "gate": "dynamite", "hint": "Am Ende der Klamm liegt Geröll mit rotem Kreuz."},
	],
}


## Setzt die Verstecke für `level_id` in die geladene Szene.
static func spawn(scene: Node, level_id: String) -> void:
	var key: String = SAME_MAP.get(level_id, level_id)
	for spot: Dictionary in SPOTS.get(key, []):
		if scene.find_child("Versteck_" + str(spot.flag), false, false):
			continue
		var stash := Node3D.new()
		stash.name = "Versteck_" + str(spot.flag)
		stash.set_script(load("res://scripts/secret_stash.gd"))
		stash.set("flag", spot.flag)
		stash.set("gate", spot.get("gate", ""))
		if spot.has("size"):
			stash.set("gate_size", spot.size)
		if spot.has("sling_height"):
			stash.set("sling_height", spot.sling_height)
		# Weltkoordinaten: Level 1 hat eine um 180° gedrehte Wurzel.
		var world := Transform3D(Basis(Vector3.UP, deg_to_rad(float(spot.get("rot", 0.0)))), spot.pos)
		if scene is Node3D:
			world = (scene as Node3D).global_transform.affine_inverse() * world
		stash.transform = world
		scene.add_child(stash)


## Alle Juwel-Flags (für den Zähler).
static func all_flags() -> Array[String]:
	var result: Array[String] = []
	for id: String in LEVEL_JEWELS:
		for f: String in LEVEL_JEWELS[id]:
			result.append(f)
	return result


static func act_1_flags() -> Array[String]:
	var result: Array[String] = []
	for id: String in ACT_1:
		for f: String in LEVEL_JEWELS[id]:
			result.append(f)
	return result


## Hinweis zum Versteck eines Juwels ("" wenn es keinen gibt).
static func hint_for(flag: String) -> String:
	for id: String in SPOTS:
		for spot: Dictionary in SPOTS[id]:
			if spot.flag == flag:
				return str(spot.get("hint", ""))
	return str(EXTRA_HINTS.get(flag, ""))


## Hinweise zu Juwelen, die nicht über SPOTS gesetzt werden.
const EXTRA_HINTS := {
	"jewel_l9_1": "Auf einem Sims hoch über der Wendeltreppe.",
	"jewel_l9_2": "In der Augenkammer, hinter dem Altar.",
	"jewel_gp_waterfall": "Hinter dem Wasserfall am Blütenpfad.",
	"jewel_l3_1": "Am großen Baum, über eine Brücke aus Stämmen.",
	"jewel_l3_2": "Hoch oben in der Krone des großen Baums.",
	"jewel_l1_3": "Auf einem Vorsprung, den man nur mit dem Supersprung erreicht.",
	"jewel_l2_3": "Auf einem Vorsprung, den man nur mit dem Supersprung erreicht.",
	"jewel_l3_3": "Auf einem Vorsprung, den man nur mit dem Supersprung erreicht.",
}
