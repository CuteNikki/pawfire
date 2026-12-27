@tool
extends EditorExportPlugin

# As in Machine
const FILE := "res://build.txt"

func _get_name() -> String: return "Build time"

func _export_begin(_features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
	add_file(FILE, Time.get_datetime_string_from_system(true, true).left(16).to_utf8_buffer(), false)
