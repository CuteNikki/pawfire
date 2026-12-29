class_name ShaderHelpers
extends RefCounted
# Other processes of this program, which prepare shaders for `ShaderTour` all at the same time while this one shows how far it is, as
# nothing can be drawn while the graphics driver works on one. Each has a user folder of its own, and moves what it made into the
# player's, where Godot finds it once something is drawn with that shader. Without them, or if anything about them doesn't work, it only
# takes longer.

const Start := preload("res://start.gd")
# Their folder, and what's in it besides those of their own: the numbers of the shaders that one of them has begun with, and of those that
# are done
const HOME := "user://helpers"
const TAKEN := "taken"
const DONE := "done"
# How many there are at most, as more of them only wait for this one in the end, and how much memory there has to be for each, in bytes
const MOST := 4
const ROOM := 600 << 20
# Asks for that many of them, for tests
const WANTED := "--shader-helpers="
# How long at most until one more shader is done, in ms, and how long that is looked for again, in seconds
const PATIENCE := 20000
const LOOKS := 0.05
# What says which user folder a program has. It hasn't been tried on a real Windows yet, so it's only there if asked for.
const DATA_OF: Dictionary[String, String] = { "Linux": "XDG_DATA_HOME", "Windows": "APPDATA" }
const TRIED: Array[String] = ["Linux"]
# A driver only works for a window. It's one that nobody sees: on Wayland there is none until something is drawn in it, which never
# happens, not even the first picture, as there's none by that name. Elsewhere it's as small as it gets, off the screen, and nothing to
# switch to.
const SETTINGS: Dictionary[String, Variant] = {
	"application/boot_splash/image": "user://none.png",
	"display/window/size/window_width_override": 1,
	"display/window/size/window_height_override": 1,
	"display/window/size/initial_position_type": 0,
	"display/window/size/initial_position": Vector2i(-30000, -30000),
	"display/window/size/no_focus": true,
	"display/window/size/borderless": true,
}

var _running: Array[int] = []
# The numbers that `next` gave already
var _given: Dictionary[String, bool] = {}

static func how_many() -> int:
	for argument in OS.get_cmdline_user_args(): if argument.begins_with(WANTED): return argument.trim_prefix(WANTED).to_int()
	if OS.get_name() not in TRIED: return 0
	@warning_ignore("integer_division")
	return clampi(mini(OS.get_processor_count() / 2, int(OS.get_memory_info().available / ROOM)), 0, MOST)

# One of them has the same user folder below its own home as this program below everyone's
static func _folder_in(home: String) -> String:
	var own := OS.get_user_data_dir()
	var all := OS.get_data_dir()
	return home + own.trim_prefix(all) if own.begins_with(all) else ""

func start(many := how_many()) -> void:
	if not DATA_OF.has(OS.get_name()): return
	clean()
	for part in [TAKEN, DONE]: if DirAccess.make_dir_recursive_absolute(HOME.path_join(part)) != OK: return
	for i in many: _start_one(ProjectSettings.globalize_path(HOME.path_join(str(i))))

func _start_one(home: String) -> void:
	var folder := _folder_in(home)
	if not folder or DirAccess.make_dir_recursive_absolute(folder) != OK: return
	var settings := ConfigFile.new()
	for setting in SETTINGS: ProgramStart.put(settings, setting, SETTINGS[setting])
	var kept := ShaderTour.CACHE.get_base_dir()
	if settings.save(folder.path_join(ProgramStart.FILE.get_file())) != OK or not _copy(kept, folder.path_join(kept.get_file())): return
	var id := _run(home, _arguments())
	if id > 0: _running.append(id)

static func _arguments() -> PackedStringArray:
	# With the same driver, as X11 and Wayland can't read each other's
	var arguments := PackedStringArray([
		"--quiet", "--audio-driver", "Dummy", "--disable-render-loop",
		"--display-driver", DisplayServer.get_name().to_lower(), "--rendering-driver", RenderingServer.get_current_rendering_driver_name(),
	])
	if OS.has_feature("editor"): arguments.append_array(["--path", ProjectSettings.globalize_path("res://")])
	# Windows would have it on the taskbar if it didn't belong to this one
	if OS.get_name() == "Windows": arguments.append_array(["--wid", str(DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE))])
	arguments.append_array(["--", Start.HELPS + OS.get_user_data_dir()])
	# From the same version as this one
	if Engine.has_meta(ProgramStart.PACK): arguments.append(ProgramStart.PACK_ARGUMENT + str(Engine.get_meta(ProgramStart.PACK)))
	return arguments

static func _run(home: String, arguments: PackedStringArray) -> int:
	var data := DATA_OF[OS.get_name()]
	var had := OS.has_environment(data)
	var before := OS.get_environment(data)
	OS.set_environment(data, home)
	var id := OS.create_process(OS.get_executable_path(), arguments)
	if had: OS.set_environment(data, before)
	else: OS.unset_environment(data)
	return id

# What's there already doesn't have to be made again
static func _copy(from: String, to: String) -> bool:
	if DirAccess.make_dir_recursive_absolute(to) != OK: return false
	for name in DirAccess.get_files_at(from): if DirAccess.copy_absolute(from.path_join(name), to.path_join(name)) != OK: return false
	for name in DirAccess.get_directories_at(from): if not _copy(from.path_join(name), to.path_join(name)): return false
	return true

# The number of one more shader that's done, once there is one. It's -1 if none comes anymore.
func next(on: Node) -> int:
	var until := Time.get_ticks_msec() + PATIENCE
	while Time.get_ticks_msec() < until:
		# Before it looks for what they did last
		var are_there := _running.any(func(id: int) -> bool: return OS.is_process_running(id))
		for name in DirAccess.get_directories_at(HOME.path_join(DONE)):
			if _given.has(name): continue
			_given[name] = true
			return name.to_int()
		if not are_there: break
		await on.get_tree().create_timer(LOOKS).timeout
	return -1

func stop() -> void:
	for id in _running: if OS.is_process_running(id): OS.kill(id)
	_running.clear()
	clean()

static func clean() -> void: if DirAccess.dir_exists_absolute(HOME): _remove(HOME)

static func _remove(folder: String) -> void:
	for name in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(name))
	for name in DirAccess.get_directories_at(folder): _remove(folder.path_join(name))
	DirAccess.remove_absolute(folder)
