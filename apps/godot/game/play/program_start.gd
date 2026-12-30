class_name ProgramStart
# What the next start of the program goes by before any script runs, for its window to come up the right way at once: which colors the
# first picture has, and where the window is and how large. project.godot names this file, and Godot reads it on its own.

const FILE := "user://start.cfg"

# Which file the game is from if that came as an update, and what boot/updates.gd calls the note next to it from when it was last started,
# and the file with how many starts with it in a row went wrong in its name. Older programs have that in the note.
const PACK := &"pack"
const PACK_ARGUMENT := "--pack="
const TRIED := ".tried"
const STARTS := ".starts-"

static var _kept: ConfigFile

static func is_program() -> bool: return not (OS.has_feature("web") or OS.has_feature("mobile")) and DisplayServer.get_name() != "headless"

static func _file() -> ConfigFile:
	if not _kept:
		_kept = ConfigFile.new()
		_kept.parse(WholeFile.read_text(FILE))
	return _kept

# Named like the settings of project.godot. What isn't among them stays as it is.
static func keep(settings: Dictionary[String, Variant]) -> void:
	if not is_program(): return
	var before := _file().encode_to_text()
	for setting in settings: put(_kept, setting, settings[setting])
	var now := _kept.encode_to_text()
	if now != before: WholeFile.write(FILE, now.to_utf8_buffer())

# The menu is there, so this update may stay. The note does too, as it's from when this one was last started.
static func works() -> void:
	if not Engine.has_meta(PACK): return
	var pack := str(Engine.get_meta(PACK))
	var note := FileAccess.open(pack + TRIED, FileAccess.WRITE)
	if note: note.store_string("0")
	for name in DirAccess.get_files_at(pack.get_base_dir()):
		if name.begins_with(pack.get_file() + STARTS): DirAccess.rename_absolute(pack.get_base_dir().path_join(name), pack + STARTS + "0")

static func kept(setting: String, otherwise: Variant) -> Variant: return _file().get_value(_section(setting), _key(setting), otherwise)

static func put(file: ConfigFile, setting: String, value: Variant) -> void: file.set_value(_section(setting), _key(setting), value)

static func _section(setting: String) -> String: return setting.get_slice("/", 0)
static func _key(setting: String) -> String: return setting.substr(setting.find("/") + 1)
