extends "res://scripts/ice_wraith.gd"
## Eisgolem auf dem Schneepfad (Level 7): der große Bruder der Eiswichte aus Level 6. Größer,
## schneller, mit weiterem Schlag. Vier Tritte oder drei Pickel-Wirbel zerschlagen ihn, beides
## lässt sich mischen: Ein Tritt nimmt ein Viertel, ein Wirbel ein Drittel seiner Kraft.

const POWER := 12
const KICK := 3
const SPIN := 4

var kick_reach := 0.35   # kick_attack.gd: breite Figur


func _init() -> void:
	title = "Eisgolem"
	note_id = "ice_golem"
	max_health = POWER
	height = 2.8
	walk_speed = 2.5
	wake_radius = 11.0
	leash = 11.0
	windup_time = 1.15
	strike_radius = 1.8
	recover_time = 1.5
	throw_cooldown = 3.5
	coin_reward = 3


func kick_hit(from: Vector3) -> void:
	_damage(KICK, from)


func spin_hit(from: Vector3) -> void:
	_damage(SPIN, from)


func _hit_text() -> String:
	var kicks := ceili(float(health) / KICK)
	return "Der Panzer bricht! Noch %d Tritte." % kicks if kicks > 1 else "Noch ein Treffer!"


## Der Pfad ist abschüssig: Die Warnringe legen sich an den Hang, sonst steckt eine Hälfte im Schnee.
func _update_marker(k: float) -> void:
	super(k)
	if _marker:
		_lay_on_slope(_marker)


func _begin_throw(player: Node3D) -> void:
	super(player)
	_lay_on_slope(_throw_ring)


## Neigung aus vier Punkten am Rand, Höhe so, dass auch der höchste Punkt frei liegt.
func _lay_on_slope(ring: Node3D) -> void:
	var at := ring.global_position
	var reach := strike_radius * 0.8
	var east := _snow_at(at + Vector3.RIGHT * reach)
	var west := _snow_at(at + Vector3.LEFT * reach)
	var south := _snow_at(at + Vector3.BACK * reach)
	var north := _snow_at(at + Vector3.FORWARD * reach)
	var middle := (east + west + south + north) / 4.0
	var up := (south - north).cross(east - west).normalized()
	var side := up.cross(Vector3.BACK).normalized()
	var lift := 0.0
	for p: Vector3 in [_snow_at(at), east, west, south, north]:
		lift = maxf(lift, (p - middle).dot(up))
	ring.global_basis = Basis(side, up, side.cross(up))
	ring.global_position = middle + up * (lift + 0.08)


## Boden unter `point`, ohne Golem und Spieler mitzuzählen.
func _snow_at(point: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 2.0, point + Vector3.DOWN * 3.0)
	var skip: Array[RID] = [get_rid()]
	var player := get_tree().get_first_node_in_group("player") as CollisionObject3D
	if player:
		skip.append(player.get_rid())
	query.exclude = skip
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position if not hit.is_empty() else point
