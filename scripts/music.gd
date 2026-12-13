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
