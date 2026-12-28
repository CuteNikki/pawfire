class_name LeaveOut
# Everything whose cost is worth knowing, and how to draw a frame without it (benchmark/leave-out.ts). Only what's drawn is left
# out: what the scripts do for each is in the parts of a scene already.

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
		["nothing, which shows how exact these are", _hide([])],
		["other players", _hide(others)],
		["your own character", _hide([world.me])],
		["simple shadows of those further away", _hide([world.far_shadows])],
		["names and messages above heads", _hide([world.above])],
		["the rest of the interface", _hide([Ui.root])],
		["what the benchmark shows meanwhile", _hide(Ui.root.find_children("*", "LiveResults", true, false))],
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
		["everything in the world", _set_on(screen, &"disable_3d", true)],
	]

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
