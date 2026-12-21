extends "res://scripts/magic_portal.gd"

signal crossed
var traveler: Node3D
var open := false

func is_active() -> bool:
	return open

func set_open(value: bool) -> void:
	open = value
	_update_active(true)

func _on_body_entered(body: Node3D) -> void:
	if open and body == traveler:
		crossed.emit.call_deferred()
