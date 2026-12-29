class_name Splashes
extends Node3D
# Rings and trails on the water, and drops in the air: splash.ts of Pawfire

const RINGS := 160
const DROPS := 320
# How long a ring takes to fade, in seconds
const RING_LIFE := 1.5
const GRAVITY := 9.0
# How fast bubbles rise, in m/s, and how long they last on the water, in seconds
const BUBBLE_SPEED := 0.9
const BUBBLE_LASTS := 0.35
# How far from the edge of a hot spring rings end, in metres
const SHORE := 0.12
# Drops a second from wet fur, how many more when it's shaken, and from how far up, in metres
const DROPS_FROM := {
	&"feet": { drips = 4.0, flung = 45.0, top = 0.14 },
	&"belly": { drips = 9.0, flung = 95.0, top = 0.5 },
	&"all": { drips = 14.0, flung = 130.0, top = 1.1 },
}
# Just above the sea, for rings to lie on it
const SURFACE := 0.015
# Rings around someone who stands, sits or floats in the water: how often one starts, how long it lasts, both in seconds, how far
# it gets beyond them, in metres, and how well it shows
const CALM := { every = 1.05, lasts = 3.1, far = 0.85, shows = 0.62 }
# And those of each step, which start at the leg that made it, `from` so far from its middle, up to where the water gets to the body, in metres
const STEP := { lasts = 1.7, far = 0.55, shows = 0.42, from = 0.07 }
const LEG_DEEP := 0.35
# How wide someone is where the water ends, in metres, unless `visitors` has it
const WIDE := 0.22
# From this speed on, steps throw up drops, in m/s
const FAST := 2.2
# How far someone in a puddle can go until it's measured again how much of it is around them, in metres, and how far beyond its edge
# rings may get
const MEASURES := 0.08
const OVER := 0.04
# Nobody gets this far from one frame to the next, unless they were put somewhere else, in metres
const APART := 2.0
# From this size on, drops make a ring where they come down, in metres
const BIG := 0.028
# How fast someone has to come down to make a splash, or jump up, in m/s
const HARD := 1.5
# What a puddle does under one foot, and under all of someone who jumps into it: how many drops, how fast they fly up and to the
# sides in m/s, how big they are, and how wide the ring gets, in metres
const FOOT := { drops = 5.0, up = 0.9, out = 0.7, big = 0.016, ring = 0.22 }
const JUMP := { drops = 95.0, up = 3.6, out = 2.5, big = 0.038, ring = 1.0 }
# Someone in deep water beats it with their paws from here on, and starts to go under here, in seconds
const STRUGGLES := Vector2(0.15, 0.45)
const GOES_DOWN := 1.9
# How often feet of those who swim throw up some, in a second
const KICKS := 11.0

# Something falls into the water at a spot, as big as `size`, where 1 is an animal
signal plopped(at: Vector3, size: float)
# Someone jumps or falls into water that is so deep, up to 1 for the hardest
signal jumped_in(at: Vector3, depth: float, strength: float)

class Drop:
	extends RefCounted
	var at := Vector3.ZERO
	var speed := Vector3.ZERO
	var size := 0.0
	# For a bubble, how long it stays on the water before it bursts, in seconds
	var bubble := 0.0

class Seen:
	extends RefCounted
	var at := Vector3.ZERO
	var is_wet := false
	# Whether there was neither water nor a puddle around them
	var is_dry := false
	var next := 0.0
	var steps := 0
	# Whether they were on their way up, or down, so fast that the water notices
	var leaps := false
	var falls := false
	# How far they are from the edge of the puddle they're in, or below 0, and where they were when that was measured
	var room := -1.0
	var measured := Vector3.INF

var land: Land
var puddles: Puddles
# The share of all particles there are, from 0 to 1
var share := 1.0
var rings := MultiMeshInstance3D.new()
var drops := MultiMeshInstance3D.new()
# The clock of the rings, which grow by themselves, and when the last one is gone, in seconds
var time := 0.0
var ends := 0.0
var flying: Array[Drop] = []
# Whether there are any drops in the air or bubbles in the water
var are_flying := false
var next_ring := 0
var next_drop := 0
# Parts of a drop that are still to leave someone's fur
var to_fling := 0.0
# Everyone who was seen in or over the water a moment ago, and the trail everyone in it makes
var seen: Dictionary[Variant, Seen] = {}
var wakes: Dictionary[Variant, Wake] = {}
# Trails that nobody makes any longer
var old_wakes: Array[Wake] = []
var wake_material := ShaderMaterial.new()
var trails := Wakes.new(wake_material)
# Where the picture is taken from
var view := Transform3D.IDENTITY

func make(its_land: Land) -> void:
	land = its_land
	wake_material.shader = preload("res://game/island/wake.gdshader")
	# After the sea, which it lies on
	wake_material.render_priority = -5
	add_child(trails)
	for i in DROPS: flying.append(Drop.new())
	_start(rings, _ring_shape(), RINGS, preload("res://game/island/ring.gdshader"))
	_forget_rings()
	rings.material_override.render_priority = -4
	var ball := SphereMesh.new()
	ball.radius = 1
	ball.height = 2
	ball.radial_segments = 7
	ball.rings = 4
	_start(drops, ball, DROPS, preload("res://game/island/drop.gdshader"))

func _start(node: MultiMeshInstance3D, shape: Mesh, count: int, shader: Shader) -> void:
	var material := ShaderMaterial.new()
	material.shader = shader
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.mesh = shape
	node.multimesh.instance_count = count
	# They are wherever someone is
	node.multimesh.custom_aabb = AABB(Vector3(-land.half, -10, -land.half) * 2, Vector3(land.half * 4, 60, land.half * 4))
	node.visible = false
	add_child(node)

# From within the inner of its two lines to a bit beyond the outer one, which is 1 from the middle. It faces up.
func _ring_shape() -> ArrayMesh:
	const PARTS := 40
	var places := PackedVector3Array()
	for i in PARTS + 1:
		var way := Vector3(cos(i * TAU / PARTS), 0, sin(i * TAU / PARTS))
		places.append(way * 0.5)
		places.append(way * 1.12)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = places
	var shape := ArrayMesh.new()
	shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arrays)
	return shape

# A ring that grows to `size` metres, on the sea or on water that's higher up. It starts `from` so far from its middle, or a quarter
# of its size, and shows as well as `shows`, up to 1.
func ring(x: float, z: float, size: float, y := 0.0, from := -1.0, lasts := RING_LIFE, shows := 0.85) -> void:
	for spring in land.springs:
		# Not over the ground around it, which begins a bit later than its water ends
		var room := Spot.SPRING.radius - Exact.hypot(x - spring.x, z - spring.z)
		if room > 0 and absf(y - spring.water) < 0.1: size = minf(size, maxf(room - SHORE, from + SHORE))
	var i := next_ring % RINGS
	next_ring += 1
	var says := Basis(Vector3(size * 0.25 if from < 0 else from, size, shows), Vector3(time, lasts, 0), Vector3.ZERO)
	rings.multimesh.set_instance_transform(i, Transform3D(says, Vector3(x, y + SURFACE, z)))
	ends = maxf(ends, time + lasts)

# None of them are there any longer, so their clock can start again, for it to stay exact
func _forget_rings() -> void:
	time = 0
	ends = 0
	next_ring = 0
	for i in RINGS: rings.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.ZERO, Vector3(-1, 0.5, 0), Vector3.ZERO), Vector3.ZERO))

# One to throw into the air, or null if it's left out
func _new_drop() -> Drop:
	if randf() >= share: return null
	next_drop += 1
	are_flying = true
	return flying[next_drop % DROPS]

func _throw(at: Vector3, speed: Vector3, size: float) -> void:
	var drop := _new_drop()
	if not drop: return
	drop.at = at
	drop.speed = speed
	drop.size = size
	drop.bubble = 0

# Drops flying off a spot, up to `speed` metres a second
func spray(at: Vector3, count: int, speed: float) -> void:
	for i in count:
		var turn := randf() * TAU
		var way := Vector3(cos(turn), 0, sin(turn))
		_throw(at + way * 0.1, way * randf() * speed * 0.6 + Vector3.UP * speed * (0.4 + randf() * 0.6), 0.014 + randf() * 0.018)

# How hard paws beat the water after so many seconds in it, up to 1: `splashing` of cat-poses.ts
static func splashing(time: float) -> float: return smoothstep(STRUGGLES.x, STRUGGLES.y, time) * (1 - smoothstep(GOES_DOWN - 0.2, GOES_DOWN + 0.35, time))

# Someone in deep water, for `time` seconds: paws beating it up, and bubbles once they're going under
func struggle(at: Vector3, time: float, seconds: float) -> void:
	if randf() < seconds * 16 * splashing(time):
		var turn := randf() * TAU
		var spot := Vector3(at.x + cos(turn) * 0.38, SURFACE, at.z + sin(turn) * 0.38)
		spray(spot, 4, 1.9)
		if randf() < 0.3: ring(spot.x, spot.z, 0.5)
	if time < GOES_DOWN or randf() > seconds * 14: return
	var drop := _new_drop()
	if not drop: return
	drop.at = Vector3(at.x + (randf() - 0.5) * 0.35, minf(-0.05, at.y + 0.8), at.z + (randf() - 0.5) * 0.35)
	drop.size = 0.022 + randf() * 0.03
	drop.bubble = BUBBLE_LASTS * (0.5 + randf())

# Feet that beat the water behind someone who swims
func kick(at: Vector3, seconds: float) -> void:
	if randf() > seconds * KICKS: return
	var spot := Vector3(at.x + (randf() - 0.5) * 0.25, _water_at(at.x, at.z) + SURFACE, at.z + (randf() - 0.5) * 0.25)
	spray(spot, 3, 1.3)
	if randf() < 0.25: ring(spot.x, spot.z, 0.35, spot.y - SURFACE)

# Water leaving someone's fur: it drips down, and flies off to all sides when they shake themselves, up to 1
func fling(at: Vector3, soaked: StringName, shaking: float, seconds: float) -> void:
	var from: Dictionary = DROPS_FROM[soaked]
	to_fling += seconds * (from.drips + shaking * from.flung)
	while to_fling >= 1:
		to_fling -= 1
		var turn := randf() * TAU
		var dx := cos(turn)
		var dz := sin(turn)
		var speed := shaking * (1.2 + randf() * 1.8)
		# The head is wider than the rest
		var up: float = from.top * (0.14 + randf() * 0.86)
		var out := 0.3 if up > 0.6 else 0.2
		# Off along the way it turns
		_throw(at + Vector3(dx * out, up, dz * out), Vector3((dx - dz * 0.6) * speed, shaking * (0.4 + randf() * 1.2), (dz + dx * 0.6) * speed), 0.012 + randf() * 0.014)

# How high the water is at a spot: that of a hot spring or a puddle, or the sea
func _water_at(x: float, z: float) -> float:
	var y := land.terrain_height(x, z)
	var spring := land.in_spring(x, y, z)
	return y + spring if spring > 0 else maxf(0.0, y)

# Something falls into the water, as big as `size`, where 1 is an animal
func plop(x: float, z: float, size: float) -> void:
	var at := Vector3(x, _water_at(x, z), z)
	plopped.emit(at, size)
	_rise(at, size)

# The water makes room for what falls into it, which is so wide, in metres
func _rise(at: Vector3, size: float, wide := 0.0) -> void:
	ring(at.x, at.z, wide + 1.9 * size, at.y, wide + 0.2 * size, 1.4 + 1.2 * size, 0.95)
	ring(at.x, at.z, wide + 1.1 * size, at.y, wide, 1.2 + 1.4 * size, 0.8)
	spray(at + Vector3.UP * SURFACE, roundi(30 * size), 1.2 + 2.2 * size)

# A foot comes down in a puddle, or all of someone, up to 1 for the hardest
func puddle(at: Vector3, strength: float) -> void:
	var wide := lerpf(FOOT.ring, JUMP.ring, strength)
	var up := lerpf(FOOT.up, JUMP.up, strength)
	var out := lerpf(FOOT.out, JUMP.out, strength)
	var big := lerpf(FOOT.big, JUMP.big, strength)
	# Not over the ground around it
	var room := puddles.depth_at(at.x, at.z) if puddles else -1.0
	if room > 0: wide = minf(wide, room + OVER)
	ring(at.x, at.z, wide, at.y)
	if strength > 0.5: ring(at.x, at.z, wide * 0.55, at.y)
	# Most of it is pushed away to the sides, and a little goes straight up
	for i in ceili(lerpf(FOOT.drops, JUMP.drops, strength)):
		var turn := randf() * TAU
		var way := Vector3(cos(turn), 0, sin(turn))
		var far := 0.35 + 0.65 * randf()
		_throw(at + way * 0.16 + Vector3.UP * SURFACE, way * out * far + Vector3.UP * up * (0.35 + 0.65 * randf()) * (1.25 - 0.5 * far), big * (0.4 + 0.6 * randf()))

# The water around everyone who is in it. `visitors` has everyone as `Nature.update` says.
func follow(visitors: Dictionary, seconds: float) -> void:
	for id: Variant in seen.keys():
		if visitors.has(id): continue
		seen.erase(id)
		_leave_wake(id)
	var has_puddles := puddles and puddles.level > 0
	for id: Variant in visitors:
		var who: Dictionary = visitors[id]
		var last: Seen = seen.get(id)
		# Whoever just stands there on dry ground gets no wetter
		if last and last.is_dry and not has_puddles and who.get(&"rests", false): continue
		var at: Vector3 = who.at
		var speed: float = who.speed
		var steps: int = who.get("steps", 0)
		if not last:
			last = Seen.new()
			last.at = at
			last.steps = steps
			seen[id] = last
		elif last.at.distance_squared_to(at) > APART * APART:
			last.at = at
			_leave_wake(id)
		elif last.is_dry and last.at == at and last.steps == steps and not has_puddles: continue
		# Most of them are nowhere near any
		var ground := land.terrain_height(at.x, at.z)
		var warm := land.in_spring(at.x, at.y, at.z)
		var wet := warm > 0 or (at.y < -0.02 and ground < -0.04)
		var up := (at.y - last.at.y) / seconds if seconds > 0 else 0.0
		var top := at.y + warm if warm > 0 else 0.0
		var wide: float = who.get("wide", WIDE)
		if wet:
			var deep := land.in_spring(at.x, ground, at.z) if warm > 0 else -ground
			_stir(last, Vector3(at.x, top, at.z), up, deep, wide)
			var moving := speed > 0.1
			# Each step makes one, and they go on by themselves a moment after it stops
			var stepped := steps != last.steps and at.y > -1
			if stepped:
				if top - at.y > LEG_DEEP: _wade(at, top, speed, wide * 0.7)
				else: _wade(who.foot, top, speed, STEP.from)
			if moving or stepped: last.next = 0.25
			elif at.y > -1:
				last.next -= seconds
				if last.next <= 0:
					ring(at.x, at.z, wide + CALM.far * randf_range(0.85, 1.15), top, wide, CALM.lasts, CALM.shows)
					last.next = CALM.every
			if at.y > -1:
				if wakes.has(id) and absf(wakes[id].height - top - SURFACE) > 0.01: _leave_wake(id)
				var wake: Wake = wakes.get(id)
				if not wake:
					wake = Wake.new(top + SURFACE)
					wakes[id] = wake
				wake.width = maxf(wide, Wake.WIDTH)
				wake.follow(Vector2(at.x, at.z), moving, seconds)
				wake.update(seconds)
			else: _leave_wake(id)
		else:
			_leave_wake(id)
			last.is_dry = not has_puddles
			if not last.is_dry: _stir_puddle(last, at, speed, who.foot if steps != last.steps else Vector3.INF, seconds)
		last.at = at
		last.steps = steps
		last.is_wet = wet
		if wet: last.is_dry = false
		last.leaps = up > HARD
		last.falls = up < -HARD

# Someone jumps into the water, or up and down in it, where it ends at `top` and is so deep
func _stir(last: Seen, top: Vector3, up: float, deep: float, wide: float) -> void:
	var strength := minf(1, absf(up) / 6)
	if not last.is_wet and up < -HARD:
		jumped_in.emit(top, deep, strength)
		_rise(top, strength, wide)
	# They take some of it along
	elif last.is_wet and up > HARD and not last.leaps:
		ring(top.x, top.z, wide + 0.7, top.y, wide, 1.9, 0.75)
		spray(top, roundi(4 + 8 * strength), 1.2 + strength)
	# Down again without having left it
	elif last.is_wet and last.falls and up > -0.5:
		ring(top.x, top.z, wide + 0.9, top.y, wide, 2.1, 0.8)
		spray(top, 6, 1.4)

# There's only so much room for rings in a puddle, and it's too shallow for a trail.
# Someone's foot came down at `foot`, if that's anywhere.
func _stir_puddle(last: Seen, at: Vector3, speed: float, foot: Vector3, seconds: float) -> void:
	if foot.is_finite() and at.y < land.terrain_height(foot.x, foot.z) + 0.05:
		var around := puddles.depth_at(foot.x, foot.z) + OVER
		if around > Puddles.SHORE + OVER: ring(foot.x, foot.z, minf(around, STEP.from + STEP.far), at.y, STEP.from, STEP.lasts, STEP.shows * 1.4)
	if last.measured.distance_squared_to(at) > MEASURES * MEASURES or last.next <= 0:
		last.measured = at
		last.room = puddles.depth_at(at.x, at.z) if at.y < land.terrain_height(at.x, at.z) + 0.05 else -1.0
	var room := last.room + OVER
	if speed > 0.1: last.next = 0.25
	else: last.next -= seconds
	if last.room < Puddles.SHORE:
		if last.next <= 0: last.next = CALM.every
	elif speed <= 0.1 and last.next <= 0:
		if room > WIDE * 1.2: ring(at.x, at.z, minf(room, WIDE + CALM.far * 0.8), at.y, WIDE * 0.8, CALM.lasts * 0.8, CALM.shows)
		last.next = CALM.every

func _wade(at: Vector3, top: float, speed: float, wide: float) -> void:
	ring(at.x, at.z, wide + STEP.far, top, wide, STEP.lasts, STEP.shows)
	if speed > FAST: spray(Vector3(at.x, top + SURFACE, at.z), 3, 0.7 + speed * 0.18)

# What's left of a trail fades on its own
func _leave_wake(id: Variant) -> void:
	if not wakes.has(id): return
	wakes[id].head = Vector2.INF
	old_wakes.append(wakes[id])
	wakes.erase(id)

func update(seconds: float) -> void:
	for i in range(old_wakes.size() - 1, -1, -1):
		old_wakes[i].update(seconds)
		if old_wakes[i].is_gone(): old_wakes.remove_at(i)
	if wakes or old_wakes or trails.visible: trails.draw(wakes.values() + old_wakes, view)
	time += seconds
	rings.visible = time < ends
	if rings.visible: (rings.material_override as ShaderMaterial).set_shader_parameter("time", time)
	elif ends > 0: _forget_rings()
	else: time = 0
	if not are_flying: return
	var shown := 0
	for drop in flying:
		if drop.size <= 0: continue
		if drop.bubble > 0:
			drop.at.y += BUBBLE_SPEED * seconds
			# Places are rounded, so one that's put at the surface could be a little below it for good
			if drop.at.y >= SURFACE:
				drop.at.y = SURFACE
				drop.bubble -= seconds
			if drop.bubble <= 0:
				ring(drop.at.x, drop.at.z, 0.16)
				drop.size = 0
		else:
			drop.speed.y -= GRAVITY * seconds
			drop.at += drop.speed * seconds
			var ground := land.terrain_height(drop.at.x, drop.at.z)
			if drop.at.y < maxf(0, ground):
				# Back in the sea
				if ground < -0.04 and drop.size > BIG: ring(drop.at.x, drop.at.z, 5 * drop.size + 0.08, 0.0, 0.02, 0.9, 0.6)
				drop.size = 0
		if drop.size <= 0: continue
		drops.multimesh.set_instance_transform(shown, Transform3D(Basis.from_scale(Vector3.ONE * drop.size), drop.at))
		shown += 1
	drops.multimesh.visible_instance_count = shown
	drops.visible = shown > 0
	are_flying = drops.visible
