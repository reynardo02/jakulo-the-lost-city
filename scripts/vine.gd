extends Node3D
## Liane im Pitfall-Stil:
## Hängt still, bis der Spieler sie im Sprung greift. Dann schwingt sie als Pendel
## in Laufrichtung des Spielers. Nach dem Loslassen pendelt sie langsam aus.
##
## Zwei Varianten:
## - Script an ein eigenes 3D-Modell hängen (z. B. Meshy-.glb): Das Modell wird
##   automatisch vermessen und schwingt um seinen obersten Punkt.
## - Script an einen leeren Node3D hängen: Es wird ein einfaches Seil erzeugt
##   (Node dann an den Aufhängepunkt oben setzen).

@export var length: float = 6.0                  # Seillänge (nur ohne eigenes Modell)
@export var min_swing_speed: float = 7.0         # Mindest-Schwung beim Greifen (m/s)
@export var max_swing_speed: float = INF          # Höchst-Schwung beim Greifen (m/s), begrenzt den Ausschlag
@export var max_angle_deg: float = 80.0          # maximaler Ausschlag
@export var damping_with_player: float = 0.0     # Dämpfung, während der Spieler hängt
@export var damping_without_player: float = 1.5  # Dämpfung nach dem Loslassen (pendelt aus)
@export var grab_radius: float = 0.8             # Dicke des Greifbereichs
@export var rope_color: Color = Color(0.25, 0.45, 0.15)
@export var climb_top: float = 0.5               # so nah am Aufhängepunkt kann man höchstens hängen
@export var climb_feet_clearance: float = 2.3    # Hände bleiben so weit über dem Boden (2 m Körper + 0,3 m Luft)
@export var note_id: String = "vine"            # Notiz im Buch, die beim ersten Greifen freigeschaltet wird

var pivot: Node3D
var grab_area: Area3D

var angle: float = 0.0             # aktueller Ausschlag (rad)
var angular_velocity: float = 0.0  # rad/s
var swing_yaw: float = 0.0         # Schwingrichtung (lokal, um Y)
var has_player: bool = false
var hold_distance: float = 0.0     # Abstand Aufhängepunkt -> Hände des Spielers

var prev_hold: Vector3
var hold_velocity: Vector3 = Vector3.ZERO

@onready var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

func _ready() -> void:
	# Liane vor dem Spieler berechnen, damit er nicht einen Frame hinterherhängt (Ruckeln)
	process_physics_priority = -10

	var model_parts: Array[Node] = get_children()

	# Skalierung in die Modellteile übernehmen, damit Pendel & Kollision unverzerrt sind
	var node_scale := scale
	if not node_scale.is_equal_approx(Vector3.ONE):
		for part in model_parts:
			if part is Node3D:
				part.transform = Transform3D(Basis.from_scale(node_scale), Vector3.ZERO) * part.transform
		scale = Vector3.ONE

	pivot = Node3D.new()
	add_child(pivot)

	if _has_meshes(model_parts):
		# Eigenes Modell: oberen Punkt finden, dort aufhängen
		var box := _local_aabb(model_parts)
		length = box.size.y
		pivot.position = Vector3(box.get_center().x, box.end.y, box.get_center().z)
		for part in model_parts:
			part.reparent(pivot, true)
	else:
		_create_rope()

	# Greifbereich: Kapsel entlang des ganzen Seils
	grab_area = Area3D.new()
	# Der Spieler liegt auf Ebene 2 (seit PR 32), mit Maske 1 fand die Liane ihn nicht mehr.
	grab_area.collision_layer = 0
	grab_area.collision_mask = 1 | 2
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = grab_radius
	capsule.height = length + grab_radius * 2.0
	shape.shape = capsule
	grab_area.add_child(shape)
	grab_area.position = Vector3(0, -length / 2.0, 0)
	pivot.add_child(grab_area)

	hold_distance = length
	prev_hold = get_hold_position()

func _create_rope() -> void:
	var rope := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.05
	mesh.bottom_radius = 0.05
	mesh.height = length
	mesh.radial_segments = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = rope_color
	mesh.material = mat
	rope.mesh = mesh
	rope.position = Vector3(0, -length / 2.0, 0)
	pivot.add_child(rope)

func _has_meshes(nodes: Array[Node]) -> bool:
	for n in nodes:
		if n is MeshInstance3D or not n.find_children("*", "MeshInstance3D", true, false).is_empty():
			return true
	return false

func _local_aabb(nodes: Array[Node]) -> AABB:
	var to_local := global_transform.affine_inverse()
	var result := AABB()
	var first := true
	for n in nodes:
		var meshes: Array[Node] = n.find_children("*", "MeshInstance3D", true, false)
		if n is MeshInstance3D:
			meshes.append(n)
		for m in meshes:
			var mi := m as MeshInstance3D
			var box: AABB = (to_local * mi.global_transform) * mi.get_aabb()
			result = box if first else result.merge(box)
			first = false
	return result

func _physics_process(delta: float) -> void:
	# Pendel-Physik: θ'' = -(g/L)·sin(θ) - Dämpfung·θ'
	var pend_len := maxf(hold_distance, 0.5)
	var damping := damping_with_player if has_player else damping_without_player
	angular_velocity += (-(gravity / pend_len) * sin(angle) - damping * angular_velocity) * delta
	angle += angular_velocity * delta

	var max_angle := deg_to_rad(max_angle_deg)
	if absf(angle) > max_angle:
		angle = clampf(angle, -max_angle, max_angle)
		angular_velocity = 0.0

	# Ohne Spieler ganz zur Ruhe kommen
	if not has_player and absf(angle) < 0.002 and absf(angular_velocity) < 0.01:
		angle = 0.0
		angular_velocity = 0.0

	pivot.rotation = Vector3(0.0, swing_yaw, angle)

	var hold := get_hold_position()
	hold_velocity = (hold - prev_hold) / delta
	prev_hold = hold

	# Jeden Frame prüfen, ob der Spieler im Greifbereich ist
	if not has_player:
		for body in grab_area.get_overlapping_bodies():
			if body.has_method("grab_vine"):
				body.grab_vine(self)
				break

## Wird vom Spieler beim Greifen aufgerufen
func attach(player_velocity: Vector3, hand_position: Vector3) -> void:
	has_player = true
	GameState.unlock_note(note_id)

	# Dort festhalten, wo die Hände das Seil berühren
	hold_distance = clampf(pivot.global_position.y - hand_position.y, 0.5, length)
	prev_hold = get_hold_position()

	# Nur anschubsen, wenn die Liane (fast) ruhig hängt
	if absf(angle) > 0.05 or absf(angular_velocity) > 0.2:
		return

	var horizontal := Vector3(player_velocity.x, 0.0, player_velocity.z)
	if horizontal.length() > 0.1:
		# Schwingrichtung = Laufrichtung des Spielers (in lokale Koordinaten umrechnen)
		var local_dir := global_transform.basis.inverse() * horizontal
		local_dir.y = 0.0
		local_dir = local_dir.normalized()
		swing_yaw = atan2(-local_dir.z, local_dir.x)

	var speed := clampf(horizontal.length(), min_swing_speed, max_swing_speed)
	angular_velocity = speed / hold_distance

## Klettern: verschiebt den Haltepunkt entlang der Liane (positiv = nach unten).
## Weiter unten ist das Pendel länger, der Spieler schwingt also weiter aus.
func climb(distance: float) -> void:
	var before := get_hold_position()
	# unten so weit, dass die Füße beim ruhigen Hängen noch über dem Boden (y = 0) bleiben
	var lowest := minf(length, pivot.global_position.y - climb_feet_clearance)
	hold_distance = clampf(hold_distance + distance, minf(climb_top, lowest), lowest)
	# die Kletterbewegung selbst soll nicht als Schwung beim Loslassen zählen
	prev_hold += get_hold_position() - before

## Wird vom Spieler beim Loslassen aufgerufen
func detach() -> void:
	has_player = false

func get_hold_position() -> Vector3:
	return pivot.global_transform * Vector3(0.0, -hold_distance, 0.0)

func get_hold_velocity() -> Vector3:
	return hold_velocity

## Richtung vom Haltepunkt zum Aufhängepunkt (Körperachse des Spielers)
func get_rope_up() -> Vector3:
	return pivot.global_basis.y.normalized()

## Horizontale Richtung, in die die Liane zuerst ausschwingt
func get_swing_direction() -> Vector3:
	var d := global_basis * (Basis(Vector3.UP, swing_yaw) * Vector3.RIGHT)
	d.y = 0.0
	return d.normalized()
