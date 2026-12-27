class_name Obstacles
extends RefCounted
# Everything on an island that animals can't fly or walk through, for finding ways around it: trees, bushes, rocks, tents, signs,
# lanterns, docks, hot springs, and what stands there at any holiday, all year, so that their ways are the same in every season.
# `Outlines` has how far each of them reaches at every height, from the shapes that are drawn.
#
#   var obstacles := Obstacles.new(land)
#   await obstacles.gather(extras, nature.growing.bushes(), pause)
#   obstacles.is_open(spot, margin)            # whether nothing is within so many metres of a spot
#   obstacles.is_way_open(from, to, margin)    # the same for all of a straight way. Closer to its ends it may be narrower.
#   obstacles.out_of(spot, margin)             # how to get out of what is there, or no way at all

# How wide the squares are that they are sorted into, in metres
const SQUARE := 4.0
# How close together the spots on a way are looked at, next to something, and for the ground, in metres
const STEP := 0.15
const GROUND_STEP := 0.6
# How far above the ground and the water anything has to fly, at its ends and by how much more by each metre from there, up to so much
const ABOVE := 0.08
const ABOVE_GROWS := 0.25
const ABOVE_MOST := 0.3
# At the ends of a way there's this much room at least, and more by each metre from there
const ROOM_AT_ENDS := 0.05
const ROOM_GROWS := 0.4
# The strings of lights around the camp: how high they hang, and how far out from what holds them, in metres
const WIRES := Vector2(2.9, 4.8)
const WIRES_REACH := 0.4
# What isn't one of the shapes: rails and posts belong to docks and bridges
const IGNORED: Array[StringName] = [&"rail", &"post"]
const NUMBERED: Array[StringName] = [&"rock", &"shelter"]
# How far next to a dock its posts reach, and how high above its planks, in metres
const POSTS_ASIDE := 0.25
const POSTS_ABOVE := 0.45

class Thing:
	extends RefCounted
	# What it is, and the prop, for those that are one
	var kind: StringName
	var prop: Prop
	var x: float
	var y: float
	var z: float
	var rotation: float
	var scale: float
	# How far around its middle it reaches, and from where to where, in metres
	var reach: float
	var low: float
	var high: float
	var levels: PackedFloat32Array

	# How far it reaches at a height, to the side where a spot is that is so far from its middle. Below 0 for nothing.
	func reach_at(up: float, dx: float, dz: float) -> float:
		if up < low or up > high: return -1
		if levels.is_empty(): return reach
		var level := mini(int((up - low) / (high - low) * Outlines.LEVELS), Outlines.LEVELS - 1) * Outlines.WAYS
		var side := fposmod((atan2(dx, dz) - rotation) / TAU, 1) * Outlines.WAYS
		var way := int(side)
		var next := (way + (1 if side - way > 0.5 else Outlines.WAYS - 1)) % Outlines.WAYS
		return maxf(levels[level + way % Outlines.WAYS], levels[level + next]) * scale

	# How many metres a spot would have to go to the side to be `margin` metres from it, or 0 or less if it is that already
	func depth(spot: Vector3, margin: float) -> float:
		var dx := spot.x - x
		var dz := spot.z - z
		var far := dx * dx + dz * dz
		if far >= (reach + margin) * (reach + margin): return 0
		var up := spot.y - y
		if up < low - margin or up > high + margin: return 0
		var most := maxf(reach_at(clampf(up, low, high), dx, dz), maxf(reach_at(clampf(up - margin, low, high), dx, dz), reach_at(clampf(up + margin, low, high), dx, dz)))
		return most + margin - sqrt(far) if most >= 0 else 0.0

static var outlines: Outlines

var land: Land
var bodies: Array[Thing] = []
var _squares: Dictionary[Vector2i, Array] = {}

func _init(its_land: Land) -> void:
	land = its_land
	if not outlines: outlines = load("res://made/creatures/outlines.res")

func gather(extras: Extras, bushes: Array[Prop], pause: Pause) -> void:
	for prop: Prop in land.props + bushes:
		_add_prop(prop)
		if pause.is_due(): await pause.over()
	var known: Array[Prop] = []
	if extras:
		for season: StringName in Decorations.FESTIVITIES:
			for prop in extras.in_season(season):
				# The other foot of an arch is there already
				if prop.shape > 0 or known.has(prop): continue
				known.append(prop)
				_add_prop(prop)
		if pause.is_due(): await pause.over()
	if land.winter: _add_wires()
	for spring in land.springs: _add_water(spring)

func _add_prop(prop: Prop) -> void:
	if IGNORED.has(prop.kind): return
	var body := _add(StringName("%s%d" % [prop.kind, prop.shape]) if NUMBERED.has(prop.kind) else prop.kind, Vector3(prop.x, prop.y, prop.z), prop.rotation, prop.scale)
	body.prop = prop

func _add(kind: StringName, at: Vector3, rotation: float, scale: float) -> Thing:
	var size := outlines.sizes[kind]
	var body := Thing.new()
	body.kind = kind
	body.x = at.x
	body.y = at.y
	body.z = at.z
	body.rotation = rotation
	body.scale = scale
	body.low = size.x * scale
	body.high = size.y * scale
	body.reach = size.z * scale
	body.levels = outlines.reaches[kind]
	_keep(body)
	return body

func _add_wires() -> void:
	var body := Thing.new()
	body.kind = &"wires"
	body.y = land.terrain_height(0, 0)
	body.low = WIRES.x
	body.high = WIRES.y
	for spot: Point in land.winter.canes + [land.winter.tree]: body.reach = maxf(body.reach, sqrt(spot.x * spot.x + spot.z * spot.z) + WIRES_REACH)
	_keep(body)

# Nobody lands on the ground under the water of a hot spring
func _add_water(spring: Spring) -> void:
	var body := Thing.new()
	body.kind = &"spring"
	body.x = spring.x
	body.y = spring.water
	body.z = spring.z
	body.low = -spring.water
	body.reach = Spot.SPRING.radius
	_keep(body)

func _keep(body: Thing) -> void:
	bodies.append(body)
	for i in range(floori((body.x - body.reach) / SQUARE), floori((body.x + body.reach) / SQUARE) + 1):
		for k in range(floori((body.z - body.reach) / SQUARE), floori((body.z + body.reach) / SQUARE) + 1):
			var key := Vector2i(i, k)
			if not _squares.has(key): _squares[key] = []
			_squares[key].append(body)

# Those whose square a spot is in, or that are close to it: `margin` may be up to a square
func _near(x: float, z: float, margin: float) -> Array:
	var from := Vector2i(floori((x - margin) / SQUARE), floori((z - margin) / SQUARE))
	var to := Vector2i(floori((x + margin) / SQUARE), floori((z + margin) / SQUARE))
	if from == to: return _squares.get(from, NONE)
	var found := []
	for i in range(from.x, to.x + 1): for k in range(from.y, to.y + 1): for body: Thing in _squares.get(Vector2i(i, k), NONE): if not found.has(body): found.append(body)
	return found
const NONE := []

# Those a straight way comes past, within `margin` metres on the ground
func along(from: Vector3, to: Vector3, margin: float) -> Array[Thing]:
	var found: Array[Thing] = []
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	var steps := ceili(a.distance_to(b) / SQUARE * 2) + 1
	for i in steps + 1:
		var spot := a.lerp(b, i / float(steps))
		for body: Thing in _near(spot.x, spot.y, margin):
			if found.has(body): continue
			var middle := Vector2(body.x, body.z)
			if Geometry2D.get_closest_point_to_segment(middle, a, b).distance_to(middle) < body.reach + margin: found.append(body)
	return found

func is_open(spot: Vector3, margin: float, but: Prop = null) -> bool:
	for body: Thing in _near(spot.x, spot.z, margin): if body.depth(spot, margin) > 0 and (not but or body.prop != but): return false
	return not is_in_planks(spot, margin)

# Whether a spot is in the planks of a dock or a bridge, or in its posts or rails, or within `margin` metres
func is_in_planks(spot: Vector3, margin: float) -> bool:
	for deck in land.decks:
		var dx := spot.x - deck.x
		var dz := spot.z - deck.z
		var on := dx * deck.ahead + dz * deck.aside
		if on < -margin or on > deck.length + margin: continue
		var across := absf(dx * deck.aside - dz * deck.ahead)
		if across > deck.half + POSTS_ASIDE + margin: continue
		var top := deck.top + deck.arch_at(clampf(on, 0, deck.length))
		if across > deck.half - POSTS_ASIDE - margin:
			if spot.y < top + (Deck.BRIDGE.rail as float if deck.kind == &"bridge" else POSTS_ABOVE) + margin: return true
		elif spot.y < top + margin and spot.y > top - Deck.BEAMS - margin: return true
	return false

func is_way_open(from: Vector3, to: Vector3, margin: float) -> bool:
	var long := from.distance_to(to)
	if long < STEP: return is_open(to, ROOM_AT_ENDS)
	for body in along(from, to, margin):
		var steps := ceili(long / STEP)
		var a := Vector2(from.x - body.x, from.z - body.z)
		var way := Vector2(to.x - from.x, to.z - from.z)
		# Only where it's close enough
		var part := Vector2(0, 1)
		if way.length_squared() > 0.0001:
			var middle := -a.dot(way) / way.length_squared()
			var half := sqrt(maxf(0, (body.reach + margin) ** 2 - (a + way * middle).length_squared()) / way.length_squared())
			part = Vector2(clampf(middle - half, 0, 1), clampf(middle + half, 0, 1))
		for i in range(floori(part.x * steps), ceili(part.y * steps) + 1):
			var share := i / float(steps)
			if body.depth(from.lerp(to, share), _room_at(share, long, margin)) > 0: return false
	var parts := ceili(long / GROUND_STEP)
	for i in range(1, parts + 1):
		var share := i / float(parts)
		var spot := from.lerp(to, share)
		if i < parts and spot.y < maxf(0, land.terrain_height(spot.x, spot.z)) + minf(ABOVE_MOST, ABOVE + minf(share, 1 - share) * long * ABOVE_GROWS): return false
		if land.is_by_planks(spot.x, spot.z) and is_in_planks(spot, _room_at(share, long, margin)): return false
	return true

static func _room_at(share: float, long: float, margin: float) -> float: return minf(margin, ROOM_AT_ENDS + minf(share, 1 - share) * long * ROOM_GROWS)

# The shortest way to get `margin` metres away from what a spot is in, to the side or up, or no way if it's in nothing
func out_of(spot: Vector3, margin: float) -> Vector3:
	for body: Thing in _near(spot.x, spot.z, margin):
		var depth := body.depth(spot, margin)
		if depth <= 0: continue
		var up := body.y + body.high + margin - spot.y
		if up < depth: return Vector3(0, up, 0)
		var away := Vector2(spot.x - body.x, spot.z - body.z)
		away = away.normalized() if away.length_squared() > 0.0001 else Vector2.RIGHT
		return Vector3(away.x, 0, away.y) * depth
	return Vector3.ZERO
