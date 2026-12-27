class_name Pause
extends RefCounted
# Lets work that takes long be done over many frames: `if pause.is_due(): await pause.over()`

# How long to work in a frame, in microseconds
var most := 8000
var until := 0
# Whether to do everything at once instead
var never := false

func _init(milliseconds := 8.0) -> void:
	most = int(milliseconds * 1000)
	never = milliseconds == INF
	until = Time.get_ticks_usec() + most

func is_due() -> bool: return not never and Time.get_ticks_usec() > until

func over() -> void:
	await (Engine.get_main_loop() as SceneTree).process_frame
	until = Time.get_ticks_usec() + most
