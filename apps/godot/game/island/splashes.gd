class_name Splashes
extends Node3D
# Rings and trails on the water, and drops in the air: splash.ts of Pawfire

const RINGS := 28
const DROPS := 320
# How long a ring takes to fade, in seconds
const RING_LIFE := 1.3
const GRAVITY := 9.0
# How fast bubbles rise, in m/s, and how long they last on the water, in seconds
const BUBBLE_SPEED := 0.9
const BUBBLE_LASTS := 0.35
# Drops a second from wet fur, how many more when it's shaken, and from how far up, in metres
const DROPS_FROM := {
	&"feet": { drips = 4.0, flung = 45.0, top = 0.14 },
	&"belly": { drips = 9.0, flung = 95.0, top = 0.5 },
	&"all": { drips = 14.0, flung = 130.0, top = 1.1 },
}
# Just above the sea, for rings to lie on it
const SURFACE := 0.015
# How often someone who stands in the water makes a ring, in seconds, and how many a second whoever walks through a hot spring
const EVERY := 1.5
const RIPPLES := 5.0
# How fast someone has to come down to make a splash, in m/s
const HARD := 1.5
# What a puddle does under one foot, and under all of someone who jumps into it: how many drops, how fast they fly up and to the
# sides in m/s, how big they are, and how wide the ring gets, in metres
const FOOT := { drops = 5.0, up = 0.9, out = 0.7, big = 0.016, ring = 0.22 }
const JUMP := { drops = 95.0, up = 3.6, out = 2.5, big = 0.038, ring = 1.0 }
# Someone in deep water beats it with their paws from here on, and starts to go under here, in seconds
const STRUGGLES := Vector2(0.15, 0.45)
const GOES_DOWN := 1.9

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
	var y := 0.0
	var is_wet := false
	var is_warm := false
	var next := 0.0

var land: Land
# The share of all particles there are, from 0 to 1
var share := 1.0
var rings := MultiMeshInstance3D.new()
var drops := MultiMeshInstance3D.new()
# Where each ring is, and its age and its size
var ring_places := PackedVector3Array()
var ring_ages := PackedFloat32Array()
var ring_sizes := PackedFloat32Array()
var flying: Array[Drop] = []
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

func make(its_land: Land) -> void:
	land = its_land
	wake_material.shader = preload("res://game/island/wake.gdshader")
	# After the sea, which it lies on
	wake_material.render_priority = -5
	ring_places.resize(RINGS)
	ring_ages.resize(RINGS)
	ring_ages.fill(RING_LIFE)
	ring_sizes.resize(RINGS)
	for i in DROPS: flying.append(Drop.new())
	_start(rings, _ring_shape(), RINGS, preload("res://game/island/ring.gdshader"))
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
	node.multimesh.use_colors = true
	node.multimesh.mesh = shape
	node.multimesh.instance_count = count
	# They are wherever someone is
	node.multimesh.custom_aabb = AABB(Vector3(-land.half, -10, -land.half) * 2, Vector3(land.half * 4, 60, land.half * 4))
	node.visible = false
	add_child(node)

func _ring_shape() -> ArrayMesh:
	const PARTS := 28
	var places := PackedVector3Array()
	for i in PARTS + 1:
		var way := Vector3(cos(i * TAU / PARTS), 0, sin(i * TAU / PARTS))
		places.append(way)
		places.append(way * 0.86)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = places
	var shape := ArrayMesh.new()
	shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arrays)
	return shape

# A ring that grows to `size` metres, on the sea or on water that's higher up
func ring(x: float, z: float, size: float, y := 0.0) -> void:
	var i := next_ring % RINGS
	next_ring += 1
	ring_places[i] = Vector3(x, y + SURFACE, z)
	ring_ages[i] = 0
	ring_sizes[i] = size

# One to throw into the air, or null if it's left out
func _new_drop() -> Drop:
	if randf() >= share: return null
	next_drop += 1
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
		ring(spot.x, spot.z, 0.35)
	if time < GOES_DOWN or randf() > seconds * 14: return
	var drop := _new_drop()
	if not drop: return
	drop.at = Vector3(at.x + (randf() - 0.5) * 0.35, minf(-0.05, at.y + 0.8), at.z + (randf() - 0.5) * 0.35)
	drop.size = 0.022 + randf() * 0.03
	drop.bubble = BUBBLE_LASTS * (0.5 + randf())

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

# How high the water is at a spot: that of a hot spring, or the sea
func _water_at(x: float, z: float) -> float:
	var y := land.terrain_height(x, z)
	var spring := land.in_spring(x, y, z)
	return y + spring if spring > 0 else 0.0

# Something falls into the water, as big as `size`, where 1 is an animal
func plop(x: float, z: float, size: float) -> void:
	plopped.emit(Vector3(x, _water_at(x, z), z), size)
	_rise(x, z, size)

# The water makes room for what falls into it
func _rise(x: float, z: float, size: float) -> void:
	var y := _water_at(x, z)
	ring(x, z, 1.3 * size, y)
	ring(x, z, 0.75 * size, y)
	spray(Vector3(x, y + SURFACE, z), roundi(22 * size), 1.2 + 2.2 * size)

# A foot comes down in a puddle, or all of someone, up to 1 for the hardest
func puddle(at: Vector3, strength: float) -> void:
	var wide := lerpf(FOOT.ring, JUMP.ring, strength)
	var up := lerpf(FOOT.up, JUMP.up, strength)
	var out := lerpf(FOOT.out, JUMP.out, strength)
	var big := lerpf(FOOT.big, JUMP.big, strength)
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
	for id: Variant in visitors:
		var at: Vector3 = visitors[id].at
		var speed: float = visitors[id].speed
		# Most of them are nowhere near any
		var wet := at.y < -0.02 and land.terrain_height(at.x, at.z) < -0.04
		var last: Seen = seen.get(id)
		if not last:
			last = Seen.new()
			last.y = at.y
			last.is_wet = wet
			seen[id] = last
		var falls := (last.y - at.y) / seconds if seconds > 0 else 0.0
		if wet and not last.is_wet and falls > HARD:
			var strength := minf(1, falls / 6)
			jumped_in.emit(Vector3(at.x, 0, at.z), -land.terrain_height(at.x, at.z), strength)
			_rise(at.x, at.z, strength)
		var warm := land.in_spring(at.x, at.y, at.z)
		if warm > 0 and not last.is_warm and falls > HARD:
			var top := at + Vector3.UP * warm
			jumped_in.emit(top, land.in_spring(at.x, land.terrain_height(at.x, at.z), at.z), minf(1, falls / 6))
			puddle(top, minf(1, falls / 6))
		var moving := speed > 0.1
		# Starting a moment after it stops
		last.next = 0.3 if moving else last.next - seconds
		if warm > 0 and (last.next <= 0 or (moving and randf() < seconds * RIPPLES)):
			ring(at.x, at.z, 0.3 if moving else 0.42, at.y + warm)
			last.next = EVERY
		if wet and at.y > -1:
			if last.next <= 0:
				ring(at.x, at.z, 0.42)
				last.next = EVERY
			if not wakes.has(id):
				wakes[id] = Wake.new(wake_material, SURFACE)
				add_child(wakes[id])
			wakes[id].follow(Vector2(at.x, at.z), moving, seconds)
			wakes[id].update(seconds, Vector2(at.x, at.z))
		else: _leave_wake(id)
		last.y = at.y
		last.is_wet = wet
		last.is_warm = warm > 0

# What's left of a trail fades on its own
func _leave_wake(id: Variant) -> void:
	if not wakes.has(id): return
	old_wakes.append(wakes[id])
	wakes.erase(id)

func update(seconds: float) -> void:
	for i in range(old_wakes.size() - 1, -1, -1):
		old_wakes[i].update(seconds)
		if not old_wakes[i].is_gone(): continue
		old_wakes[i].queue_free()
		old_wakes.remove_at(i)
	var shown := 0
	for i in RINGS:
		ring_ages[i] += seconds
		var part := ring_ages[i] / RING_LIFE
		if part >= 1: continue
		var size := ring_sizes[i] * (0.25 + 0.75 * (1 - (1 - part) ** 2))
		rings.multimesh.set_instance_transform(shown, Transform3D(Basis.from_scale(Vector3.ONE * size), ring_places[i]))
		rings.multimesh.set_instance_color(shown, Color(1, 1, 1, 0.75 * (1 - part)))
		shown += 1
	rings.multimesh.visible_instance_count = shown
	rings.visible = shown > 0
	shown = 0
	for drop in flying:
		if drop.size <= 0: continue
		if drop.bubble > 0:
			if drop.at.y < SURFACE: drop.at.y = minf(SURFACE, drop.at.y + BUBBLE_SPEED * seconds)
			else: drop.bubble -= seconds
			if drop.bubble <= 0:
				ring(drop.at.x, drop.at.z, 0.16)
				drop.size = 0
		else:
			drop.speed.y -= GRAVITY * seconds
			drop.at += drop.speed * seconds
			if drop.at.y < maxf(0, land.terrain_height(drop.at.x, drop.at.z)): drop.size = 0
		if drop.size <= 0: continue
		drops.multimesh.set_instance_transform(shown, Transform3D(Basis.from_scale(Vector3.ONE * drop.size), drop.at))
		shown += 1
	drops.multimesh.visible_instance_count = shown
	drops.visible = shown > 0
