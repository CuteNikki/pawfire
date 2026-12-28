class_name Flushed
extends MultiMeshInstance3D
# Birds that fly out of a bush that rustled (see `Stirs`), up over the trees and away until nobody sees them anymore. They aren't any
# of those that live here: there's one only for as long as it flies. Where it is goes by the server's clock.

# How many there can be at once
const MOST := 4
# How fast one gets, in m/s, and how quickly it does
const PACE := 6.5
const STARTS := 7.0
# How high it gets above the bush, and how far that takes, in metres: steep enough to get over whoever stands there
const HIGH := 9.0
const HIGH_AFTER := 5.0
# How far away it's gone, in metres, and for how long it gets smaller before that, in seconds
const FAR := 38.0
const LEAVES := 0.8
# If there's something in the way, it looks at so many others, all around
const WAYS := 12
# How far apart the spots are where it looks, how much room it needs in the end, and how quickly that gets more, in metres
const LOOKS_EVERY := 0.4
const CLEAR := 0.4
const CLEARS_BY := 0.3

class Flight:
	extends RefCounted
	var from := Vector3.ZERO
	var way := 0.0
	var since := 0.0
	var size := 1.0
	var tint := Color.WHITE

	func place() -> Vector3: return Flushed.place_after(from, way, SharedTime.exact - since)

var flights: Array[Flight] = []

func _init(material: ShaderMaterial) -> void:
	name = "flushed"
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -Flock.EVERYWHERE, Vector3.ONE * Flock.EVERYWHERE * 2)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = Creatures.shape("birds")
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0
	visible = false

static func gone_after(seconds: float) -> float: return PACE * (seconds - (1.0 - exp(-STARTS * seconds)) / STARTS)
static func _place_at(from: Vector3, way: float, gone: float) -> Vector3:
	return from + Vector3(sin(way) * gone, HIGH * (1.0 - exp(-gone / HIGH_AFTER)), cos(way) * gone)
static func place_after(from: Vector3, way: float, seconds: float) -> Vector3: return _place_at(from, way, gone_after(maxf(0.0, seconds)))

# One flies out of a bush. Returns it, or null if there's no way out.
func fly(stir: Stirs.Stir, since: float, obstacles: Obstacles) -> Flight:
	if flights.size() == MOST: return null
	var way := find_way(stir, obstacles)
	if is_nan(way): return null
	var random := stir.chances("bird")
	var one := Flight.new()
	one.from = stir.middle
	one.way = way
	one.since = since
	one.size = lerpf(Flock.SIZES.x, Flock.SIZES.y, random.next())
	one.tint = Color(Birds.TINTS[int(random.next() * Birds.TINTS.size())]).srgb_to_linear()
	one.tint.a = Birds.SEEN
	flights.append(one)
	return one

# The first one that's free, from where it would like to go on, or NAN
static func find_way(stir: Stirs.Stir, obstacles: Obstacles) -> float:
	for i in WAYS:
		var way := stir.way + TAU * i / WAYS
		if _is_free(stir, way, obstacles): return way
	return NAN

static func _is_free(stir: Stirs.Stir, way: float, obstacles: Obstacles) -> bool:
	# Once it's out of its own leaves
	var gone := stir.bush.radius
	while gone < FAR:
		if not obstacles.is_open(_place_at(stir.middle, way, gone), minf(CLEAR, gone * CLEARS_BY)): return false
		gone += LOOKS_EVERY
	return true

func update() -> void:
	flights = flights.filter(func(one: Flight) -> bool: return gone_after(SharedTime.exact - one.since) < FAR)
	visible = not flights.is_empty()
	multimesh.visible_instance_count = flights.size()
	for i in flights.size():
		var one := flights[i]
		var left := (FAR - gone_after(SharedTime.exact - one.since)) / PACE
		var turned := Basis.from_euler(Vector3(0, one.way, 0)).scaled(Vector3.ONE * one.size * minf(1.0, left / LEAVES))
		multimesh.set_instance_transform(i, Transform3D(turned, one.place()))
		multimesh.set_instance_color(i, one.tint)
		multimesh.set_instance_custom_data(i, Color(Birds.FLIES.x, Birds.FLIES.y, Birds.FLIES.z, one.way))
