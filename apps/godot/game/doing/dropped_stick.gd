class_name DroppedStick
extends MeshInstance3D
# An empty stick that somebody dropped: it falls over, lies there for a while, and disappears. Litter in litter.ts of Pawfire.

const GRAVITY := 9.0
# How far it hops up again once it hits the ground, in metres, and for how long, in seconds
const HOP := 0.035
const HOP_LASTS := 0.17
# How far it flies on, in the way it pointed, in metres
const DRIFT := 0.16
# How long it lies there, and how long it takes to disappear, in seconds
const LIES := 14.0
const GOES := 0.7
# Ends that lie further apart than this in height, in metres, are on both sides of an edge
const EDGE := 0.35
# How often it looks how much of it is in a puddle, which fills up and dries slowly, in seconds
const LOOKS := 0.5
# How hard it hits the water, from 0 to 1
const SPLASH := 0.08
# It's in the sea if it lies lower than this, and on the ground if it's this close to that, in metres
const SEA := 0.03
const ON := 0.1
# Where it can touch the water, as parts of its length from its middle
const TOUCHES: Array[float] = [-0.42, 0.0, 0.42]
# How far rings are from there at most, in metres
const STRAY := 0.07
# Rings on the water once it's down: when, in seconds after that, and how wide they get, in metres
const RIPPLES: Array[Vector2] = [Vector2(0.3, 0.3), Vector2(0.75, 0.24), Vector2(1.4, 0.18)]
# As close as this to where something is held, in metres, it would look like a part of that
const UNDER := 0.35
# At how many spots its shader wants to know how wet it is: the same as in game/doing/held.gdshaderinc
const SPOTS := 9

# Those of the island, if it has any. The main scene sets them.
static var puddles: Puddles
# Everything that lies around, whoever dropped it
static var lying: Array[DroppedStick] = []

var is_down: bool:
	get: return _age >= _falls
var is_gone: bool:
	get: return _age >= LIES + GOES
# Whether any of it is in the water
var is_wet: bool:
	get: return not _touching().is_empty()

var _age := 0.0
var _looked := INF
var _long: float
var _middle: float
# How many of its ripples there were
var _ripples := 0
# What the water shows of it
var _sunk: Puddles.Sunk
var _falls: float
var _from: Vector3
var _to: Vector3
var _turned_from: Quaternion
var _turned_to: Quaternion
var _paint: ShaderMaterial


# `held` is where it was in someone's paw, from `start` to `end` along its z, and `thick` to its middle
func _init(shape: Mesh, colors: PackedVector3Array, held: Transform3D, start: float, end: float, thick: float) -> void:
	mesh = shape
	_paint = HeldShapes.paint(colors, HeldShapes.USUAL_LINE * HeldShapes.SMALL, preload("res://game/doing/dropped.gdshader"))
	_paint.set_shader_parameter(&"ends", Vector2(start, end))
	material_override = _paint
	_long = end - start
	_middle = (start + end) / 2.0
	_from = held * Vector3(0.0, 0.0, _middle)
	_turned_from = held.basis.get_rotation_quaternion()
	var way := _turned_from * Vector3.BACK * Vector3(1.0, 0.0, 1.0)
	way = way.normalized() if way.length_squared() > 1e-4 else Vector3.BACK
	_to = _from + way * DRIFT
	var half := _long / 2.0
	var back := _height_at(_to - way * half)
	var front := _height_at(_to + way * half)
	var middle := _height_at(_to)
	var is_level := absf(front - back) > EDGE
	_to.y = (middle if is_level else maxf(middle, (front + back) / 2.0)) + thick
	if not is_level: way = Vector3(way.x, (front - back) / _long, way.z).normalized()
	_turned_to = Quaternion(Vector3.BACK, way)
	_falls = sqrt(2.0 * maxf(0.01, _from.y - _to.y) / GRAVITY)
	var dry := PackedFloat32Array()
	dry.resize(SPOTS)
	dry.fill(-1.0)
	_paint.set_shader_parameter(&"wet", dry)
	_place()


func _enter_tree() -> void: lying.append(self)


func _exit_tree() -> void:
	lying.erase(self)
	if _sunk: _sunk.shows = 0.0


# It floats in the sea, and lies on the ground of puddles
func _height_at(at: Vector3) -> float: return maxf(0.0, Surfaces.surface_at(Here.land, at.x, at.z, _from.y, 0.0).height)


# Has what lies right under a line disappear, as it does by itself after a while
static func clear_under(from: Vector3, to: Vector3) -> void:
	for one in lying: if one.is_down and one._lies_under(from, to): one._age = maxf(one._age, LIES)


func _lies_under(from: Vector3, to: Vector3) -> bool:
	var flat_from := Vector2(from.x, from.z)
	var flat_to := Vector2(to.x, to.z)
	for part in TOUCHES:
		var spot := _at(part * _long)
		var flat := Vector2(spot.x, spot.z)
		if Geometry2D.get_closest_point_to_segment(flat, flat_from, flat_to).distance_to(flat) < UNDER: return true
	return false


func update(seconds: float) -> void:
	_age += seconds
	_place()
	if _sunk: _sunk.shows = 1.0 - Poses.smooth(LIES, LIES + GOES, _age)
	_looked += seconds
	if not is_down or _looked < LOOKS or not puddles: return
	_looked = 0.0
	var wet := PackedFloat32Array()
	var deepest := -1.0
	for i in SPOTS:
		var spot := _at((i / (SPOTS - 1.0) - 0.5) * _long)
		wet.append(puddles.depth_at(spot.x, spot.z))
		deepest = maxf(deepest, wet[i])
	_paint.set_shader_parameter(&"wet", wet)
	# Even if it's only the tip
	if _sunk or deepest < 0.0: return
	_sunk = Puddles.Sunk.new()
	_sunk.from = _at(-_long / 2.0)
	_sunk.to = _at(_long / 2.0)
	puddles.sunk.append(_sunk)


# What it does to the water since the last time: it splashes, and then there are a few rings
func stir(splashes: Splashes) -> void:
	if not is_down or _ripples > RIPPLES.size() or (_ripples and _age - _falls < RIPPLES[_ripples - 1].x): return
	for spot in _touching():
		if not _ripples:
			splashes.puddle(spot, SPLASH)
			continue
		# No two of them are the same
		var wide := RIPPLES[_ripples - 1].y * randf_range(0.6, 1.3)
		splashes.ring(spot.x + randf_range(-STRAY, STRAY), spot.z + randf_range(-STRAY, STRAY), wide, spot.y)
	_ripples += 1


# The spots of it that are in a puddle or in the sea
func _touching() -> Array[Vector3]:
	var all: Array[Vector3] = []
	for part in TOUCHES:
		var spot := _at(part * _long)
		var is_in := puddles and Here.land.terrain_height(spot.x, spot.z) > spot.y - ON and puddles.depth_at(spot.x, spot.z) > 0.0
		if spot.y < SEA or is_in: all.append(spot)
	return all


# Where a part of it lies in the end, so far from its middle
func _at(along: float) -> Vector3: return _to + _turned_to * Vector3(0.0, 0.0, along)


func _place() -> void:
	var part := minf(1.0, _age / _falls)
	var at := _from.lerp(_to, part)
	at.y = lerpf(_from.y, _to.y, part * part)
	# One end hits the ground first
	var hop := clampf((_age - _falls) / HOP_LASTS, 0.0, 1.0)
	at.y += sin(hop * PI) * HOP
	var turned := Basis(_turned_from.slerp(_turned_to, part * 0.85 + hop * 0.15))
	var size := maxf(0.001, 1.0 - Poses.smooth(LIES, LIES + GOES, _age))
	transform = Transform3D(turned * size, at) * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -_middle))
