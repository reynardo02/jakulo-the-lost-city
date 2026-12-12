extends SceneTree
## Baut die Affen-Animationen neu aus den Quell-GLBs.
## Das geriggte Modell liegt fertig unter assets/level3/monkey/monkey_rigged.glb
## (bytegleich mit dem früheren Meshy-Export, deshalb keine zweite Kopie).
## Die Animations-GLBs liegen unter assets/level3/monkey/source/<name>.glb.
## Ausgabe: assets/level3/monkey/anim_<name>.res
## scripts/monkey_animator.gd hängt die Animationen zur Laufzeit an das Modell.
## Aufruf: godot --headless --path . -s res://tools/level3/extract_monkey_anims.gd

const SRC := "res://assets/level3/monkey/source/"
const OUT := "res://assets/level3/monkey/"
const RIG := "res://assets/level3/monkey/monkey_rigged.glb"
const ANIMS := {
	"sleep": Animation.LOOP_LINEAR,
	"idle": Animation.LOOP_LINEAR,
	"throw": Animation.LOOP_NONE,
	"angry": Animation.LOOP_NONE,
	"running": Animation.LOOP_LINEAR,
	"walking": Animation.LOOP_LINEAR,
}


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	if not FileAccess.file_exists(RIG):
		push_error("monkey_rigged.glb fehlt: " + RIG)
		quit()
		return
	print("monkey_rigged.glb: vorhanden")
	for anim_name in ANIMS:
		var scene := (load(SRC + anim_name + ".glb") as PackedScene).instantiate()
		var player: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
		var anim := player.get_animation(player.get_animation_list()[0]).duplicate(true) as Animation
		anim.loop_mode = ANIMS[anim_name]
		anim.resource_name = anim_name
		ResourceSaver.save(anim, OUT + "anim_%s.res" % anim_name)
		print("%s: %.2fs, %d Spuren" % [anim_name, anim.length, anim.get_track_count()])
		scene.free()
	quit()
