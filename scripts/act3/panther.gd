extends "res://scripts/jaguar.gd"
## Schwarzer Panther am leeren Lager (Level 7). Jagt wie der Jaguar, gibt aber nicht vom Ausweichen
## auf: Nach dem Sprung liegt er kurz am Boden, dann trifft ihn ein Tritt. Nach drei Treffern
## bricht er durchs Dickicht und macht den Weg frei. Trifft der Panther, wirft er Leo um.

const YELP := preload("res://assets/music/sounds/jaguar_growl.wav")

var hits := 0
var kick_reach := 0.9
var _tint: Array[StandardMaterial3D] = []
var _shove := Vector3.ZERO


func _ready() -> void:
	super()
	if is_queued_for_deletion():
		return
	add_to_group("kick_target")
	recover_time = 1.9
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var mat := (mesh.mesh.surface_get_material(i) as BaseMaterial3D).duplicate() as StandardMaterial3D
			mat.albedo_color = Color(0.17, 0.17, 0.21)
			mat.roughness = 0.5
			mat.metallic = 0.0
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.2, 0.1)
			mat.emission_energy_multiplier = 0.0
			mesh.set_surface_override_material(i, mat)
			_tint.append(mat)


func _warn_text() -> String:
	return "Jetzt rollen!  %s   ·   %d/%d" % [GameState.action_label("dodge"), hits, REQUIRED_DODGES]


func _dodged() -> void:
	GameState.flash_event("Er liegt am Boden. Tritt zu!  %s" % GameState.action_label("kick"), 1.5)


func _is_beaten() -> bool:
	return hits >= REQUIRED_DODGES


## Der Pfad fällt hier ab: direkt auf den Spieler zu statt über das flache Suchgitter.
func _chase_direction(_player_body: CharacterBody3D, flat: Vector3, _delta: float) -> Vector3:
	return flat.normalized()


func can_be_kicked() -> bool:
	return state == State.RECOVER and _shove == Vector3.ZERO


func kick_hit(from: Vector3) -> void:
	hits += 1
	var away := global_position - from
	away.y = 0.0
	_shove = away.normalized() * 6.0
	_play(YELP, 1.5)
	_t = maxf(0.0, recover_time - 0.8)
	GameState.flash_event("Treffer!  %d/%d" % [hits, REQUIRED_DODGES], 1.0)
	for mat in _tint:
		mat.emission_energy_multiplier = 1.2
		create_tween().tween_property(mat, "emission_energy_multiplier", 0.0, 0.45)
	var squash := create_tween()
	squash.tween_property(_model, "rotation:z", 0.5, 0.1)
	squash.tween_property(_model, "rotation:z", 0.0, 0.35)


func _recover(delta: float, player: Node3D) -> void:
	super(delta, player)
	if state != State.RECOVER:
		_shove = Vector3.ZERO
	elif _shove != Vector3.ZERO:
		velocity.x = _shove.x
		velocity.z = _shove.z
		_shove = _shove.move_toward(Vector3.FORWARD * 0.001, delta * 14.0)
