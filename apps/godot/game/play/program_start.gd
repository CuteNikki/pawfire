class_name ProgramStart
# What the next start of the program goes by before any script runs, for its window to come up the right way at once: which colors the
# first picture has, and where the window is and how large. project.godot names this file, and Godot reads it on its own.

const FILE := "user://start.cfg"

static var _kept: ConfigFile

static func is_program() -> bool: return not (OS.has_feature("web") or OS.has_feature("mobile")) and DisplayServer.get_name() != "headless"

static func _file() -> ConfigFile:
	if not _kept:
		_kept = ConfigFile.new()
		_kept.load(FILE)
	return _kept

# Named like the settings of project.godot. What isn't among them stays as it is.
static func keep(settings: Dictionary[String, Variant]) -> void:
	if not is_program(): return
	var before := _file().encode_to_text()
	for setting in settings: put(_kept, setting, settings[setting])
	if _kept.encode_to_text() != before: _kept.save(FILE)

static func kept(setting: String, otherwise: Variant) -> Variant: return _file().get_value(_section(setting), _key(setting), otherwise)

static func put(file: ConfigFile, setting: String, value: Variant) -> void: file.set_value(_section(setting), _key(setting), value)

static func _section(setting: String) -> String: return setting.get_slice("/", 0)
static func _key(setting: String) -> String: return setting.substr(setting.find("/") + 1)
