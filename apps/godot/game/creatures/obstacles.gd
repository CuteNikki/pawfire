class_name Obstacles
extends RefCounted
# Everything on an island that animals can't fly or walk through, for finding ways around it: trees, bushes, rocks, tents, signs,
# lanterns, docks, hot springs, and what stands there at any holiday, all year, so that their ways are the same in every season.
# `Outlines` has how far each of them reaches at every height, from the shapes that are drawn.
#
#   var obstacles := Obstacles.new(land)
#   await obstacles.gather(extras, nature.growing.bushes(), pause)
#   obstacles.is_open(spot, margin)            # whether nothing is within so many metres of a spot
#   obstacles.is_way_open(from, to, margin, 0.1)   # the same for all of a straight way, which has so much room at its ends
#   obstacles.out_of(spot, margin)             # how to get out of what is there, or no way at all

# How wide the squares are that they are sorted into, in metres
const SQUARE := 4.0
# How close together the spots on a way are looked at, next to something, and for the ground, in metres
const STEP := 0.15
const GROUND_STEP := 0.3
# How far above the ground and the water anything has to fly, at its ends and by how much more by each metre from there, up to so much
const ABOVE := 0.08
const ABOVE_GROWS := 0.4
const ABOVE_MOST := 0.4
# By how much more room there is by each metre from the ends of a way
const ROOM_GROWS := 0.4
# What counts as no way at all, in square metres
const TINY := 0.0001
# How much numbers with fewer digits may be off at most, in metres
const ROUNDS := 0.001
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
	# The part of the way last asked about where it's close, as shares of that, and which question that was
	var begins: float
	var ends: float
	var asked := 0

	# How many metres a spot would have to go to the side to be `margin` metres from it, or 0 or less if it is that already
	func depth(spot: Vector3, margin: float) -> float:
		var dx := spot.x - x
		var dz := spot.z - z
		var far := dx * dx + dz * dz
		if far >= (reach + margin) * (reach + margin): return 0
		var up := spot.y - y
		if up < low - margin or up > high + margin: return 0
		if levels.is_empty(): return reach + margin - sqrt(far)
		# Out of the levels as high as the spot, and `margin` metres below and above it, those to the two sides that are the closest
		var side := fposmod((atan2(dx, dz) - rotation) / TAU, 1) * Outlines.WAYS
		var way := int(side)
		var next := (way + (1 if side - way > 0.5 else Outlines.WAYS - 1)) % Outlines.WAYS
		way %= Outlines.WAYS
		var by_height := Outlines.LEVELS / (high - low)
		var most := -1.0
		var last := -1
		for height: float in [up - margin, up, up + margin]:
			var level := mini(int((clampf(height, low, high) - low) * by_height), Outlines.LEVELS - 1) * Outlines.WAYS
			if level == last: continue
			last = level
			most = maxf(most, maxf(levels[level + way], levels[level + next]))
		return most * scale + margin - sqrt(far) if most >= 0 else 0.0

static var outlines: Outlines

var land: Land
var bodies: Array[Thing] = []
# Those in each square, row by row, which are so many in a row, half of them on each side of the middle. What is further out is in the
# last ones.
var _squares: Array[Array] = []
# Where the middle of each of those is, and how far it reaches, as x, y and z: most of them are too far away, and that's quicker to see here
var _circles: Array[PackedVector3Array] = []
var _side := 0
var _questions := 0

func _init(its_land: Land) -> void:
	land = its_land
	_side = ceili(land.half / SQUARE) * 2
	_squares.resize(_side * _side)
	_circles.resize(_side * _side)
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
	for column in range(_square(body.x - body.reach), _square(body.x + body.reach) + 1):
		for row in range(_square(body.z - body.reach), _square(body.z + body.reach) + 1):
			_squares[row * _side + column].append(body)
			_circles[row * _side + column].append(Vector3(body.x, body.z, body.reach))

func _square(at: float) -> int: return clampi(floori(at / SQUARE) + _side / 2, 0, _side - 1)

# Those a straight way comes past, within `margin` metres on the ground, the first one first. Each of them knows on which part of the way
# that is.
func along(from: Vector3, to: Vector3, margin: float) -> Array[Thing]:
	var found: Array[Thing] = []
	_questions += 1
	var x := from.x
	var z := from.z
	var dx := to.x - x
	var dz := to.z - z
	var long := maxf(dx * dx + dz * dz, TINY)
	# How far something is to the side of the way, which is a little more than that with fewer digits
	var side := Vector3(dz, -dx, 0) / sqrt(long)
	var aside := side.x * x + side.y * z
	var within := margin + ROUNDS
	var first := _square(minf(x, to.x) - margin)
	var last := _square(maxf(x, to.x) + margin)
	for column in range(first, last + 1):
		# Only the rows it comes past in this column
		var start := z
		var end := to.z
		if first != last and absf(dx) > TINY:
			var left := (column - _side / 2) * SQUARE - margin
			start = z + dz * (clampf((left - x) / dx, 0, 1) if column > 0 else float(dx < 0))
			end = z + dz * (clampf((left + SQUARE + margin * 2 - x) / dx, 0, 1) if column < _side - 1 else float(dx > 0))
		for row in range(_square(minf(start, end) - margin), _square(maxf(start, end) + margin) + 1):
			var circles := _circles[row * _side + column]
			for i in circles.size():
				var circle := circles[i]
				if absf(circle.dot(side) - aside) > circle.z + within: continue
				var body: Thing = _squares[row * _side + column][i]
				if body.asked == _questions: continue
				body.asked = _questions
				var away_x := body.x - x
				var away_z := body.z - z
				var middle := (away_x * dx + away_z * dz) / long
				var reach := body.reach + margin
				var rest := reach * reach - (away_x - dx * middle) ** 2 - (away_z - dz * middle) ** 2
				if rest <= 0: continue
				var half := sqrt(rest / long)
				if middle + half < 0 or middle - half > 1: continue
				body.begins = clampf(middle - half, 0, 1)
				body.ends = clampf(middle + half, 0, 1)
				var place := found.size()
				while place > 0 and found[place - 1].begins > body.begins: place -= 1
				found.insert(place, body)
	return found

static func _is_out_of(circle: Vector3, spot: Vector3, margin: float) -> bool: return absf(circle.x - spot.x) > circle.z + margin or absf(circle.y - spot.z) > circle.z + margin

func is_open(spot: Vector3, margin: float, but: Prop = null) -> bool:
	for column in range(_square(spot.x - margin), _square(spot.x + margin) + 1):
		for row in range(_square(spot.z - margin), _square(spot.z + margin) + 1):
			var circles := _circles[row * _side + column]
			for i in circles.size():
				if _is_out_of(circles[i], spot, margin): continue
				var body: Thing = _squares[row * _side + column][i]
				if body.depth(spot, margin) > 0 and (not but or body.prop != but): return false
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

func is_way_open(from: Vector3, to: Vector3, margin: float, at_ends: float) -> bool:
	var long := from.distance_to(to)
	if long < STEP: return is_open(to, at_ends)
	# The ground first, as that's quicker, and in the way more often
	var parts := ceili(long / GROUND_STEP)
	if not land.is_way_above(from, to, parts, ABOVE, long * ABOVE_GROWS, ABOVE_MOST): return false
	if comes_by_planks(from, to, margin):
		for i in range(1, parts + 1):
			var share := i / float(parts)
			var spot := from.lerp(to, share)
			if land.is_by_planks(spot.x, spot.z) and is_in_planks(spot, _room_at(share, long, margin, at_ends)): return false
	var steps := ceili(long / STEP)
	for body in along(from, to, margin):
		for i in range(floori(body.begins * steps), ceili(body.ends * steps) + 1):
			var share := i / float(steps)
			if body.depth(from.lerp(to, share), _room_at(share, long, margin, at_ends)) > 0: return false
	return true

# Whether some of a straight way may be within `margin` metres of a dock or a bridge
func comes_by_planks(from: Vector3, to: Vector3, margin: float) -> bool:
	for deck in land.decks:
		var on := (from.x - deck.x) * deck.ahead + (from.z - deck.z) * deck.aside
		var on_to := (to.x - deck.x) * deck.ahead + (to.z - deck.z) * deck.aside
		if maxf(on, on_to) < -margin or minf(on, on_to) > deck.length + margin: continue
		var across := (from.x - deck.x) * deck.aside - (from.z - deck.z) * deck.ahead
		var across_to := (to.x - deck.x) * deck.aside - (to.z - deck.z) * deck.ahead
		var reach := deck.half + POSTS_ASIDE + margin
		if maxf(across, across_to) >= -reach and minf(across, across_to) <= reach: return true
	return false

static func _room_at(share: float, long: float, margin: float, at_ends: float) -> float: return minf(margin, at_ends + minf(share, 1 - share) * long * ROOM_GROWS)

# The shortest way to get `margin` metres away from what a spot is in, to the side or up, or no way if it's in nothing
func out_of(spot: Vector3, margin: float) -> Vector3:
	for column in range(_square(spot.x - margin), _square(spot.x + margin) + 1):
		for row in range(_square(spot.z - margin), _square(spot.z + margin) + 1):
			var circles := _circles[row * _side + column]
			for i in circles.size():
				if _is_out_of(circles[i], spot, margin): continue
				var body: Thing = _squares[row * _side + column][i]
				var depth := body.depth(spot, margin)
				if depth <= 0: continue
				var up := body.y + body.high + margin - spot.y
				if up < depth: return Vector3(0, up, 0)
				var away := Vector2(spot.x - body.x, spot.z - body.z)
				away = away.normalized() if away.length_squared() > TINY else Vector2.RIGHT
				return Vector3(away.x, 0, away.y) * depth
	return Vector3.ZERO
