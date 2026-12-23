extends Node3D
## Magisches Portal am Levelende: Betritt der Spieler die PortalArea, ist das Level geschafft.
## Mit required_flag bleibt es verschlossen, bis das Flag im GameState gesetzt ist:
## verschlossen = schwarze Fläche + Barrier-Kollision (man kommt nicht durch),
## offen = blau schimmernde Fläche, Barrier aus, Durchlaufen beendet das Level.

## Szene des nächsten Levels. Leer lassen, solange es noch kein Folgelevel gibt.
@export_file("*.tscn") var next_scene: String = ""
## GameState-Flag, das das Portal öffnet (z. B. "book_read"). Leer = immer offen.
@export var required_flag: String = ""
## Abstand von der Mitte zum Wegrand in lokalen Portaleinheiten.
@export_range(3.2, 20.0) var rock_half_width := 5.6
const ROCK_WING := preload("res://assets/ruins/portal_wing.glb")
## Freie Sicht: ohne Felsbogen und Felsflügel, nur der Torrahmen steht.
## Die Flanken bleiben als unsichtbare Kollision, damit niemand ums Portal läuft.
@export var open_view := false
@export var locked_hint: String = "Das Portal ist verschlossen.\nVielleicht verrät das alte Buch mehr."
## Das Portal öffnet sich erst, wenn der Spieler die Trinkflasche hat (Level 2: sie liegt
## direkt davor und soll nicht liegen bleiben).
@export var require_bottle := false
@export var bottle_hint: String = "Nimm zuerst die Trinkflasche mit."

@onready var _portal_area: Area3D = $PortalArea
@onready var _void: Node3D = $Void
@onready var _glow: OmniLight3D = $Glow
@onready var _barrier: StaticBody3D = get_node_or_null("Barrier")

## Dauer der Überblendung schwarz -> blau beim Öffnen (Sekunden)
const OPEN_FADE := 1.5
const GLOW_ENERGY := 0.8

var _void_mat: ShaderMaterial
var _fade: Tween
var _shown_active := false


func _ready() -> void:
	_close_sides()
	_portal_area.body_entered.connect(_on_body_entered)
	GameState.flag_set.connect(_on_flag_set)
	if require_bottle:
		GameState.bottle_changed.connect(_on_bottle_changed)
	# Eigene Materialkopie, damit jedes Portal seinen Zustand für sich hat
	var mesh_inst := _void as MeshInstance3D
	if mesh_inst and mesh_inst.mesh and mesh_inst.mesh.surface_get_material(0) is ShaderMaterial:
		_void_mat = mesh_inst.mesh.surface_get_material(0).duplicate()
		mesh_inst.material_override = _void_mat
	_update_active(false)


func _gray_stone(part: Node3D) -> void:
	for mesh: MeshInstance3D in part.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = preload("res://assets/ruins/materials/portal_stone.tres")


func _close_sides() -> void:
	if open_view and has_node("Felsbogen"):
		$Felsbogen.queue_free()
	else:
		_gray_stone($Felsbogen if has_node("Felsbogen") else $Collision)
	# Die Pfeiler reichen bis x = ±1,9. Die Flanken überlappen sie leicht.
	var width := rock_half_width - 1.8
	var box := BoxShape3D.new()
	box.size = Vector3(width, 5.0, 1.55)
	var extra := rock_half_width - 3.2
	var count := ceili(extra / 3.0)
	for side in [-1, 1]:
		var shape := CollisionShape3D.new()
		shape.name = "FelsLinks" if side < 0 else "FelsRechts"
		shape.shape = box
		shape.position = Vector3(side * (1.8 + width * 0.5), 2.0, 0)
		$Collision.add_child(shape)
		if open_view:
			continue
		for i in count:
			var wing := ROCK_WING.instantiate() as Node3D
			var span := extra / count
			wing.position = Vector3(side * (3.2 + (i + 0.5) * span), 0, 0)
			wing.scale = Vector3((span + 0.5) / 3.0, 1.0 - 0.08 * i, 1.0)
			wing.rotation.y = PI if (i + side + 1) % 2 == 0 else 0.0
			add_child(wing)
			_gray_stone(wing)


func is_active() -> bool:
	if require_bottle and not GameState.has_bottle:
		return false
	return required_flag == "" or GameState.has_flag(required_flag)


func _update_active(animate: bool) -> void:
	var active := is_active()
	_shown_active = active
	if _barrier:
		for shape in _barrier.get_children():
			if shape is CollisionShape3D:
				shape.set_deferred("disabled", active)
	if _void_mat == null:
		# Altes Portal ohne Shader (z. B. portal_gate.tscn): Fläche nur zeigen, wenn offen
		_void.visible = active
		_glow.visible = active
		return
	_void.visible = true
	_glow.visible = active
	var target := 1.0 if active else 0.0
	if _fade:
		_fade.kill()
	if animate:
		_fade = create_tween().set_parallel()
		_fade.tween_property(_void_mat, "shader_parameter/activation", target, OPEN_FADE)
		_glow.light_energy = 0.0
		_fade.tween_property(_glow, "light_energy", GLOW_ENERGY * target, OPEN_FADE)
	else:
		_void_mat.set_shader_parameter("activation", target)
		_glow.light_energy = GLOW_ENERGY * target


func _on_flag_set(id: String) -> void:
	if id == required_flag:
		_update_active(true)


## Trinken meldet sich auch hier: nur bei einem Wechsel offen/zu neu einblenden.
func _on_bottle_changed(_full: bool) -> void:
	if is_active() != _shown_active:
		_update_active(true)


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	if is_active():
		GameState.level_completed(body, next_scene)
	elif require_bottle and not GameState.has_bottle and (required_flag == "" or GameState.has_flag(required_flag)):
		GameState.flash_message(bottle_hint, 2.5)
	else:
		GameState.flash_message(locked_hint, 2.5)
