extends Area3D
## Treibsand (Level 4, Lehmhalle). Man kann kurz darüber laufen, dann zieht er einen hinunter.
## Solange der Spieler im Bereich auf dem Boden steht, wächst `sink` (0 bis 1): im Stand
## schneller, im Lauf langsamer. Er wird gebremst und sinkt sichtbar ein. Bei 1 ist er
## eingesogen (GameState.player_died). Auf festem Stein oder in der Luft (Sprung) geht `sink`
## schnell wieder zurück. Die begehbare Fläche ist ein flacher StaticBody darunter; dieser
## Bereich liegt als Kasten knapp darüber.

## Sekunden im Lauf, bis man eingesogen ist.
@export var walk_time := 1.6
## Sekunden im Stand.
@export var stand_time := 1.1
## So schnell geht das Einsinken auf festem Boden zurück (Anteil pro Sekunde).
@export var recover_rate := 2.5
## Tiefe (m), um die die Figur bei sink = 1 im Sand steckt.
@export var max_depth := 1.0
## Anteil der Laufgeschwindigkeit, der im Sand verloren geht (bei sink = 1).
@export var drag := 0.65

## Verschluckt: So schnell wird das Bild schwarz.
const BLACK_TIME := 0.25

var sink := 0.0
var _player: CharacterBody3D
var _visuals: Node3D
var _visual_home := Vector3.ZERO
var _inside := false
var _dead := false
var _hinted := false


func _ready() -> void:
	add_to_group("quicksand")
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)


func _on_enter(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	_player = body as CharacterBody3D
	_inside = true
	if _visuals == null:
		_visuals = _player.get_node_or_null("visuals") as Node3D
		if _visuals:
			_visual_home = _visuals.position
	if not _hinted:
		_hinted = true
		GameState.unlock_note("quicksand")
		GameState.flash_message("Treibsand! Nicht stehen bleiben, von Stein zu Stein.", 2.6)


func _on_exit(body: Node3D) -> void:
	if body == _player:
		_inside = false


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player):
		return
	var on_sand := _inside and _player.is_on_floor() and _on_sand_surface()
	if _dead:
		# Verschluckt: weiter hinunter, nicht wieder auftauchen, bis das Level neu lädt.
		sink += delta / stand_time
	elif on_sand:
		var moving := Vector2(_player.velocity.x, _player.velocity.z).length() > 0.6
		sink += delta / (walk_time if moving else stand_time)
		# Der Sand hält die Füße fest: Laufen wird zäh.
		var flat := Vector3(_player.velocity.x, 0.0, _player.velocity.z)
		if _player.has_method("add_push"):
			_player.add_push(-flat * drag * clampf(0.35 + sink, 0.0, 1.0))
	else:
		sink = maxf(0.0, sink - recover_rate * delta)
	_apply_visual()
	if sink >= 1.0 and not _dead:
		_dead = true
		GameState.flash_message("Der Treibsand hat dich verschluckt.", 2.0)
		GameState.fade_to_black(BLACK_TIME)
		GameState.player_died(_player, 0.6)


## Steht der Spieler auf dem Sand und nicht auf einem Stein (die Steine liegen höher)?
## Per Strahl nach unten: Die Kollisionen von move_and_slide fehlen im Lauf in den meisten
## Bildern, deshalb sank man früher beim Rennen gar nicht ein.
func _on_sand_surface() -> bool:
	var from := _player.global_position + Vector3.UP * 0.4
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 0.9, _player.collision_mask, [_player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and (hit.collider as Node).is_in_group("quicksand_floor")


## Der erste Schritt sackt sofort sichtbar ab, danach geht es gleichmäßig tiefer.
func _apply_visual() -> void:
	if not is_instance_valid(_visuals):
		return
	_visuals.position = _visual_home + Vector3.DOWN * (max_depth * (1.0 - pow(1.0 - clampf(sink, 0.0, 1.0), 1.7)) + maxf(sink - 1.0, 0.0) * max_depth)


func _exit_tree() -> void:
	if is_instance_valid(_visuals):
		_visuals.position = _visual_home
