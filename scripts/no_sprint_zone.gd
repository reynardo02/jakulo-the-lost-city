extends Area3D
## Hier kann der Spieler nicht sprinten (Affenschlucht in Level 2: wer durchrennt, soll
## nicht einfach allen Steinen davonlaufen). Ein laufender Sprint endet beim Betreten.

@export var message: String = "Zu eng und zu gefährlich zum Sprinten."


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player") and "sprint_blocks" in body:
		body.sprint_blocks += 1
		body.sprint_block_message = message
		body.is_sprinting = false


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player") and "sprint_blocks" in body:
		body.sprint_blocks = maxi(0, body.sprint_blocks - 1)
