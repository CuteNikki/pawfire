extends "res://game/sound/voice_program.gd"
# What the program has instead of a microphone: a tone

const HEIGHT := 440.0
const LOUD := 0.2
var _from := 0
var _said := 0
func _open(_called: String) -> bool:
	_from = Time.get_ticks_usec()
	_said = 0
	return true
func _shut() -> void: pass
func _frames() -> PackedVector2Array:
	var frames := PackedVector2Array()
	var until := int((Time.get_ticks_usec() - _from) * RATE / 1e6)
	while _said < until:
		frames.append(Vector2.ONE * LOUD * sin(TAU * HEIGHT * _said / RATE))
		_said += 1
	return frames
func _find_devices() -> void: devices = [{ id = "tone", name = "A tone" }]
