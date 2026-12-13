extends Node
## Low-Pass auf dem Music-Bus, solange dieses Level läuft.

@export var cutoff_hz: float = 800.0
@export var enabled_on_ready: bool = true

var _effect: AudioEffectLowPassFilter


func _ready() -> void:
	if not enabled_on_ready:
		return
	var bus := AudioServer.get_bus_index("Music")
	if bus < 0:
		return
	_effect = AudioEffectLowPassFilter.new()
	_effect.cutoff_hz = cutoff_hz
	AudioServer.add_bus_effect(bus, _effect)


func _exit_tree() -> void:
	if _effect == null:
		return
	var bus := AudioServer.get_bus_index("Music")
	if bus < 0:
		return
	for i in range(AudioServer.get_bus_effect_count(bus) - 1, -1, -1):
		if AudioServer.get_bus_effect(bus, i) == _effect:
			AudioServer.remove_bus_effect(bus, i)
			return
