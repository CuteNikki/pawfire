extends "res://tests/checks.gd"
# The program ends, whatever its threads still have to do: see game/play/ending.gd

const Boot := preload("res://boot/boot.gd")
const Early := preload("res://tests/ending/early.gd")
# Longer than all of it takes on a slow computer, in ms
const PATIENCE := 40_000
# After how long one that stands still is ended, about
const LOOKS := 3000

func run() -> void:
	is_true(await ends([]), "a busy program ends")
	await _early()
	if OS.get_name() == "Linux": await _looks_after()
	# Once this says so, Godot can do it, and Ending doesn't have to wait for tasks anymore
	if await ends(["--plainly"], 4000): print("    Godot itself ends with tasks that wait, by now")

# Closed while it still looks for updates or loads the game
func _early() -> void:
	is_equal(Boot.LOOKS_AFTER, Ending.LOOKS_AFTER, "both look after it in the same way")
	for moment in Early.MOMENTS:
		_clean()
		is_true(await ends([moment], PATIENCE, "early"), "one that's closed %s ends" % moment)
		# Only an update that has arrived whole may be there, and no start with it is counted
		var left := Array(DirAccess.get_files_at(Early.FOLDER)).filter(func(name: String) -> bool: return name not in ["101-game.pck", "101-game.pck.txt", "101-game.pck.starts-0"])
		is_equal(left, [Early.CLOSES], "%s, and leaves nothing half done" % moment)
	_clean()

func _clean() -> void:
	if not DirAccess.dir_exists_absolute(Early.FOLDER): return
	for file in DirAccess.get_files_at(Early.FOLDER): DirAccess.remove_absolute(Early.FOLDER.path_join(file))
	DirAccess.remove_absolute(Early.FOLDER)

# Whoever stands still is ended from outside, and nobody else
func _looks_after() -> void:
	var stands := _start_one()
	Ending.look_after(stands, "/proc/%d/stat" % stands)
	# As if the number had been given to this one after the other had ended: what comes along says when that one began
	var other := _start_one()
	Ending.look_after(other, "/proc/self/stat")
	var from := Time.get_ticks_msec()
	while OS.is_process_running(stands) and Time.get_ticks_msec() - from < LOOKS * 4: await process_frame
	is_true(not OS.is_process_running(stands), "one that stands still is ended")
	is_true(Time.get_ticks_msec() - from > LOOKS / 2, "but not at once")
	await create_timer(LOOKS / 1000.0).timeout
	is_true(OS.is_process_running(other), "one that only has its number isn't")
	OS.kill(other)

# It does nothing for longer than all of that takes
func _start_one() -> int: return OS.create_process("/bin/sleep", ["60"])

func ends(more: Array[String], within := PATIENCE, script := "busy") -> bool:
	var arguments := PackedStringArray(["--headless", "--audio-driver", "Dummy", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tests/ending/%s.gd" % script, "--"])
	var id := OS.create_process(OS.get_executable_path(), arguments + PackedStringArray(more))
	var until := Time.get_ticks_msec() + within
	while OS.is_process_running(id) and Time.get_ticks_msec() < until: await process_frame
	var is_over := not OS.is_process_running(id)
	if not is_over: OS.kill(id)
	return is_over
