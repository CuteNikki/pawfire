class_name SoundLog
extends Node
# Writes down what's played and when, in the program, for finding out what a sound was that someone has heard. In sounds.log, next
# to the settings, with the last time the game ran only.

const FILE := "user://sounds.log"

var _file: FileAccess
# The loops that could be heard a moment ago
var _heard: Array[StringName] = []

static func is_wanted() -> bool: return not OS.has_feature("web") and DisplayServer.get_name() != "headless"

func _ready() -> void:
	_file = FileAccess.open(FILE, FileAccess.WRITE)
	if _file: Sounds.the().played.connect(_note)
	set_process(_file != null)

func _exit_tree() -> void: if _file: Sounds.the().played.disconnect(_note)

func _note(name: StringName, volume: float, pitch: float, place: Variant) -> void:
	_write("%s, volume %.2f, pitch %.2f, %s" % [name, volume, pitch, "%.1f m away" % Sounds.the().ears.position.distance_to(place) if place is Vector3 else "right here"])

func _process(_seconds: float) -> void:
	var now := Sounds.the().loops_heard()
	if now == _heard: return
	for name in now: if not name in _heard: _write("%s begins" % name)
	for name in _heard: if not name in now: _write("%s ends" % name)
	_heard = now

func _write(words: String) -> void:
	var now := Time.get_unix_time_from_system()
	_file.store_line("%s.%d  %s%s" % [Time.get_time_string_from_system(), int(now * 10) % 10, words, " (out of sight)" if Sounds.is_away() else ""])
	_file.flush()
