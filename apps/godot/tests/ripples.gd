extends "res://tests/checks.gd"
# What the water does around someone in the sea and in a hot spring: standing, walking, jumping, and put somewhere else

const FRAME := 1.0 / 60
const DEEP := -0.3

var _splashes := Splashes.new()
var _land := Land.new(Land.HUB_SIZE, Land.HUB_SEED)
var _began := 0
var _plunges := 0

func run() -> void:
	_splashes.make(_land)
	root.add_child(_splashes)
	_splashes.jumped_in.connect(func(_at: Vector3, _deep: float, _strength: float) -> void: _plunges += 1)
	_faces_up()
	var sea := _sea()
	_look_at(Vector3(sea.x, DEEP, sea.y), 0.0, "in the sea")
	_along_the_edge(Vector3(sea.x, DEEP, sea.y))
	is_true(not _land.springs.is_empty(), "there's a hot spring")
	for spring in _land.springs: _look_at(Vector3(spring.x, spring.water + DEEP, spring.z), spring.water, "in a hot spring")
	_in_a_puddle()
	await _no_river_in_the_sea()
	# Nothing on land
	_count()
	_stay(Vector3(_land.spawn.x, _land.terrain_height(_land.spawn.x, _land.spawn.z), _land.spawn.z), 3)
	is_equal(_count(), 0, "rings on land")
	# All are gone after a while, and can begin anew
	for i in 300: _splashes.update(FRAME)
	is_true(not _splashes.rings.visible and _splashes.time == 0, "rings end")
	_splashes.free()

func _look_at(at: Vector3, top: float, where: String) -> void:
	_splashes.seen.clear()
	_count()
	_stay(at, 3)
	is_true(_count() >= 3, "standing still %s makes rings" % where)
	# A few steps, with the trail behind them only
	for i in 30: _be(at + Vector3(i * 0.03, 0, 0), 1.8, i / 10)
	is_true(_count() >= 2, "steps %s make rings" % where)
	var wake: Wake = _splashes.wakes.me
	is_near(wake.height, top + Splashes.SURFACE, "how high the trail is %s" % where, 0.001)
	is_true(wake.places.size() > 5, "there's a trail %s" % where)
	for place in wake.places: is_true(place.x <= at.x + 29 * 0.03 + 0.001, "the trail %s is behind" % where)
	# Up and down without leaving the water, and from far above it
	_stay(at, 0.1)
	_count()
	for i in 24: _be(at + Vector3.UP * 0.25 * sin(PI * i / 23.0), 0.0, 3)
	is_true(_count() >= 2, "jumping %s makes rings" % where)
	_plunges = 0
	for i in 20: _be(at + Vector3.UP * (1.2 - i * 0.06), 0.0, 3)
	for i in 5: _be(at, 0.0, 3)
	is_equal(_plunges, 1, "falls into the water %s" % where)
	# Put somewhere else at once: no trail from there to here
	_be(at + Vector3(0, 0, 3), 0.0, 3)
	is_true(not _splashes.wakes.has(&"me") or _splashes.wakes.me.places.size() <= 1, "nothing is dragged along %s" % where)

# At the edge of the sea, one goes to the side in small steps every few frames. That may not be seen in the trail.
func _along_the_edge(at: Vector3) -> void:
	const FORWARD := 0.035
	const STEP := 0.08
	const EVERY := 4
	# How far the sides may be from straight lines, in metres
	const STRAIGHT := 0.03
	for i in 80: _be(at + Vector3(i * FORWARD, 0, i / EVERY * STEP), 2.0, i / 10)
	var corners := PackedVector3Array()
	(_splashes.wakes.me as Wake).draw(corners, PackedFloat32Array(), PackedVector2Array(), 0.0)
	var way := Vector2(FORWARD * EVERY, STEP).normalized()
	# How far out the left side is all along the trail, but for its ends. It gets wider evenly, so the middle one of three is in between.
	var out := PackedFloat32Array()
	for i in range(0, corners.size(), 2): out.append(Vector2(corners[i].x, corners[i].z).cross(way))
	is_true(out.size() > 30, "there's a trail along the edge")
	var most := 0.0
	for i in range(6, out.size() - 14): most = maxf(most, absf(out[i + 1] - (out[i] + out[i + 2]) / 2))
	is_true(most < STRAIGHT, "the trail along the edge is even: %s" % most)
	for i in 300: _splashes.update(FRAME)

# Its rings stay in it, and there are none while it's dry
func _in_a_puddle() -> void:
	var puddles := Puddles.new()
	var one := Puddles.Puddle.new()
	one.x = _land.spawn.x
	one.z = _land.spawn.z
	one.size = 0.9
	one.longer = 1.4
	puddles.all.append(one)
	_splashes.puddles = puddles
	var at := Vector3(one.x, _land.terrain_height(one.x, one.z), one.z)
	for full: float in [0.0, 1.0]:
		puddles.level = full
		_splashes.seen.clear()
		_count()
		_stay(at, 3)
		is_equal(_count() >= 2, full > 0, "standing still in a puddle that's %d%% full" % (full * 100))
		for i in 12: _be(at + Vector3(i * 0.02, 0, 0), 1.0, i / 4)
		is_equal(_count() >= 2, full > 0, "steps in a puddle that's %d%% full" % (full * 100))
	# Nothing beyond its edge
	_stay(at + Vector3(0, 0, 2), 3)
	is_equal(_count(), 0, "rings next to a puddle")
	_splashes.puddles = null
	puddles.free()

func _be(at: Vector3, speed: float, steps: int) -> void:
	_splashes.follow({ &"me": { at = at, speed = speed, steps = steps, foot = at } }, FRAME)
	_splashes.update(FRAME)

func _stay(at: Vector3, seconds: float) -> void:
	for i in roundi(seconds / FRAME): _be(at, 0.0, 0)

# How many rings began since it was asked last
func _count() -> int:
	# They're counted anew once all are gone
	var began := _splashes.next_ring - (_began if _splashes.next_ring >= _began else 0)
	_began = _splashes.next_ring
	return began

# A spot with room to walk
func _sea() -> Vector2:
	for x in range(0, 300):
		if range(-1, 5).all(func(more: int) -> bool: return _land.terrain_height(x + more, 0) < DEEP): return Vector2(x, 0)
	return Vector2.INF

# Only the front of a shape is drawn, which was below once
func _faces_up() -> void:
	var places: PackedVector3Array = _splashes.rings.multimesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for i in places.size() - 2:
		var turns := (places[i + 1] - places[i]).cross(places[i + 2] - places[i]).y
		# Every other one of a strip is the other way around, and clockwise is the front
		is_true((turns if i % 2 else -turns) > 0, "a ring faces up")

# Between any two spots of the picture that tells where the river is, its middle is only where it really is
func _no_river_in_the_sea() -> void:
	const FLOWS := 4.0
	var sea := Sea.new()
	var image := (await sea._river(_land, Pause.new(INF))).get_image()
	var wrong := 0
	for y in image.get_height(): for x in image.get_width() - 1:
		var far := image.get_pixel(x, y).b
		var next := image.get_pixel(x + 1, y).b
		if minf(far, next) > FLOWS + 1.0 and image.get_pixel(x, y).g * image.get_pixel(x + 1, y).g < 0.0 and lerpf(far, next, 0.5) < FLOWS: wrong += 1
	is_equal(wrong, 0, "spots far from the river where the sea would flow")
	sea.free()
