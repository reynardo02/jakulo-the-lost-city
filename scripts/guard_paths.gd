extends RefCounted
## Wegekarte für die Dorfwachen (scripts/guard.gd): ein Raster über dem Gebiet aller Wachen,
## in dem Häuser, Fässer und andere feste Körper (Physik-Ebene 1) und Stellen ohne Boden
## gesperrt sind. Wird beim ersten Alarm einmal pro Level gebaut und von allen Wachen geteilt.

const CELL := 0.5
const BODY_RADIUS := 0.42
const MARGIN := 6.0

var astar := AStarGrid2D.new()
var origin := Vector2.ZERO
var height := 0.0

## Karte für das Level dieser Wache (beim ersten Aufruf gebaut, hängt am Level und geht mit ihm).
static func for_guard(guard: Node3D) -> RefCounted:
	var host: Node = guard.owner if guard.owner else guard.get_parent()
	if host.has_meta(&"guard_paths"):
		return host.get_meta(&"guard_paths")
	var map: RefCounted = new()
	map._build(guard)
	host.set_meta(&"guard_paths", map)
	return map


func _build(guard: Node3D) -> void:
	var guards := guard.get_tree().get_nodes_in_group("guards")
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var exclude: Array[RID] = []
	var ys := 0.0
	for g in guards:
		var reach: float = float(g.get("pursuit_radius")) + MARGIN
		var a: Vector3 = g.get("_start")
		var b: Vector3 = a + (g.get("patrol_offset") as Vector3)
		for p in [a, b]:
			lo = Vector2(minf(lo.x, p.x - reach), minf(lo.y, p.z - reach))
			hi = Vector2(maxf(hi.x, p.x + reach), maxf(hi.y, p.z + reach))
		exclude.append((g as CollisionObject3D).get_rid())
		ys += a.y
	height = ys / maxf(guards.size(), 1)
	var player := guard.get_tree().get_first_node_in_group("player")
	if player is CollisionObject3D:
		exclude.append((player as CollisionObject3D).get_rid())
	origin = lo
	var size := Vector2i(ceili((hi.x - lo.x) / CELL), ceili((hi.y - lo.y) / CELL))
	astar.region = Rect2i(Vector2i.ZERO, size)
	astar.cell_size = Vector2.ONE * CELL
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	var space := guard.get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()
	shape.radius = BODY_RADIUS
	shape.height = 1.5
	var body := PhysicsShapeQueryParameters3D.new()
	body.shape = shape
	body.collision_mask = 1
	body.exclude = exclude
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = 1
	ray.exclude = exclude
	for x in size.x:
		for y in size.y:
			var p := to_world(Vector2i(x, y))
			body.transform = Transform3D(Basis(), p + Vector3.UP * 1.05)
			var solid := not space.intersect_shape(body, 1).is_empty()
			if not solid:
				ray.from = p + Vector3.UP * 0.5
				ray.to = p + Vector3.DOWN * 0.8
				solid = space.intersect_ray(ray).is_empty()
			if solid:
				astar.set_point_solid(Vector2i(x, y))


func to_cell(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x - origin.x) / CELL), floori((p.z - origin.y) / CELL))


func to_world(c: Vector2i) -> Vector3:
	return Vector3(origin.x + (c.x + 0.5) * CELL, height, origin.y + (c.y + 0.5) * CELL)


## Nächste freie Zelle (falls das Ziel in einem Haus liegt).
func _free_cell(c: Vector2i) -> Vector2i:
	c = c.clamp(astar.region.position, astar.region.end - Vector2i.ONE)
	if not astar.is_point_solid(c):
		return c
	for r in range(1, 8):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var n := c + Vector2i(dx, dy)
				if astar.is_in_boundsv(n) and not astar.is_point_solid(n):
					return n
	return Vector2i(-1, -1)


## Wegpunkte von `from` nach `to` (leer, wenn es keinen Weg gibt).
func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var a := _free_cell(to_cell(from))
	var b := _free_cell(to_cell(to))
	if a.x < 0 or b.x < 0:
		return out
	for c in astar.get_id_path(a, b, true):
		out.append(to_world(c))
	return out
