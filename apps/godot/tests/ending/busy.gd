extends SceneTree
# A program that has more to do than its threads can begin with, and ends anyway: -- --plainly for how Godot does that by itself

const TASKS := 60
const TAKES := 30

func _initialize() -> void:
	for i in TASKS: WorkerThreadPool.add_task(func() -> void: OS.delay_msec(TAKES))
	if "--plainly" in OS.get_cmdline_user_args(): quit()
	else: Ending.begin(self)
