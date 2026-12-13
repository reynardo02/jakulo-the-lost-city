extends Node3D
## Eine Stelle für die einzige Dynamit-Ladung. Benutzen fragt nach, dann Zünder.

signal detonated(site_id: String)

@export var site_id: String = ""
@export_multiline var prompt: String = ""
@export var rubble: NodePath
@export var fuse_time: float = 1.5
@export var flag_name: String = ""

var _near := false
var _busy := false
var _opened := false

@onready var _area: Area3D = $Area


func _ready() -> void:
	add_to_group("blast_site")
	_area.body_entered.connect(func(b: Node3D) -> void:
		if b.is_in_group("player"):
			_near = true
			_hint()
	)
	_area.body_exited.connect(func(b: Node3D) -> void:
		if b.is_in_group("player"):
			_near = false
			GameState.show_message("")
	)
	if flag_name != "" and GameState.has_flag(flag_name):
		open_immediate()


func is_open() -> bool:
	return _opened or (flag_name != "" and GameState.has_flag(flag_name))


func _unhandled_input(event: InputEvent) -> void:
	if not _near or _busy or is_open() or not event.is_action_pressed("interact"):
		return
	if GameState.has_flag("dynamite_lit") or _other_open():
		GameState.flash_message("Die Ladung ist schon verbraucht.", 1.6)
		return
	if not GameState.has_item("dynamite"):
		GameState.flash_message("Hier liegt keine Ladung.", 1.4)
		return
	get_viewport().set_input_as_handled()
	var dialog := get_tree().get_first_node_in_group("choice_dialog")
	if dialog == null or not dialog.has_method("ask"):
		detonate()
		return
	_busy = true
	dialog.chosen.connect(_on_chosen, CONNECT_ONE_SHOT)
	dialog.ask("Dynamit", prompt, "Zünden", "Abbrechen")


func _other_open() -> bool:
	for node in get_tree().get_nodes_in_group("blast_site"):
		if node == self:
			continue
		if node.has_method("is_open") and node.is_open():
			return true
	return false


func _on_chosen(yes: bool) -> void:
	_busy = false
	if yes:
		detonate()


func detonate() -> void:
	if is_open():
		return
	_busy = true
	GameState.set_flag("dynamite_lit")
	GameState.show_message("Die Lunte brennt …")
	await get_tree().create_timer(fuse_time).timeout
	if not is_inside_tree():
		return
	GameState.use_item("dynamite")
	if flag_name != "":
		GameState.set_flag(flag_name)
	open_immediate()
	GameState.flash_message("Der Gang ist frei.", 1.8)
	detonated.emit(site_id)


func open_immediate() -> void:
	if _opened:
		return
	_opened = true
	var node := get_node_or_null(rubble)
	if node == null:
		return
	if node.has_method("activate"):
		node.activate()
	elif node is Node3D:
		(node as Node3D).visible = false
		node.process_mode = Node.PROCESS_MODE_DISABLED
		for shape in node.find_children("*", "CollisionShape3D", true, false):
			(shape as CollisionShape3D).disabled = true


func _hint() -> void:
	if is_open():
		return
	GameState.show_message("%s: Ladung ansetzen" % GameState.action_label("interact"))
