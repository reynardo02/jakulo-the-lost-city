@tool
extends Node3D
## Gemeinsame Ufer fuer die 4-m-Wasserbloecke in Level 1 und 2.
const ISLAND := preload("res://scripts/swamp_island.gd")
const DIRECTIONS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]


func _ready() -> void:
	var tiles := {}
	for block in get_children():
		var surface := block.find_child("WaterSurface", true, false) as MeshInstance3D
		if surface == null:
			continue
		var pos := to_local(surface.global_position)
		var cell := Vector2i((Vector2(pos.x, pos.z) / 4.0).round())
		if tiles.has(cell):
			surface.hide()
			continue
		tiles[cell] = surface

	for cell: Vector2i in tiles:
		var edges := Vector4.ZERO
		for i in 4:
			var outward: Vector2i = DIRECTIONS[i]
			if tiles.has(cell + outward):
				continue
			edges[i] = 1.0
			# Ein durchgehender Uferstreifen je Seite, ohne Naehte an Kachelgrenzen.
			var along := Vector2i(outward.y, -outward.x)
			if _is_edge(tiles, cell - along, outward):
				continue
			var last := cell
			while _is_edge(tiles, last + along, outward):
				last += along
			_add_bank(cell, last, i)
		tiles[cell].set_instance_shader_parameter("bank_edges", edges)


func _is_edge(tiles: Dictionary, cell: Vector2i, outward: Vector2i) -> bool:
	return tiles.has(cell) and not tiles.has(cell + outward)


func _add_bank(first: Vector2i, last: Vector2i, side: int) -> void:
	# Wie am Gruenen Pfad endet die Grasnarbe knapp unter der Bodenoberkante.
	# Seitlich an den Hecken schmal bleiben, damit kein Weg am Hindernis vorbeifuehrt.
	var lateral := side < 2
	var center := Vector2(first + last) * 2.0 + Vector2(DIRECTIONS[side]) * (2.65 if lateral else 2.42)
	var half_length := 2.0 * (first.distance_to(last) + 1.0)
	var bulge := Vector4.ZERO
	bulge[side ^ 1] = 0.2 if lateral else 0.68
	var bank := ISLAND.new()
	# Ohne Ausbuchtung muss der innere Ring innerhalb des Eckradius bleiben.
	bank.rim_width = 0.22
	bank.name = "Ufer_%d_%d_%d" % [first.x, first.y, side]
	bank.position = Vector3(center.x, -position.y - 0.02, center.y)
	bank.half_size = Vector2(0.5, half_length) if lateral else Vector2(half_length, 0.5)
	bank.max_bulge = bulge
	bank.island_seed = 300 + abs(first.y) * 20 + first.x * 4 + side
	add_child(bank)
	if lateral:
		# Beide Enden überlappen das Land, die Außenseite reicht in die Hecke.
		var wall := StaticBody3D.new()
		wall.name = "Ufersperre_%d_%d" % [first.x, first.y]
		wall.position = Vector3(center.x, 3.0, center.y)
		var hitbox := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(3.6, 9.0, 2.0 * half_length + 3.0)
		hitbox.shape = box
		wall.add_child(hitbox)
		add_child(wall)
