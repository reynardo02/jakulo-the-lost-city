extends AudioStreamPlayer
## Hintergrundmusik (Autoload "Music").
## Der Track dauert knapp drei Minuten, ein Level dauert länger – deshalb Schleife.


func _ready() -> void:
	if stream == null:
		return
	# loop steht auch in der Import-Einstellung. Hier noch einmal, damit ein schon
	# importierter Stream ohne Neuimport ebenfalls von vorn anfängt.
	var looping := stream.duplicate()
	looping.loop = true
	stream = looping
	play()


## Laufende Stimmen vor dem Abbau des Szenenbaums freigeben. Der Audiothread
## arbeitet in Echtzeit, auch bei pausiertem Spiel oder beschleunigten Tests.
func stop_all_audio() -> void:
	var tree := get_tree()
	for node in tree.root.find_children("*", "", true, false):
		if node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D:
			node.stop()
			node.stream = null
	var until := Time.get_ticks_msec() + 150
	while Time.get_ticks_msec() < until:
		await tree.process_frame
