class_name Wake
extends MeshInstance3D
# The trail of someone who moves through the water: a line on both sides that spreads out behind them. wake.ts of Pawfire.

# How long the water stays stirred up behind someone, in seconds
const LIFE := 2.4
# How far apart the points along a wake are, in metres, and how many there can be
const STEP := 0.08
const POINTS := 160
# Half as wide as a wake is around whoever makes it, and how much that grows in a second, in metres
const WIDTH := 0.27
const SPREAD := 0.24
# The front of a wake goes around whoever makes it, in half a circle with so many corners
const BOW := 10
# How many points to both sides of one tell which way the trail goes there, for round corners
const ROUND := 4
# How many of the newest points are evened out a little with each new one: whoever swims along the edge of the sea goes there in small steps
# to the side, which would be jagged lines
const EVEN := 5

# Where each point is, and for each how old it is, how strong, and how far along the trail, in metres
var places := PackedVector2Array()
var ages := PackedFloat32Array()
var strengths := PackedFloat32Array()
var alongs := PackedFloat32Array()
var way := Vector2.ZERO
var strength := 0.0
var height := 0.0
var width := WIDTH
var shape := ArrayMesh.new()

func _init(material: Material, its_height: float) -> void:
	height = its_height
	material_override = material
	mesh = shape
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func is_gone() -> bool: return places.is_empty()

# Whoever makes it is at this spot now. `moving` is false once they stop.
func follow(at: Vector2, moving: bool, seconds: float) -> void:
	strength += (float(moving) - strength) * (1 - exp(-7 * seconds))
	var far := at.distance_to(places[-1]) if places else 0.0
	if places and far < STEP: return
	if far > 0: way = (at - places[-1]) / far
	alongs.append((alongs[-1] if alongs else 0.0) + far)
	places.append(at)
	_even()
	ages.append(0)
	strengths.append(strength)
	if places.size() > POINTS: _forget(1)

# Each gets closer to the middle between those next to it, but for the first and the last
func _even() -> void:
	for i in range(maxi(1, places.size() - 1 - EVEN), places.size() - 1): places[i] = (places[i - 1] + places[i] * 2 + places[i + 1]) / 4

func _forget(count: int) -> void:
	places = places.slice(count)
	ages = ages.slice(count)
	strengths = strengths.slice(count)
	alongs = alongs.slice(count)

# Lets it spread and fade. It goes on up to `head`, for as long as someone makes it, and that's INF otherwise.
func update(seconds: float, head := Vector2.INF) -> void:
	var gone := 0
	for i in ages.size():
		ages[i] += seconds
		if ages[i] > LIFE: gone = i + 1
	if gone: _forget(gone)
	shape.clear_surfaces()
	var count := places.size()
	if count < 2: return
	var corners := PackedVector3Array()
	var wakes := PackedFloat32Array()
	var far := PackedVector2Array()
	for i in count:
		var before := places[maxi(0, i - ROUND)]
		var after := places[i + ROUND] if i + ROUND < count else (head if head != Vector2.INF else places[count - 1])
		var towards := after - before
		towards = towards.normalized() if towards.length() > 0.001 else way
		var half := width + SPREAD * ages[i]
		for side: int in [-1, 1]:
			var at := places[i] + Vector2(-towards.y, towards.x) * half * side
			corners.append(Vector3(at.x, height, at.y))
			# In a bend, the inner side would cross the rest of the trail
			wakes.append_array([half * side, half, ages[i] / LIFE, 0.0 if _crosses(at, i) else strengths[i]])
			far.append(Vector2(alongs[i], 0))
	if head != Vector2.INF:
		for i in BOW + 1:
			var front := Vector2.from_angle(i * PI / 2 / BOW) * width
			var half := front.x
			for side: int in [-1, 1]:
				var at := head + way * front.y + Vector2(-way.y, way.x) * half * side
				corners.append(Vector3(at.x, height, at.y))
				wakes.append_array([half * side, half, 0, strength])
				far.append(Vector2(alongs[-1], 0))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = corners
	arrays[Mesh.ARRAY_CUSTOM0] = wakes
	arrays[Mesh.ARRAY_TEX_UV] = far
	shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)

# Only those close along the trail can be so close, unless it comes back to where it was
func _crosses(at: Vector2, i: int) -> bool:
	for k in range(maxi(0, i - 24), mini(places.size(), i + 25), 2):
		if k == i: continue
		if places[k].distance_squared_to(at) < ((width + SPREAD * ages[k]) * 0.94) ** 2: return true
	return false
