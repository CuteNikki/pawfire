extends Node
# Which parts of the world have how many triangles: hides one kind of thing after the other, and sees how many fewer there are.
# From the page: `weigh` of puppet.gd. It prints WEIGH lines, and WEIGHED at the end.

static func start(world: Node) -> void:
	var it: Node = new()
	world.add_child(it)
	it.run(world)

static func _kind(node: Node, world: Node) -> String:
	var up := node
	while up and up != world:
		var script: Script = up.get_script()
		if script and script.get_global_name(): return String(script.get_global_name())
		up = up.get_parent()
	return "rest"

func _count() -> Vector3:
	for i in 4: await RenderingServer.frame_post_draw
	var all := Vector3.ZERO
	for i in 6:
		await RenderingServer.frame_post_draw
		var screen := get_viewport().get_viewport_rid()
		var shadow := RenderingServer.viewport_get_render_info(screen, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		var seen := RenderingServer.viewport_get_render_info(screen, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		all += Vector3(seen, shadow, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	return all / 6

func run(world: Node) -> void:
	var kinds := {}
	for one: Node in world.find_children("*", "GeometryInstance3D", true, false):
		if not one.is_visible_in_tree(): continue
		var kind := _kind(one, world)
		if not kinds.has(kind): kinds[kind] = []
		kinds[kind].append(one)
	var full := await _count()
	print("WEIGH all: %dk seen, %dk for shadows, %d calls" % [full.x / 1000, full.y / 1000, full.z])
	var lines := []
	for kind: String in kinds:
		var layers: Array = kinds[kind].map(func(one: GeometryInstance3D) -> int: return one.layers)
		for one: GeometryInstance3D in kinds[kind]: one.layers = 0
		var now := await _count()
		for i in layers.size(): if is_instance_valid(kinds[kind][i]): kinds[kind][i].layers = layers[i]
		var less := full - now
		if absf(less.x) + absf(less.y) >= 2000: lines.append([less.x + less.y, "WEIGH   %s: %dk seen, %dk for shadows, %d calls" % [kind, less.x / 1000, less.y / 1000, less.z]])
	lines.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for line: Array in lines: print(line[1])
	print("WEIGHED")
	queue_free()
