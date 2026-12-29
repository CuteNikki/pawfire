class_name LeaveOut
# Everything whose cost is worth knowing, and how to draw a frame without it (benchmark/leave-out.ts). Only what's drawn is left
# out: what the scripts do for each is in the parts of a scene already.

# What more to draw costs, rather than less: so many things of their own, each of which has to be asked for, and so many triangles at
# once. How large each of them is, in metres.
const CALLS := 100
const TRIANGLES := 100000
const TINY := 0.004
const MORE_CALLS := "100 more draw calls"
const MORE_TRIANGLES := "100k more triangles"
const MORE: Array[String] = [MORE_CALLS, MORE_TRIANGLES]

# [name, what to leave out], which returns what puts it back
static func parts(world: World) -> Array[Array]:
	var scene := world.scene
	var nature := scene.nature
	var things := scene.things
	var heaven := world.heaven
	var screen := world.get_viewport()
	var others: Array = world.others.values()
	var trees := nature.get_children().filter(func(one: Node) -> bool: return one is Crowd)
	var solid := things.get_children().filter(func(one: Node) -> bool: return one is MeshInstance3D)
	var particles: Array = [heaven.flying, heaven.precipitation, heaven.fireflies, heaven.fireworks, heaven.hearts]
	# The dome of the sky, and the islands on the horizon
	var far_away := heaven.get_children().filter(func(one: Node) -> bool: return one is MeshInstance3D)
	var fires := things.get_children().filter(func(one: Node) -> bool: return one is MultiMeshInstance3D)
	return [
		["any change, to see how exact this is", _hide([])],
		["other players", _hide(others)],
		["your own character", _hide([world.me])],
		["simple shadows further away", _hide([world.far_shadows])],
		["names and messages above heads", _hide([world.above])],
		["the rest of the interface", _hide([Ui.root])],
		["this display", _hide(Ui.root.find_children("*", "LiveResults", true, false))],
		["all shadows", _without_shadows(world)],
		["half of the pixels", _set_on(screen, &"scaling_3d_scale", screen.scaling_3d_scale * sqrt(0.5))],
		["bushes, flowers and the like", _hide([nature.growing])],
		["grass", _hide([nature.grass])],
		["trees and rocks", _hide(trees)],
		["ground", _hide([nature.terrain])],
		["sea", _hide([nature.sea])],
		["puddles", _hide([nature.puddles])],
		["paw prints and splashes", _hide([nature.footprints, nature.splashes])],
		["tents, logs, signs and docks", _hide(solid)],
		["flames", _hide(fires)],
		["decorations", _hide([things.decorations])],
		["glow of fires and lanterns", _hide([things.spots])],
		["particles", _hide(particles)],
		["animals", _hide([scene.creatures])],
		["tables", _hide([scene.boards])],
		["sky and far islands", _hide(far_away)],
		["clouds", _hide([heaven.clouds])],
		["northern lights", _hide([heaven.curtains])],
		[MORE_CALLS, _add_calls(screen, solid)],
		[MORE_TRIANGLES, _add_triangles(screen, solid)],
		["everything in the world", _set_on(screen, &"disable_3d", true)],
	]

# The one with the fewest triangles, which nobody would notice so small, but the graphics card has to draw it all the same
static func _smallest(solid: Array) -> MeshInstance3D:
	return solid.reduce(func(a: MeshInstance3D, b: MeshInstance3D) -> MeshInstance3D: return b if b.mesh.get_faces().size() < a.mesh.get_faces().size() else a)

static func _add_calls(screen: Viewport, solid: Array) -> Callable:
	return func() -> Callable:
		var one := _smallest(solid)
		return _put_in_front(screen, one, range(CALLS).map(func(_i: int) -> Mesh: return one.mesh))

static func _add_triangles(screen: Viewport, solid: Array) -> Callable:
	return func() -> Callable:
		var one := _smallest(solid)
		var all := SurfaceTool.new()
		@warning_ignore("integer_division")
		for i in ceili(float(TRIANGLES) / (one.mesh.get_faces().size() / 3)): all.append_from(one.mesh, 0, Transform3D.IDENTITY)
		return _put_in_front(screen, one, [all.commit()])

static func _put_in_front(screen: Viewport, like: MeshInstance3D, meshes: Array) -> Callable:
	const WIDE := 20
	var camera := screen.get_camera_3d()
	var group := Node3D.new()
	camera.add_child(group)
	for i in meshes.size():
		var thing := MeshInstance3D.new()
		thing.mesh = meshes[i]
		thing.material_override = like.material_override if like.material_override else like.get_active_material(0)
		thing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		@warning_ignore("integer_division")
		thing.position = Vector3(i % WIDE - WIDE / 2, i / WIDE, 0) * 0.05 + Vector3.FORWARD * 3
		thing.scale = Vector3.ONE * TINY / maxf(0.01, thing.mesh.get_aabb().get_longest_axis_size())
		group.add_child(thing)
	return group.free

static func _set_on(what: Object, property: StringName, value: Variant) -> Callable:
	return func() -> Callable:
		var before: Variant = what.get(property)
		what.set(property, value)
		return func() -> void: what.set(property, before)

static func _hide(nodes: Array) -> Callable: return _all(nodes.filter(func(node: Node) -> bool: return node != null), &"visible", false)

static func _without_shadows(world: World) -> Callable: return _all(world.find_children("*", "Light3D", true, false), &"shadow_enabled", false)

static func _all(nodes: Array, property: StringName, value: Variant) -> Callable:
	return func() -> Callable:
		var back := nodes.map(func(node: Node) -> Callable: return _set_on(node, property, value).call())
		return func() -> void: for one: Callable in back: one.call()
