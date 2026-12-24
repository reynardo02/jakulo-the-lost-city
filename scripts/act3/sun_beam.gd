extends Node3D
## Lichtstrahlen und Bronzespiegel im Grabviertel (Level 8). Ein Strahl startet an einer Quelle,
## läuft waagerecht und endet an der ersten Wand. Trifft er einen Spiegel (light_mirror.gd),
## geht er von dort in dessen Blickrichtung weiter. Trifft er ein Auge (`eyes`), meldet das
## Auge `lit`. trace() rechnet alles neu; danach stimmen `segments` und die sichtbaren Strahlen.

signal eye_lit(id: String)

const HIT := 0.75          ## m, so nah an der Mitte trifft der Strahl Spiegel und Augen
const LIMIT := 12          ## Spiegel pro Strahl, falls sich zwei gegenseitig anleuchten
const SHADER_CODE := "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 tint : source_color = vec3(1.0, 0.82, 0.45);
varying vec3 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float rim = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.6);
	float dust = 0.8 + 0.2 * sin(at.x * 3.1 + at.z * 2.7 + TIME * 0.9) * sin(at.y * 9.0 - TIME * 0.6);
	ALBEDO = tint * rim * dust;
	ALPHA = 1.0;
}"

var sources: Array[Dictionary] = []   ## pos, dir (waagerecht), on (Callable), tint
var mirrors: Array[Node3D] = []
var eyes: Array[Dictionary] = []      ## id, pos, lit
var segments: Array[PackedVector3Array] = []
var _shader: Shader
var _drawn := Node3D.new()


func _ready() -> void:
	_shader = Shader.new()
	_shader.code = SHADER_CODE
	add_child(_drawn)


func add_source(pos: Vector3, dir: Vector3, on: Callable, tint := Color(1.0, 0.82, 0.45)) -> void:
	sources.append({"pos": pos, "dir": dir.normalized(), "on": on, "tint": tint})


func add_eye(id: String, pos: Vector3) -> void:
	eyes.append({"id": id, "pos": pos, "lit": false})


func trace() -> void:
	segments.clear()
	for old in _drawn.get_children():
		old.queue_free()
	for mirror in mirrors:
		mirror.set_lit(false)
	for eye in eyes:
		eye.lit = false
	for source in sources:
		if source.on.call():
			_follow(source.pos, source.dir, source.tint)
	for eye in eyes:
		if eye.lit:
			eye_lit.emit(eye.id)


func _follow(from: Vector3, dir: Vector3, tint: Color) -> void:
	var last: Node3D = null
	for step in LIMIT:
		var query := PhysicsRayQueryParameters3D.create(from, from + dir * 40.0, 1)
		query.exclude = _loose_bodies()
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		var reach := 40.0 if hit.is_empty() else from.distance_to(hit.position)
		var next: Node3D = null
		for mirror in mirrors:
			var along := _distance_along(from, dir, mirror.beam_point())
			if mirror != last and mirror.present and along > 0.3 and along < reach + HIT:
				reach = along
				next = mirror
		for eye in eyes:
			var along := _distance_along(from, dir, eye.pos)
			if along > 0.3 and along < reach + HIT:
				eye.lit = true
				reach = along
				next = null
		var to := from + dir * reach
		segments.append(PackedVector3Array([from, to]))
		_draw_beam(from, to, tint)
		if next == null or next.is_lit():
			return
		next.set_lit(true)
		from = next.beam_point()
		dir = next.out_dir()
		last = next


## Entfernung entlang des Strahls bis zur engsten Stelle an `point`, -1 wenn er vorbeigeht.
func _distance_along(from: Vector3, dir: Vector3, point: Vector3) -> float:
	var to := point - from
	var along := to.dot(dir)
	return along if along > 0.0 and (to - dir * along).length() < HIT else -1.0


## Spieler und Wächter werfen keinen Schatten auf den Strahl.
func _loose_bodies() -> Array[RID]:
	var list: Array[RID] = []
	for mirror in mirrors:
		list.append(mirror.get_rid())
	for group in ["player", "stone_guard"]:
		for body in get_tree().get_nodes_in_group(group):
			if body is CollisionObject3D:
				list.append((body as CollisionObject3D).get_rid())
	return list


func _draw_beam(from: Vector3, to: Vector3, tint: Color) -> void:
	if from.distance_to(to) < 0.05:
		return
	for k: Array in [[0.05, 1.0], [0.16, 0.22]]:
		var tube := CylinderMesh.new()
		tube.top_radius = k[0]
		tube.bottom_radius = k[0]
		tube.height = from.distance_to(to)
		tube.radial_segments = 12
		tube.rings = 1
		tube.cap_top = false
		tube.cap_bottom = false
		var mat := ShaderMaterial.new()
		mat.shader = _shader
		mat.set_shader_parameter("tint", tint * k[1])
		var node := MeshInstance3D.new()
		node.mesh = tube
		node.material_override = mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_drawn.add_child(node)
		node.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, (to - from).normalized())), (from + to) / 2)
	var spot := OmniLight3D.new()
	spot.light_color = tint
	spot.light_energy = 1.1
	spot.omni_range = 5.0
	_drawn.add_child(spot)
	spot.global_position = to - (to - from).normalized() * 0.5
