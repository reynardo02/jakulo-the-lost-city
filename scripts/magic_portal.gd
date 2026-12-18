extends Node3D
## Magisches Portal am Levelende: Betritt der Spieler die PortalArea, ist das Level geschafft.
## Mit required_flag bleibt es verschlossen, bis das Flag im GameState gesetzt ist:
## verschlossen = schwarze Fläche + Barrier-Kollision (man kommt nicht durch),
## offen = blau schimmernde Fläche, Barrier aus, Durchlaufen beendet das Level.

## Szene des nächsten Levels. Leer lassen, solange es noch kein Folgelevel gibt.
@export_file("*.tscn") var next_scene: String = ""
## GameState-Flag, das das Portal öffnet (z. B. "book_read"). Leer = immer offen.
@export var required_flag: String = ""
@export var locked_hint: String = "Das Portal ist verschlossen.\nVielleicht verrät das alte Buch mehr."

@onready var _portal_area: Area3D = $PortalArea
@onready var _void: Node3D = $Void
@onready var _glow: OmniLight3D = $Glow
@onready var _barrier: StaticBody3D = get_node_or_null("Barrier")

## Dauer der Überblendung schwarz -> blau beim Öffnen (Sekunden)
const OPEN_FADE := 1.5
const GLOW_ENERGY := 0.8

var _void_mat: ShaderMaterial
var _fade: Tween


func _ready() -> void:
	_portal_area.body_entered.connect(_on_body_entered)
	GameState.flag_set.connect(_on_flag_set)
	# Eigene Materialkopie, damit jedes Portal seinen Zustand für sich hat
	var mesh_inst := _void as MeshInstance3D
	if mesh_inst and mesh_inst.mesh and mesh_inst.mesh.surface_get_material(0) is ShaderMaterial:
		_void_mat = mesh_inst.mesh.surface_get_material(0).duplicate()
		mesh_inst.material_override = _void_mat
	_update_active(false)


func is_active() -> bool:
	return required_flag == "" or GameState.has_flag(required_flag)


func _update_active(animate: bool) -> void:
	var active := is_active()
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


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	if is_active():
		GameState.level_completed(body, next_scene)
	else:
		GameState.flash_message(locked_hint, 2.5)
