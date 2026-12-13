extends Node
## Ablauf von Level 4. Der Dorfbewohner gibt am Eingang die Fackel.
## Die Trinkflasche bleibt Sache von GameState. Dieses Skript vergibt sie nicht.
## Nach dem Merge von PR #6 gilt: direktes Öffnen ab Level 3 (Index >= 2 in
## GameState.LEVELS) ruft grant_bottle(), ein Portal-Abschluss ohne Fund setzt
## _skip_debug_bottle und reicht die Flasche nicht nach. Level 4 steht in LEVELS.


func _ready() -> void:
	# Wer Level 3 geschafft hat, hat die Schlinge. Ein direkter Start im Editor
	# (F6) hat sie nicht, der Dunkelgang soll sie aber zeigen.
	if not GameState.has_item("sling"):
		GameState.add_item("sling")
	# Die Fackel gibt der Dorfbewohner am Eingang (Zeile im Knoten "Begruessung").
	# Ohne Wandfackel-Fund: wer das Level betritt, hat sie.
	if not GameState.has_torch:
		GameState.grant_torch()
		if not GameState.has_note("torch"):
			GameState.unlock_note("torch")
