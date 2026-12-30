extends "res://tests/checks.gd"
# The program ends, whatever its threads still have to do: see game/play/ending.gd

# Longer than all of it takes on a slow computer, in ms
const PATIENCE := 40_000

func run() -> void:
	is_true(await ends([]), "a busy program ends")
	# Once this says so, Godot can do it, and Ending doesn't have to wait for tasks anymore
	if await ends(["--plainly"], 4000): print("    Godot itself ends with tasks that wait, by now")

func ends(more: Array[String], within := PATIENCE) -> bool:
	var arguments := PackedStringArray(["--headless", "--audio-driver", "Dummy", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tests/ending/busy.gd", "--"])
	var id := OS.create_process(OS.get_executable_path(), arguments + PackedStringArray(more))
	var until := Time.get_ticks_msec() + within
	while OS.is_process_running(id) and Time.get_ticks_msec() < until: await process_frame
	var is_over := not OS.is_process_running(id)
	if not is_over: OS.kill(id)
	return is_over
