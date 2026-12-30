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
const DUST := { &"grass": "#c5d894", &"dirt": "#dfb98f", &"sand": "#f7e8c0", &"wood": "#e3cba6", &"hull": "#e3cba6", &"stone": "#c9ccd0" }
const GRAINS := { &"dirt": "#a87a4c", &"sand": "#e2c583", &"wetSand": "#b89a66" }
# Snow is a little whiter than where it lies (`SNOW` of settled.gdshaderinc), linear, or it would be gray in front of that
const SNOW := Color(1.00382, 1.05133, 1.12) * 1.1
# How much dust a step makes at a run, in puffs, and how many grains and blades it throws up. Whoever walks makes less.
const STEP_DUST := { &"snow": 3.0, &"dirt": 4.0, &"sand": 4.0, &"wood": 1.6, &"hull": 1.6, &"stone": 1.6 }
const STEP_BITS := { &"snow": 4.0, &"grass": 5.0, &"dirt": 1.0, &"sand": 3.0, &"wetSand": 4.0 }
# How fast someone runs, in m/s
const RUN := 6.4
# How far around a foot it comes up, in metres
const SPREAD := 0.16
# Blades in the air are lighter than the grass, or nobody would see them, and not green in fall
const BLADE := "#d3e693"
const DRY := "#e3c368"

# Leaves come off trees that aren't further away than this in metres, and so many a second from all of them together. Which one goes
# when and from where is up to the server's clock and to the tree, for everyone to see the same ones. The settings can leave some out.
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
# Most of them come off trees that aren't pines
const LEAFY := 0.9
const LEAFY_IN_SUMMER := 0.6
# But no tree on its own loses more than this a second, however few there are around it. Pines stay green, and hardly lose any.
const MOST_OFF := { &"oak": 0.8, &"birch": 0.6, &"oldTree": 1.8, &"pine": 0.1 }
# Each tree decides once in so many seconds what falls next, and how many times ago for one that just came into sight, as those are
# still in the air or on the ground. A frame asks a few trees whether it's their turn, and only lets so many of them decide.
const TURN := 1.0
const TURNS_AGO := 12
const ASKED := 16
const DECIDE := 2
# How far someone's feet reach for leaves on the ground, in metres
const TOUCH := 0.3
const SAME_HEIGHT := 0.3

# How many leaves come off a bush that shakes as hard as it can, and how many crumbs of snow, from this much on that lies there
const OFF_LEAVES := 2.6
const OFF_SNOW := 14.0
const SNOWED_IN := 0.35
# How much snow comes off a tree that a snowball hits: grains, one puff for so many of them and how big those are, in metres
const OFF_TREE := 56
const PUFF_EVERY := 4
const PUFF_SIZE := 0.09
# Those are lumps, so much bigger than what a foot throws up. More than that has no room next to its kind.
const LUMPS := 1.55
# How long that goes on, in seconds
const SLIDES := 0.45
# The edge of the branches of those whose snow slides off right there, for one that isn't scaled: how far out at the bottom and at the top,
# and how high up those are, in metres. Whatever is further in can't be seen. Those with bare branches lose it from all of their crown.
const SKIRTS := {
	&"pine": [Vector2(1.95, 0.45), Vector2(1.0, 5.4)], &"christmasTree": [Vector2(1.55, 0.3), Vector2(0.5, 3.6)],
}
const SHAKY: Array[StringName] = [&"oak", &"birch"]
# There, only puffs can be seen from further away: one for so many grains, and how big those are, in metres
const CROWN_PUFF_EVERY := 3
const CROWN_PUFF_SIZE := 0.13
# How far to both sides of where it was hit, in radians, and how far up and down, in metres
const SLIDES_ASIDE := 0.75
const SLIDES_UP := 0.35
const SLIDES_DOWN := 0.8

# What slides off by itself is more, as nobody looks there already: that many grains, one puff for so many of them and how big those are.
# Most of it comes off one side, but some of it all around, or whoever stands behind the tree would only hear it.
const SLAB := 84
const SLAB_PUFF_EVERY := 2
const SLAB_PUFF_SIZE := 0.17
# The cloud where that lands: how many puffs, how big, and how far around, in metres
const LANDS := 9
const LANDS_SIZE := 0.26
const LANDS_WIDE := 0.7

const PRIORITY := 10

# A tree that loses leaves
class Shedding:
	extends RefCounted
	var tree: Prop
	# When its turns begin, as a share of one, and up to which one it has decided
	var phase: float
	var decided := -1
	# How many trees with leaves and how many pines share what falls around here, counting itself
	var leafy := -1
	var pines := 0

	func _init(its_tree: Prop) -> void:
		tree = its_tree
		phase = chances("turn").next()

	func is_pine() -> bool: return tree.kind == &"pine"
	func chances(what: Variant) -> Rounds.Chance: return Rounds.Chance.new(Rounds.seed_of(["leaf", roundi(tree.x * 10), roundi(tree.z * 10), what]))

const EVERYWHERE := AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)

# The island, or null for none
var land: Land:
	set(value):
		land = value
		trees.clear()
		looked_at = Vector3.INF
		if land: for prop in land.props: if CROWNS.has(prop.kind): trees.append(Shedding.new(prop))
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
var trees: Array[Shedding] = []
var close: Array[Shedding] = []
var looked_at := Vector3.INF
var next_asked := 0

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
# Without `random` it's another number on every screen
static func between(random: Rounds.Chance, least: float, most: float) -> float: return lerpf(least, most, random.next()) if random else randf_range(least, most)
static func shaded(color: Color, least: float, most: float, random: Rounds.Chance = null) -> Color:
	var by := between(random, least, most)
	return Color(color.r * by, color.g * by, color.b * by)

# Colors are linear in here. With `random`, it's the same one for everyone.
func puff(at: Vector3, color: Color, size: float, speed: Vector3, random: Rounds.Chance = null, later := 0.0) -> void:
	if share < 1.0 and between(random, 0, 1) > share: return
	var lasts := between(random, PUFF_LASTS.x, PUFF_LASTS.y)
	puffs.multimesh.set_instance_transform(next_puff, Transform3D(Basis(speed, Vector3(time + later, lasts, size * between(random, 0.7, 1.2)), Vector3.ZERO), at + Vector3.UP * size * 0.4))
	puffs.multimesh.set_instance_color(next_puff, shaded(color, 0.94, 1.05, random))
	puffs.multimesh.visible_instance_count = maxi(puffs.multimesh.visible_instance_count, next_puff + 1)
	next_puff = (next_puff + 1) % PUFFS
	puffs_end = maxf(puffs_end, time + later + lasts)

# How fast the wind takes something along that comes off somewhere at a moment
static func drift_at(at: Vector3, moment: float) -> float: return DRIFTS + maxf(0.0, Wind.blew_at(at, moment) - CALM) * BLOWN

# With `random`, it's the same one for everyone. It may begin so many seconds later, or have begun that long ago below 0.
# Someone who picked fewer of them only gets some, but for those that `always` have to be there. `size` is up to 1.55.
func flake(kind: StringName, at: Vector3, color: Color, speed: Vector3, random: Rounds.Chance = null, later := 0.0, always := false, size := 1.0) -> void:
	if between(random, 0, 1) > share and not always: return
	var is_like: Dictionary = KINDS[kind]
	var drift := drift_at(at, SharedTime.exact + later) if is_like.floats else 0.0
	var begins := time + later
	var lands := lands_after(is_like, at, speed, drift)
	var gone: float = begins + lands + is_like.rests + SHRINKS
	if gone < time: return
	var i := next_flake
	var spin := between(random, 2, 6) * (1 if between(random, 0, 1) < 0.5 else -1)
	var says := Basis(speed, Vector3(begins, lands, between(random, 0, TAU)), Vector3(between(random, 0, TAU), spin, is_like.id + between(random, 0.75, 1.25) * size / 2))
	flakes.multimesh.set_instance_transform(i, Transform3D(says, at))
	# How fast the wind takes it along is where it would be seen through
	flakes.multimesh.set_instance_color(i, Color(shaded(color, 0.92, 1.08, random), drift))
	flakes.multimesh.visible_instance_count = maxi(flakes.multimesh.visible_instance_count, i + 1)
	next_flake = (i + 1) % FLAKES
	flakes_end = maxf(flakes_end, gone)
	if kind == &"leaf":
		lying[i] = place_after(is_like, at, speed, lands, drift)
		lies_from[i] = begins + lands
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

# The color of what comes off the ground, by those of the others
static func color_of(ground: StringName, others: Dictionary) -> Color: return SNOW if ground == &"snow" else SeasonLook.linear(others[ground])

# What the ground throws up at a spot, besides dust. `out` gives how fast each goes, but for how fast it goes up.
func bits(at: Vector3, ground: StringName, count: int, up: float, out: Callable) -> void:
	if not GRAINS.has(ground) and not ground in [&"grass", &"snow"]: return
	var is_grass := ground == &"grass"
	var color := SeasonLook.linear(BLADE) if is_grass else color_of(ground, GRAINS)
	if is_grass: color = color.lerp(SeasonLook.linear(DRY), fall * 0.8)
	for i in count:
		var speed: Vector3 = out.call()
		speed.y = up * randf_range(0.5, 1)
		flake(&"blade" if is_grass else &"grain", at + Vector3(randf_range(-0.1, 0.1), 0.04, randf_range(-0.1, 0.1)), color, speed)

# A foot comes down on `ground`, pushing off against the way someone goes: the left one with `side` at 1, the right one at -1,
# and 0 for in between. `amount` is how much of the usual comes off the ground, and `dry` from 0 in the rain to 1.
func step(at: Vector3, yaw: float, speed: float, ground: StringName, amount: float, dry: float) -> void:
	if not ground or ground == &"puddle": return
	var effort := pow(minf(1, speed / RUN), 1.5)
	var ahead := Vector3(sin(yaw), 0, cos(yaw))
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	# From under its heel
	var foot := at - ahead * 0.06
	var back := func(strength: float) -> Vector3: return (ahead * -randf_range(0.3, 1) + right * randf_range(-0.4, 0.4)) * strength
	if STEP_DUST.has(ground):
		var color := color_of(ground, DUST)
		for i in roughly(STEP_DUST[ground] * effort * amount * (1.0 if ground == &"snow" else dry)):
			var speed_back: Vector3 = back.call(effort)
			speed_back.y = randf_range(0.15, 0.4)
			puff(foot + Vector3(randf_range(-SPREAD, SPREAD), 0, randf_range(-SPREAD, SPREAD)), color, 0.05 + effort * 0.07, speed_back)
	bits(foot, ground, roughly(STEP_BITS.get(ground, 0.0) * effort * amount), 1.2 + effort * 1.4, back.bind(1.1 * effort))

# A ring of dust around someone who jumps or lands, up to 1 for the hardest landing
func thump(at: Vector3, ground: StringName, strength: float) -> void:
	if not ground or ground == &"puddle": return
	if DUST.has(ground) or ground == &"snow":
		var color := color_of(ground, DUST)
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
	for i in roughly(7 * much): puff(spread.call(), SNOW, 0.12, out.call(1.3, 0.7))
	for i in roughly(18 * much): flake(&"grain", spread.call(), SNOW, out.call(1.7, 1.5))

# A snowball hit a tree somewhere, or it was too much for the branches there, `by_itself`: the snow that lies on it slides off, the same
# for everyone
func shake_tree(tree: Prop, at: Vector3, snow_cover: float, by_itself := false) -> void:
	if snow_cover < SNOWED_IN: return
	var random := Rounds.Chance.new(Rounds.seed_of(["snow", roundi(at.x * 10), roundi(at.y * 10), roundi(at.z * 10)]))
	var snow := SNOW
	var skirt: Array = SKIRTS.get(tree.kind, [])
	var side := atan2(at.x - tree.x, at.z - tree.z)
	var high := (at.y - tree.y) / tree.scale
	var puff_every := SLAB_PUFF_EVERY if by_itself else (PUFF_EVERY if skirt else CROWN_PUFF_EVERY)
	var puff_size := SLAB_PUFF_SIZE if by_itself else (PUFF_SIZE if skirt else CROWN_PUFF_SIZE)
	for i in SLAB if by_itself else OFF_TREE:
		var turn := between(random, -1, 1)
		turn = side + (turn * absf(turn) * PI if by_itself else turn * SLIDES_ASIDE)
		var up := high + between(random, -SLIDES_DOWN, SLIDES_UP)
		var out := 0.0
		if skirt:
			up = clampf(up, skirt[1].x, skirt[1].y)
			out = remap(up, skirt[1].x, skirt[1].y, skirt[0].x, skirt[0].y)
		else:
			turn = random.next() * TAU
			up = between(random, CROWNS[tree.kind][1].x, CROWNS[tree.kind][1].y)
			out = between(random, CROWNS[tree.kind][0].x, CROWNS[tree.kind][0].y)
		var way := Vector3(sin(turn), 0, cos(turn))
		var from := Vector3(tree.x, tree.y, tree.z) + (way * out + Vector3.UP * up) * tree.scale
		var later := random.next() * SLIDES
		flake(&"grain", from, snow, way * between(random, 0.1, 0.8) + Vector3.UP * between(random, -0.4, 0.4), Rounds.Chance.new(int(random.next() * Rounds.MASK)), later, false, LUMPS)
		if i % puff_every == 0: puff(from, SNOW, puff_size, way * 0.4 + Vector3.DOWN * 1.2, Rounds.Chance.new(int(random.next() * Rounds.MASK)), later if by_itself else 0.0)

# Where most of that lands: it's dusted up around there
func land_snow(at: Vector3) -> void:
	var random := Rounds.Chance.new(Rounds.seed_of(["lands", roundi(at.x * 10), roundi(at.z * 10)]))
	for i in LANDS:
		var way := Vector3(1, 0, 0).rotated(Vector3.UP, random.next() * TAU)
		puff(at + way * random.next() * LANDS_WIDE, SNOW, LANDS_SIZE, way * 0.8 + Vector3.UP * between(random, 0.2, 0.8), random)

# Whether any comes off it. The old tree is too thick to shake.
static func is_shaky(kind: StringName) -> bool: return SKIRTS.has(kind) or kind in SHAKY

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
		# Everyone sees it fly up the same way
		var random := Rounds.Chance.new(Rounds.seed_of(["kick", roundi(there.x * 10), roundi(there.z * 10)]))
		random.next()
		flake(&"leaf", there, color, along(yaw, speed, random) * (0.5 + minf(1, speed / RUN) * 0.5), random)
		kicked = true
	return kicked

# A bush shakes by itself: leaves of its color come off it, or crumbs of the snow that lies on it, the same ones for everyone
func shake_off(stir: Stirs.Stir, shake: Stirs.Shake, snow_cover: float) -> void:
	var random := stir.chances(shake.take)
	var bush := stir.bush
	var is_snowed_in := snow_cover > SNOWED_IN
	var greens: Array = Plants.BUSHES[bush.kind]
	for i in roundi((OFF_SNOW if is_snowed_in else OFF_LEAVES) * shake.strength * (0.5 + random.next())):
		var out := Vector3(1, 0, 0).rotated(Vector3.UP, random.next() * TAU)
		var from := stir.middle + (out * lerpf(0.3, 0.8, random.next()) + Vector3.UP * 0.6) * bush.radius
		var leaf := Plants.leaf_color(greens, random.next(), bush.x, bush.z)
		var color := SNOW if is_snowed_in else leaf
		var speed := out * lerpf(0.3, 1.0, random.next()) + Vector3.UP * lerpf(0.9, 2.0, random.next())
		flake(&"grain" if is_snowed_in else &"leaf", from, color, speed, Rounds.Chance.new(int(random.next() * Rounds.MASK)))

# How fast something flies that someone brushes against
static func along(yaw: float, speed: float, random: Rounds.Chance = null) -> Vector3:
	return Vector3(sin(yaw) * speed * 0.35 + between(random, -0.5, 0.5), between(random, 1, 2.2), cos(yaw) * speed * 0.35 + between(random, -0.5, 0.5))

func find_trees(eyes: Vector3) -> void:
	if looked_at.distance_to(eyes) <= FALLING / 10: return
	looked_at = eyes
	close.clear()
	for one in trees:
		# Whoever flies high above them sees none either
		if absf(one.tree.y - eyes.y) < FALLING and is_near(one.tree, eyes.x, eyes.z): close.append(one)

static func is_near(tree: Prop, x: float, z: float) -> bool: return (tree.x - x) ** 2 + (tree.z - z) ** 2 < FALLING * FALLING

# Not those around the player, as everyone is somewhere else
func _count_around(one: Shedding) -> void:
	one.leafy = 0
	for other in trees:
		if not is_near(other.tree, one.tree.x, one.tree.z): continue
		if other.is_pine(): one.pines += 1
		else: one.leafy += 1

# Lets leaves go now and then
func shed(eyes: Vector3, nature: StringName) -> void:
	if trees.is_empty(): return
	var torn := 1.0 + maxf(0.0, Wind.whole - CALM) * TEARS
	var often: float = OFTEN[nature] * torn
	if often == 0.0: return
	find_trees(eyes)
	var leafy := LEAFY_IN_SUMMER if nature == &"summer" else LEAFY
	var left := DECIDE
	for i in mini(ASKED, close.size()):
		var one := close[next_asked % close.size()]
		next_asked = (next_asked + 1) % close.size()
		# A turn ahead, for nothing to begin too late
		var now := floori(SharedTime.exact / TURN + one.phase) + 1
		if now == one.decided: continue
		if one.leafy < 0: _count_around(one)
		var much: float = often * TURN
		if one.is_pine(): much *= (1.0 - leafy if one.leafy else 1.0) / one.pines
		else: much *= (leafy if one.pines else 1.0) / one.leafy
		much = minf(much, MOST_OFF[one.tree.kind] * torn * TURN)
		for turn in range(maxi(one.decided, now - TURNS_AGO) + 1, now + 1):
			var random := one.chances(turn)
			for k in floori(much + random.next()): _drop(one.tree, nature, random, (turn - one.phase + random.next()) * TURN - SharedTime.exact)
		# One that just came into sight is enough work for a frame
		left -= 1 if now - one.decided == 1 else DECIDE
		one.decided = now
		if left <= 0: break

# One from somewhere in its crown
func _drop(tree: Prop, nature: StringName, random: Rounds.Chance, later: float) -> void:
	var reach: Vector2 = CROWNS[tree.kind][0]
	var height: Vector2 = CROWNS[tree.kind][1]
	var out := Vector3(between(random, reach.x, reach.y) * tree.scale, 0, 0).rotated(Vector3.UP, random.next() * TAU)
	let_go(tree, Vector3(tree.x, tree.y + between(random, height.x, height.y) * tree.scale, tree.z) + out, nature, random, later)

# Lets one go from a spot in a tree, as it is in a season, and always if someone looks at it
func let_go(tree: Prop, at: Vector3, nature: StringName, random: Rounds.Chance, later := 0.0, always := false) -> void:
	# The same half of them as in their shader
	var blossoms := nature == &"spring" and (tree.kind == &"oldTree" or tree.kind == &"oak" and SeasonLook.lot_of(tree.x, tree.z) < 0.5)
	var colors: Array = LEAVES[tree.kind]
	var color: String = colors[int(random.next() * colors.size())]
	if blossoms: color = SeasonLook.BLOSSOM
	elif nature == &"fall" and tree.kind != &"pine": color = SeasonLook.drawn(SeasonLook.GOLDEN if tree.kind == &"birch" else SeasonLook.FALL_LEAVES, tree.x, tree.z)
	# Each has chances of its own, or leaving one out would change the next
	flake(&"petal" if blossoms else &"leaf", at, SeasonLook.linear(color), Vector3.ZERO, Rounds.Chance.new(int(random.next() * Rounds.MASK)), later, always)

# Where one is so many seconds after it came off at a moment
static func leaf_at(from: Vector3, moment: float, seconds: float) -> Vector3:
	return place_after(KINDS[&"leaf"], from, Vector3.ZERO, maxf(0.0, seconds), drift_at(from, moment))

func update(seconds: float, eyes: Vector3, nature: StringName) -> void:
	time += seconds
	shed(eyes, nature)
	puffs.visible = time < puffs_end
	flakes.visible = time < flakes_end
	if puffs.visible: (puffs.material_override as ShaderMaterial).set_shader_parameter("time", time)
	if flakes.visible: (flakes.material_override as ShaderMaterial).set_shader_parameter("time", time)
