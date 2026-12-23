extends SceneTree
## Direkteinstieg, B/C/V, Richtungswechsel, Logbuchblätter und Übergänge der Schneerampen.
## godot --headless --max-fps 60 --script tools/test_field_controls.gd

var fails := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("OK " if ok else "FAIL ", label)
	if not ok:
		fails += 1

func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame
	await process_frame

func run() -> void:
	var book := root.get_node("Book")
	var gs := root.get_node("GameState")
	gs.clear_checkpoint()
	# B öffnet das Buch erst nach dem Fund in Level 1 (test_book_found.gd prüft das).
	gs.set_flag("book_found")
	for n in [5, 6]:
		change_scene_to_file("res://scenes/level_%d.tscn" % n)
		await scene_changed
		for i in 35: await physics_frame
		var p := current_scene.get_node("Player") as CharacterBody3D
		var letters := current_scene.find_children("Logbuch_*","Area3D")
		# Logbuchblätter gibt es nur bis Level 5.
		check(letters.size()==(1 if n <= 5 else 0), "Logbuchblätter in Level %d: %d" % [n, letters.size()])
		await key(KEY_B,true)
		await key(KEY_B,false)
		check(book.is_open and paused, "B öffnet direkt im Level")
		await key(KEY_B,true)
		await key(KEY_B,false)
		check(not book.is_open and not paused and not gs.has_flag("book_read"), "B schließt ohne Missionsfortschritt")
		paused = false
		if letters.size() != 1:
			continue
		var letter := letters[0] as Area3D
		var note_id: String = letter.note_id
		p.global_position=letter.global_position+Vector3.UP*.1
		for i in 25: await physics_frame
		check(gs.has_note(note_id) and not is_instance_valid(letter), "Logbuchblatt verschwunden")
		var copy := (load("res://scenes/props/field_letter.tscn") as PackedScene).instantiate()
		copy.note_id = note_id
		current_scene.add_child(copy)
		await process_frame
		await process_frame
		check(not is_instance_valid(copy), "Bereits eingesammelter Fund bleibt entfernt")
		gs.unlock_note("lily_pad")
		gs.unlock_note("lost_city_story")
		await key(KEY_B,true)
		await key(KEY_B,false)
		var knowledge: String = book._knowledge_text.text
		var journal: String = book._notes_text.text
		check(knowledge.contains(gs.NOTES.lily_pad.title) and not journal.contains(gs.NOTES.lily_pad.title), "Seerosen nur im Wissen")
		for id in [note_id, "lost_city_story"]:
			check(journal.contains(gs.NOTES[id].title) and not knowledge.contains(gs.NOTES[id].title), "%s nur in Notizen" % id)
		if n == 5:
			book._tabs.current_tab = book._knowledge_text.get_index()
			check(not gs.is_note_unread("lily_pad") and gs.is_note_unread(note_id), "Nur Wissen gelesen")
			book._tabs.current_tab = book._notes_text.get_index()
			check(not gs.is_note_unread(note_id), "Notizen gelesen")
		book.close()
		if n==6:
			for name in ["Anstieg1","Anstieg2","Schneehang","ZumPass"]:
				var ramp := current_scene.get_node(name) as StaticBody3D
				var shape := ramp.get_child(0).shape as BoxShape3D
				for sign_z in [-1,1]:
					var end := ramp.to_global(Vector3(0,shape.size.y,sign_z*shape.size.z)*0.5)
					var test := end + Vector3(0,0,sign_z*0.02)
					var hit := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(test+Vector3.UP*.4,test-Vector3.UP*.4,1))
					check(not hit.is_empty() and absf(hit.position.y-end.y)<.01, "%s Anschluss %s %s" % [name,end,hit.get("position")])
			p.global_position=Vector3(0,0.12,4)
			for i in 20: await physics_frame
			var roll := p.get_node("Rolle")
			await key(KEY_W,true)
			await key(KEY_V,true)
			await key(KEY_V,false)
			check(roll.rolling and not p.is_sneaking, "V rollt ohne Schleichen")
			var first := p.velocity.normalized()
			await key(KEY_W,false)
			await key(KEY_D,true)
			for i in 16: await physics_frame
			check(roll.rolling and first.dot(p.velocity.normalized())<0.25, "Richtungswechsel während der Rolle")
			await key(KEY_D,false)
			for i in 40: await physics_frame
			check(not roll.rolling and p.is_on_floor(),"Rolle endet am Boden")
			await key(KEY_C,true)
			await key(KEY_C,false)
			check(p.get_node("Tritt").kicking and not roll.rolling and not p.is_sneaking, "C tritt ohne Rolle oder Schleichen")
			for i in 70: await physics_frame
	print("FIELD TEST FAILURES: ", fails)
	quit(fails)
