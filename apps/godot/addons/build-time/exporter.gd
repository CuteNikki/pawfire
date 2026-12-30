@tool
extends EditorExportPlugin

# As in Build
const FILE := "res://build.txt"
# What export.sh has found out, for the page and the game to say the same
const KNOWN := "PAWFIRE_BUILD"
# What an update has to fit, for boot/updates.gd: tools/needs.ts. Without it, the program never looks for any.
const NEEDS_FILE := "res://needs.txt"
const NEEDS := "PAWFIRE_NEEDS"
# What only Steam's version has: which app it is there, and GodotSteam, for each system. See tools/steam.
const STEAM := &"steam"
const STEAM_FOLDER := "res://tools/steam/"
const STEAM_FILES: Array[String] = ["app.json", "godotsteam.gdextension"]
const STEAM_LIBRARY: Dictionary[StringName, Array] = {
	&"linux": ["libgodotsteam.linux.template_release.x86_64.so", "libsteam_api.so"],
	&"windows": ["libgodotsteam.windows.template_release.x86_64.dll", "steam_api64.dll"],
}

func _get_name() -> String: return "Build time"

func _export_begin(features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
	var build := OS.get_environment(KNOWN)
	if not build: build = "%s %s" % [_ask(["rev-list", "--count", "HEAD"]), _ask(["describe", "--always", "--dirty=+", "--exclude=*"])]
	add_file(FILE, ("%s %s" % [build, Time.get_datetime_string_from_system(true, true).left(16)]).to_utf8_buffer(), false)
	if OS.has_environment(NEEDS): add_file(NEEDS_FILE, OS.get_environment(NEEDS).to_utf8_buffer(), false)
	if STEAM in features: _add_steam(features)

func _add_steam(features: PackedStringArray) -> void:
	for file in STEAM_FILES: add_file(STEAM_FOLDER + file, FileAccess.get_file_as_bytes(STEAM_FOLDER + file), false)
	for system in STEAM_LIBRARY:
		if system not in features: continue
		for file: String in STEAM_LIBRARY[system]: add_shared_object(STEAM_FOLDER.path_join("library").path_join(file), [], "")

static func _ask(git: PackedStringArray) -> String:
	var said := []
	return String(said[0]).strip_edges() if OS.execute("git", git, said) == OK else "0"
