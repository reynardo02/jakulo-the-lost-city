extends CharacterBody3D
## Großer Skorpion (Level 4). Liegt still, bis der Spieler in Sichtweite ist, und kriecht dann
## langsam am Boden auf ihn zu. Schleichen hilft nicht: er bemerkt den Spieler in jedem Fall.
## Wer ihm zu nahe kommt, wird gestochen und zurückgestoßen, deshalb kommt man nicht an ihm
## vorbei. Ein Treffer mit der Schlinge erledigt ihn, dann verschwindet er.

signal defeated

## Ab dieser Entfernung (m) kriecht er los. Nur auf etwa gleicher Höhe (siehe max_height_diff).
@export var notice_radius: float = 15.0
@export var max_height_diff: float = 2.5
@export var crawl_speed: float = 1.3
## Stich: Abstand (m) zwischen Mittelpunkten, ab dem er zusticht.
@export var sting_radius: float = 2.4
@export var sting_cooldown: float = 1.4
@export var knockback_force: float = 7.0
@export var note_id: String = "scorpion"
## Nur losgehen, wenn er den Spieler wirklich sieht (keine Wand dazwischen), z. B. im
## Labyrinth von Level 5. Verliert er ihn aus den Augen, bleibt er stehen.
@export var needs_sight: bool = false

var is_dead := false

var _active := false
var _sting_timer := 0.0
var _noted := false

@onready var _model: Node3D = $Model
@onready var _model_base_y: float = _model.position.y


func _ready() -> void:
	add_to_group("sling_target")
	add_to_group("blast_victim")


## Dynamit in der Nähe (dynamite.gd).
func blast_hit() -> void:
	sling_hit()


func can_be_hit() -> bool:
	return not is_dead


func get_sling_point() -> Vector3:
	return global_position + Vector3.UP * 0.8


func get_sling_radius() -> float:
	return 1.6


func sling_hit() -> void:
	if is_dead:
		return
	is_dead = true
	remove_from_group("sling_target")
	set_physics_process(false)
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	defeated.emit()
	GameState.flash_message("Getroffen! Der Skorpion verschwindet.", 1.6)
	var tween := create_tween().set_parallel()
	tween.tween_property(_model, "scale", Vector3.ONE * 0.05, 0.45).set_ease(Tween.EASE_IN)
	tween.tween_property(_model, "position:y", _model_base_y - 0.3, 0.45)
	tween.chain().tween_callback(queue_free)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y += get_gravity().y * delta
	else:
		velocity.y = 0.0
	if global_position.y < -20.0:
		queue_free()
		return
	_sting_timer -= delta
	velocity.x = 0.0
	velocity.z = 0.0
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null:
		_maybe_note(player)
		var flat := player.global_position - global_position
		var height := absf(flat.y)
		flat.y = 0.0
		var distance := flat.length()
		var sees := not needs_sight or _can_see(player)
		if not _active and distance <= notice_radius and height <= max_height_diff and sees:
			_active = true
		if _active and height <= max_height_diff and sees:
			var dir := flat.normalized() if distance > 0.05 else -global_basis.z
			_model.rotation.y = atan2(dir.x, dir.z)
			if distance <= sting_radius:
				_sting(player, dir)
			else:
				velocity.x = dir.x * crawl_speed
				velocity.z = dir.z * crawl_speed
				_bob(0.5)
	move_and_slide()


func _can_see(player: Node3D) -> bool:
	var from := global_position + Vector3.UP * 0.9
	var to := player.global_position + Vector3.UP * 1.0
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	var skip: Array[RID] = [get_rid()]
	if player is CollisionObject3D:
		skip.append((player as CollisionObject3D).get_rid())
	query.exclude = skip
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _sting(player: Node3D, dir: Vector3) -> void:
	if _sting_timer > 0.0:
		return
	_sting_timer = sting_cooldown
	if GameState.try_block(player, global_position):
		return
	GameState.hurt(player, "Der Skorpion sticht zu!")
	if player.has_method("knockback"):
		player.knockback(dir * knockback_force)


func _bob(amount: float) -> void:
	_model.position.y = _model_base_y + sin(Time.get_ticks_msec() * 0.008) * 0.05 * amount


func _maybe_note(player: Node3D) -> void:
	if _noted or note_id == "":
		return
	if global_position.distance_to(player.global_position) < notice_radius + 2.0:
		_noted = true
		GameState.unlock_note(note_id)
