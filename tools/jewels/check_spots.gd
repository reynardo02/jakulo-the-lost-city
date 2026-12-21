extends SceneTree
## Prüft alle Juwel-Verstecke aus scripts/jewel_spots.gd: Boden darunter, nichts Festes im Weg,
## keine Todeszone, Versteck wird eingesetzt. Run: godot --headless --path . -s res://tools/jewels/check_spots.gd
const Spots := preload("res://scripts/jewel_spots.gd")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok:
		failures += 1

func _run() -> void:
	var gs := root.get_node("GameState")
	gs.saving_enabled = false
	var only := OS.get_environment("ONLY")
	for id: String in Spots.SPOTS:
		if only != "" and only != id:
			continue
		gs.reset()
		change_scene_to_file(gs.LEVELS[gs.level_index(id)].scene)
		for i in 10:
			await physics_frame
			await process_frame
		var space := (current_scene as Node3D).get_world_3d().direct_space_state if current_scene is Node3D else root.get_world_3d().direct_space_state
		for spot: Dictionary in Spots.SPOTS[id]:
			var pos: Vector3 = spot.pos
			var stash := current_scene.get_node_or_null("Versteck_" + str(spot.flag))
			check(stash != null, "%s: Versteck eingesetzt" % spot.flag)
			var exclude: Array[RID] = []
			if stash:
				for b in stash.find_children("*", "CollisionObject3D", true, false):
					exclude.append((b as CollisionObject3D).get_rid())
			var ray := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 2.5, pos + Vector3.DOWN * 3.0)
			ray.exclude = exclude
			var hit := space.intersect_ray(ray)
			var floor_ok := not hit.is_empty() and absf(hit.position.y - pos.y) < 0.7
			check(floor_ok, "%s: Boden (%s)" % [spot.flag, "%s auf %s" % [hit.position.y, hit.collider.name] if not hit.is_empty() else "kein Boden"])
			var q := PhysicsShapeQueryParameters3D.new()
			var sphere := SphereShape3D.new()
			sphere.radius = 0.55
			q.shape = sphere
			q.transform = Transform3D(Basis(), pos + Vector3.UP * 1.0)
			q.exclude = exclude
			q.collide_with_areas = true
			var blockers: Array[String] = []
			var deadly := false
			for r in space.intersect_shape(q, 16):
				var c: Object = r.collider
				var n := str((c as Node).name) if c is Node else "?"
				if c is Area3D:
					var sp := (c as Node).get_script() as Script
					if sp and sp.resource_path.get_file() in ["kill_zone.gd"]:
						deadly = true
						blockers.append("KILL " + n)
				else:
					blockers.append(n)
			check(blockers.is_empty() and not deadly, "%s: frei (%s)" % [spot.flag, ", ".join(blockers)])
			if spot.get("gate", "") == "sling":
				var up := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 1.0, pos + Vector3.UP * (float(spot.get("sling_height", 4.5)) + 1.5))
				up.exclude = exclude
				var top := space.intersect_ray(up)
				check(top.is_empty(), "%s: Platz für den Korb (%s)" % [spot.flag, top.collider.name if not top.is_empty() else "frei"])
	print("FAILURES: %d" % failures)
	quit(1 if failures > 0 else 0)
