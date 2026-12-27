class_name Particles
extends Node3D
# Dust, grains and blades of grass from under everyone's feet, what comes off plants, snow that bursts, and leaves falling from the
# trees (particles.ts). Each is written once, with where and how fast it starts and when it lands. Its shader does the rest.

# How many there are at once. The oldest go first.
const PUFFS := 200
const FLAKES := 420

# How quickly things stop in the air, how fast they fall in the end in m/s, and for how long they lie there. Width, thickness and
# length are in metres. `id` is what the shader calls them.
const KINDS := {
	&"grain": { id = 0, drag = 0.6, falls = 6.0, rests = 0.1, size = Vector3(0.045, 0.08, 0.045), floats = false },
	&"blade": { id = 1, drag = 3.2, falls = 1.5, rests = 1.2, size = Vector3(0.06, 0.05, 0.24), floats = false },
	&"petal": { id = 2, drag = 3.4, falls = 0.5, rests = 2.5, size = Vector3(0.09, 0.08, 0.12), floats = true },
	&"leaf": { id = 3, drag = 2.4, falls = 0.48, rests = 7.0, size = Vector3(0.14, 0.13, 0.22), floats = true },
}
# How long flakes take to get smaller until they're gone, in seconds
const SHRINKS := 0.6
# Just above the ground, for flakes to lie on it
const LYING := 0.02
# Nothing falls for longer than this, in seconds
const LONGEST := 20.0
# How fast the wind takes leaves and petals along, in m/s: on a calm day, and more for how hard it blows once it's more than that
const DRIFTS := 0.39
const BLOWN := 2.6
const CALM := 0.2
# How many more of them it tears off
const TEARS := 2.0
# How long puffs last, in seconds
const PUFF_LASTS := Vector2(0.4, 0.65)

# The dust each kind of ground gives off, and grains. Wet sand has no dust.
const DUST := { &"snow": "#eef4ff", &"grass": "#c5d894", &"dirt": "#dfb98f", &"sand": "#f7e8c0", &"wood": "#e3cba6", &"stone": "#c9ccd0" }
const GRAINS := { &"snow": "#f7faff", &"dirt": "#a87a4c", &"sand": "#e2c583", &"wetSand": "#b89a66" }
# How much dust a step makes at a run, in puffs, and how many grains and blades it throws up. Whoever walks makes less.
const STEP_DUST := { &"snow": 3.0, &"dirt": 4.0, &"sand": 4.0, &"wood": 1.6, &"stone": 1.6 }
const STEP_BITS := { &"snow": 4.0, &"grass": 5.0, &"dirt": 1.0, &"sand": 3.0, &"wetSand": 4.0 }
# How fast someone runs, in m/s
const RUN := 6.4
# How far around a foot it comes up, in metres
const SPREAD := 0.16
# Blades in the air are lighter than the grass, or nobody would see them, and not green in fall
const BLADE := "#d3e693"
const DRY := "#e3c368"

# Leaves come off trees that aren't further away than this in metres, and so many a second
const FALLING := 20.0
const OFTEN := { &"spring": 7.0, &"summer": 3.0, &"fall": 10.0, &"winter": 0.0 }
const LEAVES := {
	&"oak": ["#93cc6b", "#a9cf62", "#d8c755", "#e8a94e"], &"birch": ["#b9d968", "#cfdc62", "#f2cf5a"],
	&"oldTree": ["#93cc6b", "#a9cf62", "#a3d271"], &"pine": ["#4b8f5b", "#5ca262", "#8a7a4c"],
}
# Where on a tree they come off: how far out, and how high up, in metres for one that isn't scaled
const CROWNS := {
	&"oak": [Vector2(0.9, 1.7), Vector2(2.3, 3.2)], &"birch": [Vector2(0.4, 0.9), Vector2(2.4, 4.4)],
	&"oldTree": [Vector2(1.5, 4.2), Vector2(4, 5.4)], &"pine": [Vector2(0.7, 1.3), Vector2(1.6, 3)],
}
# Gusts that are at least this strong blow snow off the trees, up to once in so many seconds each, and that likely
const SNOWY_GUST := 0.62
const SNOWY_WIND := 0.6
const DUSTS_EVERY := 1.2
const DUSTS := 0.35
# How much snow there has to be on them, from 0 to 1, how much comes off at once, and how fast that goes, in m/s
const DEEP := 0.4
const DUSTS_PUFFS := 5
const DUSTS_SPEED := 12.0
# Most of them come off trees that aren't pines
const LEAFY := 0.9
const LEAFY_IN_SUMMER := 0.6
# How far someone's feet reach for leaves on the ground, in metres
const TOUCH := 0.3
const SAME_HEIGHT := 0.3

const PRIORITY := 10
const EVERYWHERE := AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)

# The island, or null for none
var land: Land:
	set(value):
		land = value
		trees.clear()
		looked_at = Vector3.INF
		if land: for prop in land.props: if CROWNS.has(prop.kind): trees.append(prop)
# The share of all that there are, from the settings
var share := 1.0
# How much of fall it is, from 0 to 1
var fall := 0.0
var time := 0.0
var puffs := make_node(PUFFS, "res://game/sky/puff.gdshader")
var flakes := make_node(FLAKES, "res://game/sky/flake.gdshader")
var next_puff := 0
var next_flake := 0
# When the last of them is gone
var puffs_end := 0.0
var flakes_end := 0.0
# Where leaves lie, from when until when, by which flake it is
var lying: Dictionary[int, Vector3] = {}
var lies_from := PackedFloat64Array()
var lies_until := PackedFloat64Array()
var trees: Array[Prop] = []
var close: Array[Prop] = []
var close_leafy: Array[Prop] = []
var looked_at := Vector3.INF
var to_fall := 0.0
# How much snow lies on the trees, from 0 to 1
var snow_cover := 0.0
var _dusted := -1

func _init() -> void:
	puffs.multimesh.mesh = QuadMesh.new()
	flakes.multimesh.mesh = make_flake()
	lies_from.resize(FLAKES)
	lies_until.resize(FLAKES)
	add_child(puffs)
	add_child(flakes)

static func make_node(count: int, shader: String) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.use_colors = true
	node.multimesh.instance_count = count
	node.multimesh.visible_instance_count = 0
	var material := ShaderMaterial.new()
	material.shader = load(shader)
	material.render_priority = PRIORITY
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = EVERYWHERE
	node.layers = Lamps.ONE_ROUND
	node.visible = false
	return node

# A leaf, petal, blade or grain, by how it's scaled: pointed at both ends, and folded along its middle
static func make_flake() -> ArrayMesh:
	var tip := Vector3(0, 0, 0.5)
	var end := Vector3(0, 0, -0.5)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([end, Vector3(-0.5, 0.18, 0.05), tip, end, tip, Vector3(0.5, 0.18, 0.05)])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made

# How many there are if it's `amount` on average
static func roughly(amount: float) -> int: return floori(amount + randf())
static func shaded(color: Color, least: float, most: float) -> Color:
	var by := randf_range(least, most)
	return Color(color.r * by, color.g * by, color.b * by)

# Colors are linear in here
func puff(at: Vector3, color: Color, size: float, speed: Vector3, longer := 1.0) -> void:
	if share < 1.0 and randf() > share: return
	var lasts := randf_range(PUFF_LASTS.x, PUFF_LASTS.y) * longer
	puffs.multimesh.set_instance_transform(next_puff, Transform3D(Basis(speed, Vector3(time, lasts, size * randf_range(0.7, 1.2)), Vector3.ZERO), at + Vector3.UP * size * 0.4))
	puffs.multimesh.set_instance_color(next_puff, shaded(color, 0.94, 1.05))
	puffs.multimesh.visible_instance_count = maxi(puffs.multimesh.visible_instance_count, next_puff + 1)
	next_puff = (next_puff + 1) % PUFFS
	puffs_end = maxf(puffs_end, time + lasts)

func flake(kind: StringName, at: Vector3, color: Color, speed: Vector3) -> void:
	if share < 1.0 and randf() > share: return
	var is_like: Dictionary = KINDS[kind]
	var drift := DRIFTS + maxf(0.0, Wind.blows_at(at) - CALM) * BLOWN if is_like.floats else 0.0
	var lands := lands_after(is_like, at, speed, drift)
	var gone: float = time + lands + is_like.rests + SHRINKS
	var i := next_flake
	var spin := randf_range(2, 6) * (1 if randf() < 0.5 else -1)
	var says := Basis(speed, Vector3(time, lands, randf() * TAU), Vector3(randf() * TAU, spin, is_like.id + randf_range(0.75, 1.25) / 2))
	flakes.multimesh.set_instance_transform(i, Transform3D(says, at))
	# How fast the wind takes it along is where it would be seen through
	flakes.multimesh.set_instance_color(i, Color(shaded(color, 0.92, 1.08), drift))
	flakes.multimesh.visible_instance_count = maxi(flakes.multimesh.visible_instance_count, i + 1)
	next_flake = (i + 1) % FLAKES
	flakes_end = maxf(flakes_end, gone)
	if kind == &"leaf":
		lying[i] = place_after(is_like, at, speed, lands, drift)
		lies_from[i] = time + lands
		lies_until[i] = gone - SHRINKS
	else: lying.erase(i)

# Where something is so many seconds after it started, as in the shader but for its swinging
static func place_after(is_like: Dictionary, at: Vector3, speed: Vector3, seconds: float, drift: float) -> Vector3:
	var goes := Vector3(Wind.WAY.x * drift, -is_like.falls, Wind.WAY.y * drift)
	return at + goes * seconds + (speed - goes) * (1 - exp(-is_like.drag * seconds)) / is_like.drag

func height_at(x: float, z: float, y: float) -> float: return maxf(0, land.floor_height(x, z, y) if land else 0.0) + LYING

# When it reaches the ground, in seconds. The ground is different where it lands, so that takes a second look.
func lands_after(is_like: Dictionary, at: Vector3, speed: Vector3, drift: float) -> float:
	var seconds := 0.0
	var ground := height_at(at.x, at.z, at.y)
	for look in 3:
		var falls: float = is_like.falls
		# As if it had stopped already, which only is too early, and then closer and closer
		seconds = maxf(0, (at.y - ground + (speed.y + falls) / is_like.drag) / falls)
		for i in 3:
			var left := exp(-is_like.drag * seconds)
			var height: float = at.y - falls * seconds + (speed.y + falls) * (1 - left) / is_like.drag - ground
			var falling: float = falls - (speed.y + falls) * left
			if falling < 0.01: break
			seconds = maxf(0, seconds + height / falling)
		var there := place_after(is_like, at, speed, seconds, drift)
		var other := height_at(there.x, there.z, at.y)
		if absf(other - ground) < LYING: break
		ground = other
	return minf(seconds, LONGEST)

# What the ground throws up at a spot, besides dust. `out` gives how fast each goes, but for how fast it goes up.
func bits(at: Vector3, ground: StringName, count: int, up: float, out: Callable) -> void:
	if not GRAINS.has(ground) and ground != &"grass": return
	var is_grass := ground == &"grass"
	var color := SeasonLook.linear(BLADE if is_grass else GRAINS[ground])
	if is_grass: color = color.lerp(SeasonLook.linear(DRY), fall * 0.8)
	for i in count:
		var speed: Vector3 = out.call()
		speed.y = up * randf_range(0.5, 1)
		flake(&"blade" if is_grass else &"grain", at + Vector3(randf_range(-0.1, 0.1), 0.04, randf_range(-0.1, 0.1)), color, speed)

# A foot comes down on `ground`, pushing off against the way someone goes: the left one with `side` at 1, the right one at -1,
# and 0 for in between. `amount` is how much of the usual comes off the ground, and `dry` from 0 in the rain to 1.
func step(at: Vector3, yaw: float, speed: float, ground: StringName, side: int, amount: float, dry: float) -> void:
	if not ground or ground == &"puddle": return
	var effort := pow(minf(1, speed / RUN), 1.5)
	var ahead := Vector3(sin(yaw), 0, cos(yaw))
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var foot := at + right * side * 0.09 - ahead * 0.08
	var back := func(strength: float) -> Vector3: return (ahead * -randf_range(0.3, 1) + right * randf_range(-0.4, 0.4)) * strength
	if STEP_DUST.has(ground):
		var color := SeasonLook.linear(DUST[ground])
		for i in roughly(STEP_DUST[ground] * effort * amount * (1.0 if ground == &"snow" else dry)):
			var speed_back: Vector3 = back.call(effort)
			speed_back.y = randf_range(0.15, 0.4)
			puff(foot + Vector3(randf_range(-SPREAD, SPREAD), 0, randf_range(-SPREAD, SPREAD)), color, 0.05 + effort * 0.07, speed_back)
	bits(foot, ground, roughly(STEP_BITS.get(ground, 0.0) * effort * amount), 1.2 + effort * 1.4, back.bind(1.1 * effort))

# A ring of dust around someone who jumps or lands, up to 1 for the hardest landing
func thump(at: Vector3, ground: StringName, strength: float) -> void:
	if not ground or ground == &"puddle": return
	if DUST.has(ground):
		var color := SeasonLook.linear(DUST[ground])
		var count := roundi((3 if ground == &"grass" else 5) + strength * 7)
		var start := randf() * TAU
		for i in count:
			var way := Vector3(1, 0, 0).rotated(Vector3.UP, start + (i + randf_range(-0.25, 0.25)) / count * TAU)
			puff(at + way * 0.15, color, 0.08 + strength * 0.12, (way + Vector3.UP * randf_range(0.08, 0.3)) * (0.8 + strength * 1.6))
	var out := func() -> Vector3: return Vector3(1, 0, 0).rotated(Vector3.UP, randf() * TAU) * randf_range(0.4, 1.2) * (0.6 + strength)
	bits(at, ground, roughly(2 + strength * 9), 1 + strength * 1.5, out)

# A snowball breaks apart, or snow falls off something: up to 1 for the most of it, going on `way` a little
func burst(at: Vector3, much: float, way := Vector3.ZERO) -> void:
	var out := func(speed: float, up: float) -> Vector3: return Vector3(randf_range(-1, 1), randf_range(0.1, 1) * up, randf_range(-1, 1)) * speed + way * randf_range(0, 0.16)
	var spread := func() -> Vector3: return at + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.08
	for i in roughly(7 * much): puff(spread.call(), SeasonLook.linear(DUST[&"snow"]), 0.12, out.call(1.3, 0.7))
	for i in roughly(18 * much): flake(&"grain", spread.call(), SeasonLook.linear(GRAINS[&"snow"]), out.call(1.7, 1.5))

# Leaves on the ground fly up again around someone's feet. Whether there were any.
func kick(at: Vector3, yaw: float, speed: float) -> bool:
	var kicked := false
	for i: int in lying.keys():
		if lies_until[i] < time:
			lying.erase(i)
			continue
		var there := lying[i]
		if lies_from[i] > time or absf(there.y - at.y) > SAME_HEIGHT or Vector2(there.x - at.x, there.z - at.z).length_squared() > TOUCH * TOUCH: continue
		var color := flakes.multimesh.get_instance_color(i)
		# This one goes, and one just like it starts
		flakes.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.ZERO, Vector3(-LONGEST * 2, 0, 0), Vector3.ZERO), there))
		lying.erase(i)
		flake(&"leaf", there, color, along(yaw, speed) * (0.5 + minf(1, speed / RUN) * 0.5))
		kicked = true
	return kicked

# How fast something flies that someone brushes against
static func along(yaw: float, speed: float) -> Vector3:
	return Vector3(sin(yaw) * speed * 0.35 + randf_range(-0.5, 0.5), randf_range(1, 2.2), cos(yaw) * speed * 0.35 + randf_range(-0.5, 0.5))

func find_trees(eyes: Vector3) -> void:
	if looked_at.distance_to(eyes) <= FALLING / 10: return
	looked_at = eyes
	close.assign(trees.filter(func(tree: Prop) -> bool: return Vector2(tree.x - eyes.x, tree.z - eyes.z).length() < FALLING))
	close_leafy.assign(close.filter(func(tree: Prop) -> bool: return tree.kind != &"pine"))

# Gusts blow snow off the pines, off the same ones at the same time for everyone
func dust(eyes: Vector3) -> void:
	if trees.is_empty() or snow_cover < DEEP or Wind.strength < SNOWY_WIND: return
	var count := floori(SharedTime.exact / DUSTS_EVERY)
	if count == _dusted: return
	_dusted = count
	find_trees(eyes)
	var way := Vector3(Wind.WAY.x, 0.0, Wind.WAY.y)
	var white := SeasonLook.linear(DUST[&"snow"])
	for tree in close:
		if tree.kind != &"pine" or Rounds.chance_of(["dust", roundi(tree.x * 8), roundi(tree.z * 8), count]) > DUSTS: continue
		var foot := Vector3(tree.x, tree.y, tree.z)
		if Wind.gust_at(foot) < SNOWY_GUST: continue
		var height := lerpf(1.6, 3.2, Rounds.chance_of(["height", roundi(tree.x * 8), count])) * tree.scale
		for i in DUSTS_PUFFS:
			var at := foot + Vector3.UP * (height + randf_range(-0.3, 0.3)) + way * randf_range(0.5, 1.1) * tree.scale + way.rotated(Vector3.UP, PI / 2) * randf_range(-0.6, 0.6) * tree.scale
			puff(at, white, randf_range(0.16, 0.3), way * DUSTS_SPEED * randf_range(0.6, 1.1) + Vector3.UP * randf_range(-0.5, 0.4), 2.2)

# Lets a leaf go now and then
func shed(eyes: Vector3, nature: StringName, seconds: float) -> void:
	if trees.is_empty(): return
	var often: float = OFTEN[nature] * (1.0 + maxf(0.0, Wind.strength - CALM) * TEARS)
	to_fall = minf(to_fall + seconds * often, often)
	if to_fall < 1: return
	find_trees(eyes)
	while to_fall >= 1:
		to_fall -= 1
		var from := close_leafy if close_leafy and randf() < (LEAFY_IN_SUMMER if nature == &"summer" else LEAFY) else close
		if from.is_empty(): continue
		var tree: Prop = from.pick_random()
		var reach: Vector2 = CROWNS[tree.kind][0]
		var height: Vector2 = CROWNS[tree.kind][1]
		var at := Vector3(tree.x, tree.y + randf_range(height.x, height.y) * tree.scale, tree.z) + Vector3(randf_range(reach.x, reach.y) * tree.scale, 0, 0).rotated(Vector3.UP, randf() * TAU)
		# The same half of them as in their shader
		var blossoms := nature == &"spring" and (tree.kind == &"oldTree" or tree.kind == &"oak" and SeasonLook.lot_of(tree.x, tree.z) < 0.5)
		var color: String = LEAVES[tree.kind].pick_random()
		if blossoms: color = SeasonLook.BLOSSOM
		elif nature == &"fall" and tree.kind != &"pine": color = SeasonLook.drawn(SeasonLook.GOLDEN if tree.kind == &"birch" else SeasonLook.FALL_LEAVES, tree.x, tree.z)
		flake(&"petal" if blossoms else &"leaf", at, SeasonLook.linear(color), Vector3.ZERO)

func update(seconds: float, eyes: Vector3, nature: StringName) -> void:
	time += seconds
	shed(eyes, nature, seconds)
	dust(eyes)
	puffs.visible = time < puffs_end
	flakes.visible = time < flakes_end
	if puffs.visible: (puffs.material_override as ShaderMaterial).set_shader_parameter("time", time)
	if flakes.visible: (flakes.material_override as ShaderMaterial).set_shader_parameter("time", time)
