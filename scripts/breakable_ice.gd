extends StaticBody3D
## Rissige Eisplatte, die man mit den Eispickeln aufschlägt (Taste ice_axe, wenn man davor steht).
## Kinder: "Form" (Kollision), "Platte" (sichtbares Eis), "Bereich" (Area3D vor der Platte),
## optional "Schimmer" (Licht dahinter, bleibt nach dem Aufschlagen an).
## flag_name: einmal offen, bleibt die Platte auch nach einem Tod offen.

signal broken

@export var flag_name: String = ""
@export var required_item: String = "ice_axe"
@export var hint: String = "R: Eisplatte aufschlagen"
## Schläge, bis die Platte bricht (jeder Druck ein Schlag).
@export var hits_needed: int = 2

var is_open := false
var _near := false
var _hits := 0


func _ready() -> void:
	add_to_group("breakable_ice")
	var area := get_node_or_null("Bereich") as Area3D
	if area:
		area.body_entered.connect(func(body: Node3D) -> void:
			if body.is_in_group("player"):
				_near = true
				_show_hint())
		area.body_exited.connect(func(body: Node3D) -> void:
			if body.is_in_group("player"):
				_near = false
				GameState.show_message(""))
	if flag_name != "" and GameState.has_flag(flag_name):
		_open(false)


func _unhandled_input(event: InputEvent) -> void:
	if is_open or not _near or not event.is_action_pressed("ice_axe"):
		return
	get_viewport().set_input_as_handled()
	if not GameState.has_item(required_item):
		GameState.flash_message("Das Eis ist zu hart. Mit Eispickeln ginge es.", 1.8)
		return
	hit()


## Ein Pickelschlag. Gibt true zurück, wenn die Platte danach offen ist.
func hit() -> bool:
	if is_open:
		return true
	_hits += 1
	_crack_effect()
	if _hits < hits_needed:
		return false
	if flag_name != "":
		GameState.set_flag(flag_name)
	_open(true)
	broken.emit()
	return true


func _show_hint() -> void:
	if is_open:
		return
	if GameState.has_item(required_item):
		GameState.show_message(hint)
	else:
		GameState.show_message("Hinter dem Eis schimmert Licht.")


func _crack_effect() -> void:
	var plate := get_node_or_null("Platte") as Node3D
	if plate == null:
		return
	var tween := create_tween()
	var base := plate.position
	tween.tween_property(plate, "position", base + Vector3(0.04, 0, 0), 0.04)
	tween.tween_property(plate, "position", base - Vector3(0.04, 0, 0), 0.06)
	tween.tween_property(plate, "position", base, 0.05)
	_shards(6)


func _open(animated: bool) -> void:
	is_open = true
	_near = false
	remove_from_group("breakable_ice")
	for shape in find_children("*", "CollisionShape3D", true, false):
		if shape.get_parent() == self:
			(shape as CollisionShape3D).set_deferred("disabled", true)
	collision_layer = 0
	var plate := get_node_or_null("Platte") as Node3D
	if plate:
		plate.visible = false
	if animated:
		_shards(28)
		GameState.show_message("")


func _shards(amount: int) -> void:
	var particles := CPUParticles3D.new()
	particles.one_shot = true
	particles.amount = amount
	particles.lifetime = 1.1
	particles.explosiveness = 0.95
	particles.direction = global_basis.z.normalized()
	particles.spread = 55.0
	particles.initial_velocity_min = 2.0
	particles.initial_velocity_max = 4.5
	particles.gravity = Vector3(0, -9.8, 0)
	particles.scale_amount_min = 0.5
	particles.scale_amount_max = 1.2
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.08, 0.08, 0.03)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.75, 0.88, 0.97)
	mat.roughness = 0.2
	mesh.material = mat
	particles.mesh = mesh
	add_child(particles)
	particles.position = Vector3(0, 1.2, 0.2)
	particles.emitting = true
	get_tree().create_timer(1.6).timeout.connect(particles.queue_free)
