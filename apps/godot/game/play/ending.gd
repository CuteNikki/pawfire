class_name Ending
# Ends the program, instead of `SceneTree.quit()`. In Godot 4.8 that sometimes never does, with a window that stands still, as two things
# can go wrong once the tree is gone:
# - Its threads only stop if no task with a low priority still waits for a turn, and few of them may do those at once. Right after
#   arriving somewhere that's many of them, as everything new to draw needs one. So the game ends first, which also keeps what the
#   player has changed, nothing is drawn anymore, and then those are done.
# - On Wayland it can miss the last answer that it waits for. Nothing in here can change that, so another process looks after it. That's so
#   on all of Linux, as a window that was put away could stand still for ever without anyone knowing.

# How long tasks get at most, in ms, before it ends anyway
const WAITS := 15_000
# Ends the program with this number three seconds later, by when it always has ended by itself. Its own line of /proc comes along, and the
# start of the program in there has to be the same by then, or someone else has that number by now.
const LOOKS_AFTER := "started() { set -- ${1##*) }; echo ${20}; }; id=$1; since=$(started \"$2\"); n=0; while now=; read -r now 2> /dev/null < /proc/$id/stat; [ \"$since\" ] && [ \"$(started \"$now\")\" = \"$since\" ]; do [ $n = 30 ] && { kill -9 $id; exit; }; n=$((n + 1)); sleep 0.1; done"

# Whoever is at something that nobody needs anymore by then can leave it
static var is_near := false

static func begin(tree: SceneTree) -> void:
	if is_near: return
	is_near = true
	WindowMode.put_away(tree.root)
	RenderingServer.render_loop_enabled = false
	# Whatever this comes from has to be over before it's gone
	_end.call_deferred(tree)

# All in one go: the next frame would go on with what waits for it and isn't in the tree, like the plans of a butterfly, and that crashes
# without the rest of the game.
static func _end(tree: SceneTree) -> void:
	# What another thread is at may need the game, like what start.gd loads, and all of Godot if that's a script
	if Aside.is_busy():
		await tree.process_frame
		_end.call_deferred(tree)
		return
	var left_out := _left_out(tree)
	for part in tree.root.get_children(): part.free()
	for part in left_out: if is_instance_valid(part) and not part.get_parent(): part.free()
	if OS.has_feature("threads"): _finish_tasks()
	if OS.get_name() == "Linux" and DisplayServer.get_name() != "headless": look_after(OS.get_process_id(), "/proc/self/stat")
	tree.quit()

# What parts of the game have already made, but haven't put into the tree yet, as they still load. It wouldn't go with them, and Godot
# crashes at the end if there's something to see among that.
static func _left_out(tree: SceneTree) -> Array[Node]:
	var left: Array[Node] = []
	var all: Array[Node] = [tree.root]
	var names_of := {}
	while all:
		var node: Node = all.pop_back()
		all.append_array(node.get_children())
		var script: Script = node.get_script()
		if not script: continue
		if not names_of.has(script):
			names_of[script] = script.get_script_property_list().filter(func(one: Dictionary) -> bool: return one.type in [TYPE_OBJECT, TYPE_ARRAY]).map(func(one: Dictionary) -> String: return one.name)
		for name: String in names_of[script]:
			var parts: Variant = node.get(name)
			for part: Variant in parts if parts is Array else [parts]:
				if not is_instance_valid(part) or not part is Node or part.get_parent() or part.is_inside_tree() or part in left: continue
				left.append(part)
				all.append(part)
	return left

static func look_after(id: int, stat: String) -> void:
	var line := FileAccess.open(stat, FileAccess.READ)
	if line: OS.create_process("/bin/sh", ["-c", LOOKS_AFTER, "sh", str(id), line.get_line()])

# They are done in the order that they came in, so it's the turn of a last one once no other waits
static func _finish_tasks() -> void:
	var until := Time.get_ticks_msec() + WAITS
	var last := WorkerThreadPool.add_task(func() -> void: pass)
	while not WorkerThreadPool.is_task_completed(last):
		if Time.get_ticks_msec() > until: return
		# Some may wait for this thread to do something for them, and it doesn't draw anymore
		RenderingServer.force_sync()
		OS.delay_msec(1)
	WorkerThreadPool.wait_for_task_completion(last)
