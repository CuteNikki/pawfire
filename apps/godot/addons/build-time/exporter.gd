@tool
extends EditorExportPlugin

# As in Build
const FILE := "res://build.txt"
# What export.sh has found out, for the page and the game to say the same
const KNOWN := "PAWFIRE_BUILD"

func _get_name() -> String: return "Build time"

func _export_begin(_features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
	var build := OS.get_environment(KNOWN)
	if not build: build = "%s %s" % [_ask(["rev-list", "--count", "HEAD"]), _ask(["describe", "--always", "--dirty=+", "--exclude=*"])]
	add_file(FILE, ("%s %s" % [build, Time.get_datetime_string_from_system(true, true).left(16)]).to_utf8_buffer(), false)

static func _ask(git: PackedStringArray) -> String:
	var said := []
	return String(said[0]).strip_edges() if OS.execute("git", git, said) == OK else "0"
