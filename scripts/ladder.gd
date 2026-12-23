extends Node3D
## Holzleiter (Level 4, Pflichtschacht). Baut sich selbst: zwei Holme, Sprossen, oben ragen
## die Holme über die Kante, damit man die Leiter von Weitem sieht.
## Oben oder unten BENUTZEN: Die Figur klettert die ganze Leiter hinunter oder hinauf und steigt
## am anderen Ende ab. SPRINGEN lässt los. Lokales -Z zeigt von der Leiter weg (dorthin schaut
## der Kletterer mit dem Rücken), der Ursprung liegt am Fuß der Leiter.

@export var height := 6.0
## So weit ragen die Holme oben über die Kante.
@export var overhang := 1.1
@export var width := 0.62
@export var rung_step := 0.32
## Wo man oben absteigt (lokal, Füße, ohne height; hinter der Leiter auf der Kante).
@export var top_exit := Vector3(0, 0, 1.0)
## Wo man unten absteigt (lokal, Füße).
@export var bottom_exit := Vector3(0, 0, -0.9)
@export var climb_speed := 1.6
@export var reach := 1.3

const CLIMB_ANIM := "Ice_Climb"
const CLIMB_ANIM_RES := "res://assets/character/anims/ice_climb.res"
const WOOD_TEX := "res://assets/cave/textures/wood_planks_diffuse_1k.jpg"

var _player: CharacterBody3D
var _climbing := false
var _near := ""   # "top", "bottom" oder ""
var _tween: Tween
var _anim_player: AnimationPlayer
var _hint_shown := false


func _ready() -> void:
	add_to_group("ladder")
	_build()


func _process(_delta: float) -> void:
	if _climbing:
		return
	_player = get_tree().get_first_node_in_group("player") as CharacterBody3D
	if _player == null:
		return
	var local := to_local(_player.global_position)
	var flat := Vector2(local.x, local.z - top_exit.z)
	var was := _near
	_near = ""
	if absf(local.y - height) < 0.8 and flat.length() < reach:
		_near = "top"
	elif absf(local.y) < 0.8 and Vector2(local.x, local.z - bottom_exit.z).length() < reach:
		_near = "bottom"
	if _near != "" and was == "":
		var text := "Leiter hinunter: %s" if _near == "top" else "Leiter hinauf: %s"
		GameState.show_message(text % GameState.action_label("interact"))
		_hint_shown = true
	elif _near == "" and was != "" and _hint_shown:
		GameState.show_message("")
		_hint_shown = false


func _unhandled_input(event: InputEvent) -> void:
	if _climbing:
		if event.is_action_pressed("jump"):
			_let_go()
			get_viewport().set_input_as_handled()
		return
	if _near != "" and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_climb(_near == "top")


func is_climbing() -> bool:
	return _climbing


func _climb(down: bool) -> void:
	if _player == null:
		return
	_climbing = true
	GameState.show_message("")
	_player.velocity = Vector3.ZERO
	_player.set_physics_process(false)
	var face := global_basis.z.normalized()   # zur Leiter hin
	if _player.has_method("set_visual_orientation"):
		_player.set_visual_orientation(Vector3.UP, face)
	_start_anim()
	var hang := 0.42   # Abstand der Füße von den Sprossen
	var top_on := to_global(Vector3(0, height - 0.9, -hang))
	var bottom_on := to_global(Vector3(0, 0.05, -hang))
	var start := top_on if down else bottom_on
	var goal := bottom_on if down else top_on
	var exit := to_global(bottom_exit + Vector3(0, 0.05, 0)) if down else to_global(top_exit + Vector3(0, height + 0.05, 0))
	_tween = create_tween()
	_tween.tween_property(_player, "global_position", start, 0.35).set_trans(Tween.TRANS_SINE)
	_tween.tween_property(_player, "global_position", goal, start.distance_to(goal) / climb_speed)
	if not down:
		# oben über die Kante: erst hoch, dann nach vorn
		_tween.tween_property(_player, "global_position", Vector3(goal.x, exit.y, goal.z), 0.35).set_trans(Tween.TRANS_SINE)
	_tween.tween_property(_player, "global_position", exit, 0.35).set_trans(Tween.TRANS_SINE)
	_tween.tween_callback(_finish)


func _let_go() -> void:
	if _tween:
		_tween.kill()
	_finish()
	if is_instance_valid(_player):
		_player.velocity = -global_basis.z.normalized() * 1.2


func _finish() -> void:
	_climbing = false
	_stop_anim()
	if is_instance_valid(_player):
		_player.set_physics_process(true)
	_near = ""


func _start_anim() -> void:
	var tree := _player.get("animation_tree") as AnimationTree
	if tree == null or not ResourceLoader.exists(CLIMB_ANIM_RES):
		return
	var anim_player := tree.get_node_or_null(tree.anim_player) as AnimationPlayer
	if anim_player == null:
		return
	var library := anim_player.get_animation_library(&"extra")
	if library == null:
		library = AnimationLibrary.new()
		anim_player.add_animation_library(&"extra", library)
	if not library.has_animation(CLIMB_ANIM):
		library.add_animation(CLIMB_ANIM, load(CLIMB_ANIM_RES))
	var anim := library.get_animation(CLIMB_ANIM)
	anim.loop_mode = Animation.LOOP_LINEAR
	_anim_player = anim_player
	tree.active = false
	anim_player.play("extra/" + CLIMB_ANIM)
	anim_player.speed_scale = 1.3


func _stop_anim() -> void:
	if not is_instance_valid(_anim_player):
		return
	_anim_player.speed_scale = 1.0
	_anim_player.stop()
	var tree := _player.get("animation_tree") as AnimationTree if is_instance_valid(_player) else null
	if tree:
		tree.active = true
	_anim_player = null


func _build() -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.62, 0.45, 0.3)
	if ResourceLoader.exists(WOOD_TEX):
		wood.albedo_texture = load(WOOD_TEX)
		wood.uv1_triplanar = true
		wood.uv1_scale = Vector3(1.6, 1.6, 1.6)
	wood.roughness = 0.85
	var total := height + overhang
	for side in [-1.0, 1.0]:
		var rail := MeshInstance3D.new()
		rail.name = "Holm" + ("L" if side < 0 else "R")
		var box := BoxMesh.new()
		box.size = Vector3(0.09, total, 0.07)
		rail.mesh = box
		rail.material_override = wood
		rail.position = Vector3(side * width * 0.5, total * 0.5, -0.05)
		# ganz leicht schief angelehnt
		rail.rotation.z = side * 0.01
		add_child(rail)
	var y := 0.3
	var i := 0
	while y < height + overhang - 0.2:
		var rung := MeshInstance3D.new()
		rung.name = "Sprosse%d" % i
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.028
		cyl.bottom_radius = 0.028
		cyl.height = width + 0.06
		cyl.radial_segments = 8
		rung.mesh = cyl
		rung.material_override = wood
		rung.rotation.z = PI / 2.0
		rung.position = Vector3(0, y, -0.05)
		add_child(rung)
		y += rung_step
		i += 1
	# Seil oben um die Holme gewickelt, damit die Leiter als festgemacht lesbar ist
	var rope := StandardMaterial3D.new()
	rope.albedo_color = Color(0.55, 0.47, 0.32)
	rope.roughness = 1.0
	for side in [-1.0, 1.0]:
		var knot := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.05
		torus.outer_radius = 0.09
		knot.mesh = torus
		knot.material_override = rope
		knot.position = Vector3(side * width * 0.5, height + 0.05, -0.05)
		add_child(knot)
