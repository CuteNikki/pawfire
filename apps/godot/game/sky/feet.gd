class_name Feet
extends RefCounted
# What everyone's feet do: when they step, jump, land and brush against plants (`follow` in particles.ts). It throws up dust, leaves
# prints, and tells whoever plays the sounds.
#
#   feet.follow(walkers, eyes, seconds, heaven)
#
# `walkers` has everyone: any id > { pose: Pose, steps: how many they made so far, side: which foot that was, 1 for the left one, -1 for the
# right one and 0 for both, foot: where it came down }. Nothing is looked for with those who have `rests` in there, and it's true.
# `ground_at.call(at)` says what is below someone's feet, such as `Footing.felt_at`.

# A foot, or both, came down there
signal stepped(id: Variant, pose: Pose, at: Vector3)
# From where they stood, or swam
signal jumped(id: Variant, pose: Pose, from: Vector3)
# Up to 1 for a landing after a jump, and up to 2 for one from high up
signal landed(id: Variant, pose: Pose, strength: float)
# Someone gets through plants or leaves, which are up to 1 loud
signal brushed(id: Variant, pose: Pose, amount: float)

# Nobody sees what's under the feet of those who are further away than this, in metres
const NEAR := 26.0
# Someone who comes down slower than this just steps down, and a landing looks its hardest at the second, in m/s. Whoever falls from high
# up sounds harder than that until the last.
const LANDS_FROM := 1.6
const HARDEST := 9.0
const FROM_HIGH := 20.0
# How far from their feet someone touches flowers and bushes, in metres, and how far they get until they do again
const TOUCH := 0.3
const BRUSH := 0.35
# Between two steps there's this share of what a step throws up, for every `BRUSH` metres
const TRAIL := 0.15
# How loud plants are when someone gets through them, and leaves on the ground
const RUSTLES := { &"leaf": 0.6, &"fern": 0.4, &"petal": 0.3, &"reed": 0.3 }
const LITTER := 0.45
# The same for the top of a tree, for those who fly through it, how high up the middle of someone is, in metres, and where on a tree with a
# trunk its leaves begin, from 0 to 1
const TREETOP := 0.9
const MIDDLE := 0.45
const LEAVES_FROM := 0.5
# A plant rustles once, and again after someone got this far through the same one or through leaves on the ground, in metres. The next one
# waits until this many seconds are over, unless it's louder: in a field of ferns there's one with almost every step.
const RUSTLES_AGAIN := 1.5
const RUSTLES_APART := 0.25

class Seen:
	extends RefCounted
	var y: float
	var falls := 0.0
	var grounded: bool
	var steps: int
	var brushed_at: Vector3
	# Where the plants are that they touched the last time, and when, where and how loud something rustled
	var touched := PackedVector3Array()
	var rustled := -INF
	var rustled_at := Vector3.INF
	var amount := 0.0

var particles: Particles
# What there is to brush against and to leave prints on, or null for none
var plants: Plants
var footprints: Footprints
var ground_at := func(_at: Vector3) -> StringName: return &"sand"
# How dry the ground is, from 0 to 1
var dry := 1.0
# Its own clock, in seconds, for how old prints are
var time := 0.0
var seen: Dictionary[Variant, Seen] = {}

func _init(its_particles: Particles) -> void: particles = its_particles

func follow(walkers: Dictionary, eyes: Vector3, seconds: float, heaven: Heaven) -> void:
	dry = 1.0 - heaven.weather_now.wetness
	time += seconds
	if footprints: footprints.tell(time)
	if not walkers.has_all(seen.keys()): for id: Variant in seen.keys(): if not walkers.has(id): seen.erase(id)
	if seconds <= 0: return
	for id: Variant in walkers:
		var walker: Dictionary = walkers[id]
		var last: Seen = seen.get(id)
		if last and walker.get(&"rests", false):
			last.falls = 0.0
			continue
		var pose: Pose = walker.pose
		var at := pose.place()
		if not last:
			last = Seen.new()
			last.y = at.y
			last.brushed_at = at
			last.grounded = pose.grounded
			last.steps = walker.steps
			seen[id] = last
			continue
		var falls := (last.y - at.y) / seconds
		if Vector2(at.x - eyes.x, at.z - eyes.z).length_squared() < NEAR * NEAR: walk(id, pose, at, last, falls, walker)
		last.y = at.y
		last.falls = falls
		last.grounded = pose.grounded
		last.steps = walker.steps

func walk(id: Variant, pose: Pose, at: Vector3, last: Seen, falls: float, walker: Dictionary) -> void:
	if pose.grounded and not last.grounded:
		# The frame it lands in is shorter than the others
		var speed := maxf(last.falls, falls)
		var hard := (speed - LANDS_FROM) / (HARDEST - LANDS_FROM)
		if hard > 0:
			particles.thump(at, ground_at.call(at), minf(1, hard))
			landed.emit(id, pose, minf(1, hard) + smoothstep(HARDEST, FROM_HIGH, speed))
			if footprints: footprints.leave_both(at, pose.yaw, ground_at.call(at), time)
	elif not pose.grounded and last.grounded and falls < 0:
		var from := Vector3(at.x, last.y, at.z)
		particles.thump(from, ground_at.call(at), 0)
		jumped.emit(id, pose, from)
	if Vector2(at.x - last.brushed_at.x, at.z - last.brushed_at.z).length_squared() > BRUSH * BRUSH:
		brush(id, pose, at, last)
		if pose.grounded: particles.step(at, pose.yaw, pose.speed, ground_at.call(at), TRAIL, dry)
		last.brushed_at = at
	if not pose.grounded or walker.steps == last.steps: return
	# What it stands on is as high as its owner is, however steep that is
	var foot := Vector3(walker.foot.x, at.y, walker.foot.z)
	var ground: StringName = ground_at.call(foot)
	particles.step(foot, pose.yaw, pose.speed, ground, 1, dry)
	stepped.emit(id, pose, foot)
	if not footprints: return
	if walker.side: footprints.leave(foot, pose.yaw, ground, walker.side, time)
	else: footprints.leave_both(foot, pose.yaw, ground, time)

# What comes off plants, and fallen leaves, when someone moves through them
func brush(id: Variant, pose: Pose, at: Vector3, last: Seen) -> void:
	var amount := 0.0
	var touched := PackedVector3Array()
	var goes_on := last.rustled_at.distance_to(at) < RUSTLES_AGAIN
	var effort := minf(1, pose.speed / Particles.RUN)
	for plant in plants.loose_near(at.x, at.z) if plants else []:
		if Vector2(plant.at.x - at.x, plant.at.z - at.z).length() > plant.radius + TOUCH or at.y > plant.at.y + 0.2 or at.y < plant.at.y - 1.5: continue
		touched.append(plant.at)
		if not goes_on or not plant.at in last.touched: amount = maxf(amount, RUSTLES[plant.kind])
		if plant.kind == &"fern" or plant.kind == &"reed" or randf() > 0.15 + effort * 0.45: continue
		var from: Vector3 = plant.at.lerp(at + Vector3.UP * 0.3, 0.5 if plant.radius else 0.0)
		for i in Particles.roughly(1.5 if plant.radius else 0.7):
			var color: Variant = Plants.leaf_color(plant.colors, randf(), plant.at.x, plant.at.z) if plant.kind == &"leaf" else plant.colors.pick_random()
			if color is String: color = SeasonLook.linear(color)
			particles.flake(plant.kind, from, color, Particles.along(pose.yaw, pose.speed))
	# A jump next to a pine gets as high as its lowest branches as well
	if pose.flies:
		var tree := _treetop_at(at + Vector3.UP * MIDDLE)
		if tree:
			var trunk := Vector3(tree.x, tree.y, tree.z)
			touched.append(trunk)
			if not goes_on or not trunk in last.touched: amount = TREETOP
	last.touched = touched
	if particles.kick(at, pose.yaw, pose.speed) and not goes_on: amount = maxf(amount, LITTER)
	if not amount or (time - last.rustled < RUSTLES_APART and amount <= last.amount): return
	last.rustled = time
	last.rustled_at = at
	last.amount = amount
	brushed.emit(id, pose, amount)

# The tree whose leaves are all around there, or null
static func _treetop_at(at: Vector3) -> Prop:
	for prop in Here.land.near(at.x, at.z):
		var kind: Dictionary = PropKinds.KINDS[prop.kind]
		var tree: Dictionary = kind.flying
		if tree.get("as_a") != &"tree": continue
		var high: float = tree.high * prop.scale
		var from: float = kind.branches.from * prop.scale if kind.branches else high * LEAVES_FROM
		var up := (at.y - prop.y - (high + from) / 2) / ((high - from) / 2)
		if Vector2(at.x - prop.x, at.z - prop.z).length_squared() / (tree.reach * prop.scale) ** 2 + up * up < 1: return prop
	return null
