class_name Wake
extends RefCounted
# The trail of someone who moves through the water: a line on both sides that spreads out behind them. wake.ts of Pawfire. All of
# them are drawn at once, see `Wakes`.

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
# How many points to both sides of one can be so close to its side that the trail crosses itself there, and how close that is, as a
# share of how wide it is
const AROUND := 24
const CROSSES := 0.94
# Only in a bend that is this much tighter than the trail gets wide, or where someone was slower than this, in m/s
const TIGHT := 1.35
# As seen over so many points, for one doesn't tell much
const BENDS := 4
const SLOW := 1.3
# Four numbers for each corner
const NUMBERS := 4
const SIDES: Array[float] = [-1.0, 1.0]

# Where each point is, and for each how old it is, how strong, and how far along the trail, in metres
var places := PackedVector2Array()
var ages := PackedFloat32Array()
var strengths := PackedFloat32Array()
var alongs := PackedFloat32Array()
# How many points up to each were in such a bend
var bends := PackedInt32Array()
var way := Vector2.ZERO
var strength := 0.0
var height := 0.0
var width := WIDTH
# Up to where it goes on for as long as someone makes it, and that's INF otherwise
var head := Vector2.INF
# The trail behind as it was last drawn, and how long ago that was, in seconds
var _spots := PackedVector3Array()
var _numbers := PackedFloat32Array()
var _far := PackedVector2Array()
var _drawn_for := 0.0

static var bow := PackedVector2Array(range(BOW + 1).map(func(i: int) -> Vector2: return Vector2.from_angle(i * PI / 2 / BOW)))

func _init(its_height: float) -> void: height = its_height

func is_gone() -> bool: return places.is_empty()
# One point is no trail
func is_seen() -> bool: return places.size() > 1

# Whoever makes it is at this spot now. `moving` is false once they stop.
func follow(at: Vector2, moving: bool, seconds: float) -> void:
	head = at
	strength += (float(moving) - strength) * (1 - exp(-7 * seconds))
	var far := at.distance_to(places[-1]) if places else 0.0
	if places and far < STEP: return
	if far > 0: way = (at - places[-1]) / far
	bends.append((bends[-1] if bends else 0) + int(_is_bend(far)))
	alongs.append((alongs[-1] if alongs else 0.0) + far)
	places.append(at)
	_even()
	ages.append(0)
	strengths.append(strength)
	if places.size() > POINTS: _forget(1)

# Each gets closer to the middle between those next to it, but for the first and the last
func _even() -> void:
	for i in range(maxi(1, places.size() - 1 - EVEN), places.size() - 1): places[i] = (places[i - 1] + places[i] * 2 + places[i + 1]) / 4

# Whether it's too tight on the last bit up to here, or was gone too slowly
func _is_bend(far: float) -> bool:
	var count := places.size()
	if count <= BENDS or far < SLOW * ages[-1]: return true
	var before := places[count - BENDS] - places[count - BENDS - 1]
	return absf(before.angle_to(way)) * (width + SPREAD * LIFE) * TIGHT > alongs[-1] - alongs[-BENDS] + far

func _forget(count: int) -> void:
	places = places.slice(count)
	ages = ages.slice(count)
	strengths = strengths.slice(count)
	alongs = alongs.slice(count)
	bends = bends.slice(count)

# Lets it spread and fade
func update(seconds: float) -> void:
	_drawn_for += seconds
	var gone := 0
	for i in ages.size():
		ages[i] += seconds
		if ages[i] > LIFE: gone = i + 1
	if gone: _forget(gone)

# What `Wakes` puts together. The trail behind only spreads slowly, so it's enough to do that now and then: `every` so many seconds.
func draw(spots: PackedVector3Array, numbers: PackedFloat32Array, far: PackedVector2Array, every: float) -> void:
	if _drawn_for >= every or _spots.size() == 0:
		_drawn_for = 0
		_draw_trail()
	# A strip goes on to the next one through two corners that take up no room
	if spots:
		_twice(spots, numbers, far, spots[-1])
		_twice(spots, numbers, far, _spots[0])
	spots.append_array(_spots)
	numbers.append_array(_numbers)
	far.append_array(_far)
	if head == Vector2.INF: return
	var long := Vector2(alongs[-1], 0)
	for i in BOW + 1:
		var front := bow[i] * width
		var middle := head + way * front.y
		var aside := Vector2(-way.y, way.x) * front.x
		for side: float in SIDES:
			var at := middle + aside * side
			spots.append(Vector3(at.x, height, at.y))
			for number: float in [front.x * side, front.x, 0.0, strength]: numbers.append(number)
			far.append(long)

func _twice(spots: PackedVector3Array, numbers: PackedFloat32Array, far: PackedVector2Array, at: Vector3) -> void:
	spots.append(at)
	for i in NUMBERS: numbers.append(0.0)
	far.append(Vector2.ZERO)

func _draw_trail() -> void:
	var count := places.size()
	_spots.resize(count * 2)
	_numbers.resize(count * 2 * NUMBERS)
	_far.resize(count * 2)
	var end := head if head != Vector2.INF else places[count - 1]
	var corner := 0
	var number := 0
	for i in count:
		var place := places[i]
		var towards := (places[i + ROUND] if i + ROUND < count else end) - places[maxi(0, i - ROUND)]
		towards = towards.normalized() if towards.length_squared() > 0.000001 else way
		var half := width + SPREAD * ages[i]
		var aside := Vector2(-towards.y, towards.x) * half
		var may_cross := bends[mini(count - 1, i + AROUND)] > bends[maxi(0, i - AROUND)]
		for side: float in SIDES:
			var at := place + aside * side
			_spots[corner] = Vector3(at.x, height, at.y)
			_far[corner] = Vector2(alongs[i], 0)
			_numbers[number] = half * side
			_numbers[number + 1] = half
			_numbers[number + 2] = ages[i] / LIFE
			# In a bend, the inner side would cross the rest of the trail
			_numbers[number + 3] = 0.0 if may_cross and _crosses(at, i) else strengths[i]
			corner += 1
			number += NUMBERS

# Only those close along the trail can be so close, unless it comes back to where it was
func _crosses(at: Vector2, i: int) -> bool:
	for k in range(maxi(0, i - AROUND), mini(places.size(), i + AROUND + 1), 2):
		if k == i: continue
		if places[k].distance_squared_to(at) < ((width + SPREAD * ages[k]) * CROSSES) ** 2: return true
	return false
