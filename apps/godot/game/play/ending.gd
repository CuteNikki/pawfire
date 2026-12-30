class_name Ending
# Ends the program, instead of `SceneTree.quit()`. In Godot 4.8 that sometimes never does, with a window that stands still, as two things
# can go wrong once the tree is gone:
# - Its threads only stop if no task with a low priority still waits for a turn, and few of them may do those at once. Right after
#   arriving somewhere that's many of them, as everything new to draw needs one. So the game ends first, which also keeps what the
#   player has changed, nothing is drawn anymore, and then those are done.
# - On Wayland it can miss the last answer that it waits for. Nothing in here can change that, so another process looks after it.

# How long tasks get at most, in ms, before it ends anyway, and how long it waits for one without going on meanwhile
const WAITS := 15_000
const AT_ONCE := 100
# Ends the program that began this, unless that has ended within ten seconds: it only is the parent of this one until then
const LOOKS_AFTER := "n=0; while read -r _ _ _ parent _ < /proc/$$/stat && [ \"$parent\" = $PPID ]; do [ $n = 100 ] && kill -9 $PPID; n=$((n + 1)); sleep 0.1; done"

static var _is_ending := false

static func begin(tree: SceneTree) -> void:
	if _is_ending: return
	_is_ending = true
	RenderingServer.render_loop_enabled = false
	for part in tree.root.get_children(): part.queue_free()
	await tree.process_frame
	if OS.has_feature("threads"): await _finish_tasks(tree)
	if DisplayServer.get_name() == "Wayland": OS.create_process("/bin/sh", ["-c", LOOKS_AFTER])
	tree.quit()

# They are done in the order that they came in, so it's the turn of a last one once no other waits. Nothing else can have come in after it
# if the game didn't go on until then.
static func _finish_tasks(tree: SceneTree) -> void:
	var until := Time.get_ticks_msec() + WAITS
	while Time.get_ticks_msec() < until:
		var last := WorkerThreadPool.add_task(func() -> void: pass)
		var soon := Time.get_ticks_msec() + AT_ONCE
		while not WorkerThreadPool.is_task_completed(last) and Time.get_ticks_msec() < soon: OS.delay_msec(1)
		var is_last := WorkerThreadPool.is_task_completed(last)
		while not WorkerThreadPool.is_task_completed(last):
			if Time.get_ticks_msec() > until: return
			await tree.process_frame
		WorkerThreadPool.wait_for_task_completion(last)
		if is_last: return
