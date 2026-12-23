extends Area3D
## Treibsand (Level 4, Lehmhalle). Man kann kurz darüber laufen, dann zieht er einen hinunter.
## Solange der Spieler im Bereich auf dem Boden steht, wächst `sink` (0 bis 1): im Stand
## schneller, im Lauf langsamer. Er wird gebremst und sinkt sichtbar ein. Bei 1 ist er
## eingesogen (GameState.player_died). Auf festem Stein oder in der Luft (Sprung) geht `sink`
## schnell wieder zurück. Die begehbare Fläche ist ein flacher StaticBody darunter; dieser
## Bereich liegt als Kasten knapp darüber.

## Sekunden im Lauf, bis man eingesogen ist.
@export var walk_time := 1.25
## Sekunden im Stand.
@export var stand_time := 0.7
## So schnell geht das Einsinken auf festem Boden zurück (Anteil pro Sekunde).
@export var recover_rate := 2.5
## Tiefe (m), um die die Figur bei sink = 1 im Sand steckt.
@export var max_depth := 1.0
## Anteil der Laufgeschwindigkeit, der im Sand verloren geht (bei sink = 1).
@export var drag := 0.65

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
	if on_sand and not _dead:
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
		GameState.player_died(_player, 0.6)


## Steht der Spieler auf dem Sand und nicht auf einem Stein (die Steine liegen höher)?
func _on_sand_surface() -> bool:
	var count := _player.get_slide_collision_count()
	for i in count:
		var col := _player.get_slide_collision(i)
		var other := col.get_collider() as Node
		if other and other.is_in_group("quicksand_floor"):
			return true
	return false


func _apply_visual() -> void:
	if not is_instance_valid(_visuals):
		return
	_visuals.position = _visual_home + Vector3.DOWN * max_depth * smoothstep(0.0, 1.0, sink)


func _exit_tree() -> void:
	if is_instance_valid(_visuals):
		_visuals.position = _visual_home
