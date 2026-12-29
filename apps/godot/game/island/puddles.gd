class_name Puddles
extends MeshInstance3D
# Water that stays on the ground when it pours, and dries up later: puddles.ts of Pawfire. `level` is how much of it there is, and
# `depth_at` how far a spot is from the edge of the puddle it's in. `sunk` are the sticks that lie in them, which the water draws,
# as nothing below it would be seen otherwise.

# How many an island has at most, how far apart they are, and how far from a fire and a hot spring, in metres
const MOST := 34
const APART := 5.5
const FROM_FIRE := 2.8
const FROM_SPRING := 4.0
const TRIES := 6000
# Half as wide as one is, and how much longer than that, in metres
const LEAST := 0.42
const LARGEST := 1.0
const LONGER := 1.7
# Water only stays where the ground is this level around it, and this far from the grass, in metres
const LEVEL := 0.07
const INSIDE := 0.35
# Low ground belongs to the beach, where water seeps away
const DRY_FROM := 0.5
# Some of them are there later than others. Each takes this share of the time to fill up.
const FILLS := 0.5
# How far its shape reaches at most, next to its usual size, for its bays and the wet ground around it
const REACH := 1.45
# Of how many parts it's made, around and outwards, to lie on uneven ground, and how far above that, in metres
const AROUND := 24
const OUT := 6
const LYING := 0.014
# This close to the edge the water is too thin to splash, in metres
const SHORE := 0.03
const SUNK := 8

class Puddle:
	extends RefCounted
	var x: float
	var z: float
	var size: float
	var longer: float
	var turn: float
	# For its bays, and for how early it fills up, each any number from 0 to 1
	var bays: float
	var more: float
	var late: float

# Something long and thin on the ground of a puddle, from one end to the other. It's gone once it `shows` 0.
class Sunk:
	extends RefCounted
	var from: Vector3
	var to: Vector3
	var shows := 1.0

var land: Land
var all: Array[Puddle] = []
var sunk: Array[Sunk] = []
# How much water there is on the ground, from 0 to 1. What's under the snow doesn't count.
var level := 0.0
var material := ShaderMaterial.new()

func make(its_land: Land, pause: Pause) -> void:
	land = its_land
	material.shader = preload("res://game/island/puddles.gdshader")
	# Over the prints that were there before, and under everything else that can be seen through
	material.render_priority = -8
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false
	await _find(pause)
	if all: mesh = await _shape(pause)

# How far out the edge is in a direction, next to its usual size: the same as `rim` in the shader
static func _rim(angle: float, bays: float, more: float) -> float:
	return 1 + 0.17 * sin(angle * 2 + bays * TAU) + 0.1 * sin(angle * 3 + more * TAU) + 0.05 * sin(angle * 5 + bays * PI * 6)

# How far a spot is from the edge of the puddle it's in, in metres, or below 0 next to one or without any around. `full` is how much
# water there is, if it isn't what the player sees.
func depth_at(x: float, z: float, full := level) -> float:
	var most := -1.0
	if full <= 0: return most
	for one in all:
		if absf(one.x - x) > REACH * 2 or absf(one.z - z) > REACH * 2: continue
		var dx := x - one.x
		var dz := z - one.z
		var along := (dx * cos(one.turn) + dz * sin(one.turn)) / (one.size * one.longer)
		var across := (dz * cos(one.turn) - dx * sin(one.turn)) / one.size
		var within := sqrt(along * along + across * across) / _rim(atan2(across, along), one.bays, one.more)
		var late := one.late * (1 - FILLS)
		most = maxf(most, (sqrt(smoothstep(late, late + FILLS, full)) - within) * one.size)
	return most

# Whether there's a puddle at a spot, and not only its edge
func is_in(x: float, z: float, full := level) -> bool: return depth_at(x, z, full) > SHORE

# Level spots on the ways and around the fires, the same ones for everyone
func _find(pause: Pause) -> void:
	var random := Lots.new(land.seed + 77)
	for i in TRIES:
		if all.size() >= MOST: break
		if i % 32 == 0 and pause.is_due(): await pause.over()
		var spot := land.anywhere(random.next)
		var one := Puddle.new()
		one.x = spot.x
		one.z = spot.z
		one.size = random.between(LEAST, LARGEST)
		one.longer = random.between(1, LONGER)
		one.turn = random.next() * PI
		one.bays = random.next()
		one.more = random.next()
		one.late = random.next()
		if land.bare_distance(one.x, one.z) > -INSIDE - one.size * 0.6: continue
		var height := land.terrain_height(one.x, one.z)
		if height < DRY_FROM or land.on_strand(one.x, one.z) > 0 or Roofs.is_under(land, one.x, one.z): continue
		var reach := one.size * one.longer
		if land.fires.any(func(fire: Point) -> bool: return fire.distance_to(spot) < FROM_FIRE + reach): continue
		if land.springs.any(func(spring: Point) -> bool: return spring.distance_to(spot) < FROM_SPRING + reach): continue
		if all.any(func(other: Puddle) -> bool: return sqrt((other.x - one.x) ** 2 + (other.z - one.z) ** 2) < APART): continue
		if _fits(one, height): all.append(one)

func _fits(one: Puddle, height: float) -> bool:
	if not _is_free(one.x, one.z, height): return false
	for i in 12:
		var angle := i / 12.0 * TAU
		var far := _rim(angle, one.bays, one.more)
		var along := cos(angle) * far * one.size * one.longer
		var across := sin(angle) * far * one.size
		if not _is_free(one.x + along * cos(one.turn) - across * sin(one.turn), one.z + along * sin(one.turn) + across * cos(one.turn), height): return false
	return true

func _is_free(x: float, z: float, height: float) -> bool:
	return (absf(land.terrain_height(x, z) - height) < LEVEL and land.bare_distance(x, z) < 0 and not land.deck_at(x, z)
		and not land.is_blocked(x, z) and not Roofs.is_under(land, x, z))

# All of them in one piece, as they all are filled by the same rain
func _shape(pause: Pause) -> ArrayMesh:
	var places := PackedVector3Array()
	var spots := PackedVector2Array()
	var kinds := PackedFloat32Array()
	var corners := PackedInt32Array()
	for one in all:
		if pause.is_due(): await pause.over()
		var first := places.size()
		for out in OUT + 1:
			for i in AROUND + 1:
				var angle := i / float(AROUND) * TAU
				var spot := Vector2(cos(angle), sin(angle)) * (out / float(OUT) * REACH)
				var dx := spot.x * one.size * one.longer
				var dz := spot.y * one.size
				var x := one.x + dx * cos(one.turn) - dz * sin(one.turn)
				var z := one.z + dx * sin(one.turn) + dz * cos(one.turn)
				places.append(Vector3(x, land.terrain_height(x, z) + LYING, z))
				spots.append(spot)
				kinds.append_array([one.bays, one.more, one.late])
				if out == OUT or i == AROUND: continue
				var corner := first + out * (AROUND + 1) + i
				var next := corner + AROUND + 1
				corners.append_array([corner, next, corner + 1, corner + 1, next, next + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = places
	arrays[Mesh.ARRAY_TEX_UV] = spots
	arrays[Mesh.ARRAY_CUSTOM0] = kinds
	arrays[Mesh.ARRAY_INDEX] = corners
	var shape := ArrayMesh.new()
	shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return shape

# `puddles` and `snow_cover` as the weather has them
func update(puddles: float, snow_cover: float) -> void:
	level = puddles * (1 - snow_cover)
	visible = level > 0 and mesh != null
	if not visible: return
	sunk = sunk.filter(func(one: Sunk) -> bool: return one.shows > 0)
	var sticks := PackedVector4Array()
	var shown := PackedFloat32Array()
	# The last ones, if there are too many
	for one in sunk.slice(-SUNK):
		sticks.append(Vector4(one.from.x, one.from.z, one.to.x, one.to.z))
		shown.append(one.shows)
	sticks.resize(SUNK)
	shown.resize(SUNK)
	material.set_shader_parameter("sticks", sticks)
	material.set_shader_parameter("shown", shown)
