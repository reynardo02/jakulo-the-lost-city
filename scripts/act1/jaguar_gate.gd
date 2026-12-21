extends "res://scripts/magic_portal.gd"

signal crossed
var open := false

func is_active() -> bool:
	return open

func unlock() -> void:
	open = true
	_update_active(true)

func _on_body_entered(body: Node3D) -> void:
	if open and body == get_node("../Jaguar"):
		crossed.emit.call_deferred()
