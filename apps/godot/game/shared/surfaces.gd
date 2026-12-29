class_name Surfaces
extends RefCounted
## What players can stand on, what's in their way, and what's above their heads.
##
## Spots are given as numbers where every digit counts, and as a Vector3 where they don't. Whatever isn't there is INF above
## someone, and -INF below them.

## How much of a player has to fit under the cloth, or under planks.
const PLAYER_HEIGHT := 1.15
## The highest step players walk up without jumping.
const STEP_HEIGHT := 0.45
## Below this, players are only as wide as their feet, and above it as their head, in metres.
const HEAD_FROM := 0.55
const FEET_RADIUS := 0.14

## The log's roundness and half its length, and how high its middle lies.
const LOG_RADIUS := 0.28
const LOG_HALF := 0.95
const LOG_MIDDLE := 0.24
## Half the tent's width, its height and half its depth, and how high the sheet lies on the ground in it. Its cloth lies a
## little above that.
const TENT_HALF := 1.7
const TENT_HEIGHT := 2.3
const TENT_DEPTH := 1.75
const TENT_FLOOR := 0.03
const CLOTH := 0.045
## The bed in it: half its width, where it starts and ends, and its height.
const BED_HALF := 0.56
const BED_BACK := -1.55
const BED_FRONT := 0.6
const BED_HEIGHT := 0.2
## How far from its middle players get inside a tent, before their head touches the cloth.
const ROOM := 0.66
const FIRE_RADIUS := 0.95
const FIRE_HEIGHT := 0.45
## This much above the flames is still hot.
const HEAT := 0.2
## Nobody gets over a trunk, or jumps this high, in metres.
const TREE_HEIGHT := 9.0
const NO_JUMPING := 2.0
## Half the width of a table, and how far its benches reach. One block, as nobody fits in between.
const TABLE_HALF := 0.46
const TABLE_BENCH := 0.86
## The highest anything to stand on gets above the ground: the tip of the round shelter's roof.
const HIGHEST_TOP := 3.5 + 0.43
## What is this close to nothing is pushed out as if it was this far, in metres.
const TINY := 0.001

## In how many heights and ways around a rock is measured, and how close together the spots are where that's done.
const LEVELS := 24
const WAYS := 40
const ROCK_REACH := 1.1
const ROCK_STEP := 0.04
## The part of a rock's height below which its sides are too steep to stand on.
const STEEP := 0.35

## Everything is round and too high to get on top of unless it has a form of its own.
enum Form { ROUND, LOG, TENT, SHELTER, CAMPFIRE, TABLE, RAIL, OLD_TREE, WRECK, ROCK }
const FORMS := {
	&'log': Form.LOG, &'tent': Form.TENT, &'shelter': Form.SHELTER, &'campfire': Form.CAMPFIRE, &'table': Form.TABLE,
	&'rail': Form.RAIL, &'oldTree': Form.OLD_TREE, &'wreck': Form.WRECK, &'rock': Form.ROCK,
}

static var _wreck_lean := tan(Spot.WRECK.tilt)
## Of each kind of rock: its height, how far out it can be stood on, and how far from its middle it still reaches each
## height, all around it.
static var _rock_heights := PackedFloat64Array()
static var _rock_edges := PackedFloat64Array()
static var _rock_levels: Array[PackedFloat32Array] = _measure_rocks()

## What `ground_at` found last: null for the ground itself.
static var under: Prop
## How deep someone is in something, and the way out of it, from the last `_push_from`.
static var _depth: float
static var _out_x: float
static var _out_z: float


static func _measure_rocks() -> Array[PackedFloat32Array]:
	var all: Array[PackedFloat32Array] = []
	for kind in RockShapes.COUNT:
		var spots := PackedFloat64Array()
		var highest := 0.0
		var x := -ROCK_REACH
		while x <= ROCK_REACH:
			var z := -ROCK_REACH
			while z <= ROCK_REACH:
				var y := RockShapes.height_at(kind, x, z)
				if y > -INF:
					spots.append_array([x, z, y])
					highest = maxf(highest, y)
				z += ROCK_STEP
			x += ROCK_STEP
		var levels := PackedFloat32Array()
		levels.resize(LEVELS * WAYS)
		for k in range(0, spots.size(), 3):
			var away := sqrt(spots[k] * spots[k] + spots[k + 1] * spots[k + 1])
			var i := _level_of(spots[k + 2] / highest) * WAYS + _way_of(spots[k], spots[k + 1])
			levels[i] = maxf(levels[i], away)
		# What reaches a height reaches everything below it as well
		for i in range(levels.size() - WAYS - 1, -1, -1): levels[i] = maxf(levels[i], levels[i + WAYS])
		var edge := 0.0
		for way in WAYS: edge = maxf(edge, levels[_level_of(STEEP) * WAYS + way])
		_rock_heights.append(highest)
		_rock_edges.append(edge)
		all.append(levels)
	return all


static func _level_of(part: float) -> int:
	return clampi(floori(part * LEVELS), 0, LEVELS - 1)


static func _way_of(x: float, z: float) -> int:
	return floori((atan2(z, x) / TAU + 1) * WAYS) % WAYS


static func _look_at(prop: Prop) -> void:
	prop.ahead = sin(prop.rotation)
	prop.aside = cos(prop.rotation)
	var far := 0.0
	var form: int = FORMS.get(prop.kind, Form.ROUND)
	match form:
		Form.LOG:
			far = 1.0
			prop.high = LOG_MIDDLE + LOG_RADIUS
		Form.TENT:
			far = 2.5
			prop.high = TENT_HEIGHT + CLOTH
		Form.SHELTER:
			var kind := Shelters.KINDS[prop.shape]
			far = Exact.hypot(
				maxf(kind.roof.half, kind.step.get('half', 0.0)), maxf(kind.roof.depth, kind.step.get('depth', 0.0))
			)
			prop.high = Shelters.top_at(prop.shape, 0, 0)
		Form.CAMPFIRE:
			far = FIRE_RADIUS
			prop.high = FIRE_HEIGHT
		Form.TABLE:
			far = Exact.hypot(TABLE_HALF, TABLE_BENCH)
			prop.high = NO_JUMPING
		Form.RAIL:
			far = Deck.BRIDGE.length / 2 + 0.1
			prop.high = Deck.BRIDGE.arch + Deck.BRIDGE.rail
		Form.OLD_TREE:
			far = Spot.OLD_TREE.bench.to
			prop.high = TREE_HEIGHT
		Form.WRECK:
			far = Spot.WRECK.half
			prop.high = _wreck_deck(Spot.WRECK.wide)
		Form.ROCK:
			far = 1.6
			prop.high = _rock_heights[prop.shape]
	prop.reach = far * prop.scale
	prop.form = form


## Its deck leans to one side.
static func _wreck_deck(x: float) -> float:
	return Spot.WRECK.deck + x * _wreck_lean


## How high the planks of a bridge are where its rail is.
static func _bridge_at(x: float) -> float:
	return Deck.arch_over(Deck.BRIDGE.length, Deck.BRIDGE.arch, x + Deck.BRIDGE.length / 2)


## How high a prop's top is at a spot, or -INF if there's nothing of it to stand on.
static func top_of(prop: Prop, x: float, z: float) -> float:
	if prop.form < 0: _look_at(prop)
	if prop.form == Form.ROUND: return -INF
	var dx := x - prop.x
	var dz := z - prop.z
	if dx * dx + dz * dz > prop.reach * prop.reach: return -INF
	dx /= prop.scale
	dz /= prop.scale
	return prop.y + _top(prop, dx * prop.aside - dz * prop.ahead, dx * prop.ahead + dz * prop.aside) * prop.scale


## The same as it sees itself: from its middle, before it was turned and scaled.
static func _top(prop: Prop, x: float, z: float) -> float:
	match prop.form:
		Form.ROCK:
			var edge := _rock_edges[prop.shape]
			return -INF if x * x + z * z > edge * edge else RockShapes.height_at(prop.shape, x, z)
		Form.LOG:
			if absf(x) > LOG_HALF or absf(z) > LOG_RADIUS: return -INF
			return LOG_MIDDLE + sqrt(LOG_RADIUS * LOG_RADIUS - z * z)
		Form.TENT:
			if absf(x) > TENT_HALF or absf(z) > TENT_DEPTH: return -INF
			return TENT_HEIGHT * (1 - absf(x) / TENT_HALF) + CLOTH
		Form.SHELTER:
			return -INF if Shelters.roof_over(prop.shape, x, z) == INF else Shelters.top_at(prop.shape, x, z)
		Form.CAMPFIRE:
			return -INF if x * x + z * z > FIRE_RADIUS * FIRE_RADIUS else FIRE_HEIGHT
		Form.RAIL:
			if absf(x) > Deck.BRIDGE.length / 2 or absf(z) > Deck.BRIDGE.thick: return -INF
			return _bridge_at(x) + Deck.BRIDGE.rail
		Form.OLD_TREE:
			var away := sqrt(x * x + z * z)
			var bench: Dictionary = Spot.OLD_TREE.bench
			return -INF if away < bench.from or away > bench.to else bench.height
		Form.WRECK:
			if absf(z) > Spot.WRECK.half or absf(x) > Spot.wreck_width(z / Spot.WRECK.half): return -INF
			return _wreck_deck(x)
	return -INF


## How high its underside is there, which is as high as its top for most of them, or -INF.
static func underside_of(prop: Prop, x: float, z: float) -> float:
	var top := top_of(prop, x, z)
	if top == -INF or prop.form != Form.SHELTER: return top
	var dx := (x - prop.x) / prop.scale
	var dz := (z - prop.z) / prop.scale
	var under_it := Shelters.roof_over(prop.shape, dx * prop.aside - dz * prop.ahead, dx * prop.ahead + dz * prop.aside)
	return prop.y + under_it * prop.scale


## How high what lies inside a prop is at a spot, below its top, or -INF for nothing.
static func _floor_of(prop: Prop, x: float, z: float) -> float:
	if prop.form != Form.TENT and prop.form != Form.SHELTER: return -INF
	var dx := (x - prop.x) / prop.scale
	var dz := (z - prop.z) / prop.scale
	var across := dx * prop.aside - dz * prop.ahead
	var along := dx * prop.ahead + dz * prop.aside
	var height: float
	if prop.form == Form.SHELTER: height = Shelters.floor_below(prop.shape, across, along)
	else: height = BED_HEIGHT if absf(across) < BED_HALF and along > BED_BACK and along < BED_FRONT else TENT_FLOOR
	return prop.y + height * prop.scale


## How high what carries a player with their feet at `y` is: the ground, or a prop that isn't more than `step` above them,
## which `under` is after that.
static func ground_at(land: Land, x: float, z: float, y: float, step: float) -> float:
	var height := land.floor_height(x, z, y + STEP_HEIGHT)
	under = null
	for prop in land.near(x, z):
		if prop.form == Form.ROUND: continue
		var top := top_of(prop, x, z)
		if top == -INF: continue
		# On top of it, also for those who got into its side, or on what lies below it
		if top > y + step and y < underside_of(prop, x, z):
			top = _floor_of(prop, x, z)
			if top > y + step: continue
		if top > height:
			height = top
			under = prop
	return height


## The same with the prop, and `things` that stand there besides the usual.
static func surface_at(land: Land, x: float, z: float, y: float, step: float, things: Array[Prop] = []) -> Surface:
	var surface := Surface.new(ground_at(land, x, z, y, step), under)
	for prop in things:
		var top := top_of(prop, x, z)
		if top > y + step: top = _floor_of(prop, x, z)
		if top <= y + step and top > surface.height:
			surface.height = top
			surface.prop = prop
	return surface


## Whether someone is in the campfire, or so close above it that they feel it.
static func is_in_fire(land: Land, at: Vector3) -> bool:
	var fire := land.fire_near(at.x, at.z)
	return Exact.hypot(at.x - fire.x, at.z - fire.z) < FIRE_RADIUS \
		and at.y < land.terrain_height(fire.x, fire.z) + FIRE_HEIGHT + HEAT


## The tent a player with their feet at `y` is in, or null.
static func tent_around(land: Land, x: float, z: float, y: float) -> Prop:
	for prop in land.near(x, z):
		if prop.kind != &'tent': continue
		if y >= top_of(prop, x, z) - PLAYER_HEIGHT / 2: continue
		if absf(((x - prop.x) * prop.aside - (z - prop.z) * prop.ahead) / prop.scale) < ROOM + 0.1: return prop
	return null


## The roof a player with their feet at `y` is under, or null.
static func shelter_around(land: Land, x: float, z: float, y: float) -> Prop:
	for prop in land.near(x, z):
		if prop.kind == &'shelter' and y < underside_of(prop, x, z) - PLAYER_HEIGHT / 2: return prop
	return null


## Whether a spot on the ground is in a tent, or within `margin` metres of one.
static func is_under_tent(land: Land, x: float, z: float, margin := 0.0) -> bool:
	for prop in land.near(x, z): if prop.kind == &'tent' and _is_below(prop, x, z, margin): return true
	return false


## Whether a spot on the ground is in a tent or has another roof above it, or is within `margin` metres of that.
static func is_under_roof(land: Land, x: float, z: float, margin := 0.0) -> bool:
	for prop in land.near(x, z):
		if (prop.kind == &'tent' or prop.kind == &'shelter') and _is_below(prop, x, z, margin): return true
	return false


static func _is_below(prop: Prop, x: float, z: float, margin: float) -> bool:
	if prop.form < 0: _look_at(prop)
	var dx := (x - prop.x) / prop.scale
	var dz := (z - prop.z) / prop.scale
	var across := dx * prop.aside - dz * prop.ahead
	var along := dx * prop.ahead + dz * prop.aside
	if prop.form == Form.SHELTER: return Shelters.roof_over(prop.shape, across, along, margin) < INF
	return absf(across) < TENT_HALF + margin and absf(along) < TENT_DEPTH + margin


## Whether someone has a tent or another roof above them, instead of being on top of it.
static func has_roof_above(land: Land, at: Vector3) -> bool:
	var is_below := false
	for prop in land.near(at.x, at.z):
		if (prop.kind == &'tent' or prop.kind == &'shelter') and at.y < top_of(prop, at.x, at.z) - CLOTH * 2:
			is_below = true
			break
	return is_below and is_under_roof(land, at.x, at.z)


## What kind of roof someone has above them, for `has_roof_above`: 'tent', 'shelter' or nothing.
static func roof_above(land: Land, at: Vector3) -> StringName:
	if not has_roof_above(land, at): return &''
	return &'tent' if is_under_tent(land, at.x, at.z) else &'shelter'


## The highest a player at a spot can get their feet, because of what's above them, or INF.
static func ceiling_at(land: Land, x: float, z: float, y: float) -> float:
	if land.is_by_planks(x, z):
		for deck in land.decks:
			var top := deck.top_at(x, z)
			if y < top - STEP_HEIGHT: return top - Deck.BEAMS - PLAYER_HEIGHT
	var prop := tent_around(land, x, z, y)
	if not prop: prop = shelter_around(land, x, z, y)
	if not prop: return INF
	var dx := (x - prop.x) / prop.scale
	var dz := (z - prop.z) / prop.scale
	var across := dx * prop.aside - dz * prop.ahead
	var inside: float
	if prop.form == Form.TENT: inside = TENT_HEIGHT * (1 - absf(across) / TENT_HALF)
	else:
		inside = Shelters.roof_over(prop.shape, across, dx * prop.ahead + dz * prop.aside)
		if inside == INF: inside = Shelters.KINDS[prop.shape].roof.eaves
	return prop.y + (inside - PLAYER_HEIGHT) * prop.scale


## How high the planks are that someone is under, or within `margin` metres of being, or INF if there are none.
static func planks_over(land: Land, at: Vector3, margin: float) -> float:
	for deck in land.decks:
		var dx := at.x - deck.x
		var dz := at.z - deck.z
		var along := dx * deck.ahead + dz * deck.aside
		if along < -margin or along > deck.length + margin: continue
		if absf(dx * deck.aside - dz * deck.ahead) > deck.half + margin: continue
		var bottom := deck.top + deck.arch_at(along) - Deck.BEAMS
		if at.y < bottom: return bottom
	return INF


## Whether there's room for a player at `y`: on a dock or a bridge, up to a `step` below its planks, or all the way under it,
## `ducking` by so many metres where it's deep enough.
static func has_room(land: Land, x: float, z: float, y: float, step: float, ducking: float) -> bool:
	if not land.is_by_planks(x, z): return true
	for deck in land.decks:
		var top := deck.top_at(x, z)
		if top == -INF or y >= top - step: continue
		if maxf(land.terrain_height(x, z), y - ducking) + PLAYER_HEIGHT > top - Deck.BEAMS: return false
	return true


## How far a player of `radius` has to move to get out of a prop's side, with their feet at `y`. Null if they aren't in it, are
## over it, or can get onto it with a small `step`.
static func push_out(prop: Prop, x: float, z: float, y: float, radius: float, step: float) -> Point:
	var dx := x - prop.x
	var dz := z - prop.z
	if prop.form < 0: _look_at(prop)
	if prop.form == Form.ROUND:
		# A trunk or a post, too high to get on: a circle all the way up
		var wide := prop.radius + radius
		if dx > wide or dx < -wide or dz > wide or dz < -wide: return null
		var away := sqrt(dx * dx + dz * dz)
		if away >= wide: return null
		return Point.new(wide - away, 0) if away == 0 else Point.new(dx / away * (wide - away), dz / away * (wide - away))
	var far := prop.reach + radius
	if dx * dx + dz * dz > far * far: return null
	var scale := prop.scale
	var feet := (y - prop.y + step) / scale
	if feet >= prop.high: return null
	dx /= scale
	dz /= scale
	var across := dx * prop.aside - dz * prop.ahead
	var along := dx * prop.ahead + dz * prop.aside
	var top := prop.y + _top(prop, across, along) * scale if dx * dx + dz * dz <= prop.reach * prop.reach / (scale * scale) \
		else -INF
	if top > -INF and top <= y + step: return null

	var out: Point
	match prop.form:
		Form.TENT: out = _push_from_tent(across, along, feet, radius / scale)
		Form.RAIL: out = _push_from_rail(across, along, feet, radius / scale)
		Form.SHELTER:
			out = Shelters.push_out_of(prop.shape, across, along, feet, minf(radius / scale, FEET_RADIUS), radius / scale)
		_:
			_push_from(prop, across, along, feet, minf(radius, FEET_RADIUS))
			var depth := _depth
			var out_x := _out_x
			var out_z := _out_z
			_push_from(prop, across, along, feet + HEAD_FROM / scale, radius)
			if depth <= _depth:
				depth = _depth
				out_x = _out_x
				out_z = _out_z
			if depth <= 0: return null
			out = Point.new(out_x * depth / scale, out_z * depth / scale)
	if not out: return null
	return Point.new(
		(out.x * prop.aside + out.z * prop.ahead) * scale, (out.z * prop.aside - out.x * prop.ahead) * scale
	)


## How deep someone `wide` metres around is in a shape at a height, and the way out of it.
static func _push_from(prop: Prop, x: float, z: float, y: float, wide: float) -> void:
	_depth = 0
	if y >= prop.high: return
	# What it takes up at that height: a rectangle, or a circle if it has no sides
	var half_x := 0.0
	var half_z := 0.0
	var round_by := 0.0
	match prop.form:
		Form.ROCK:
			round_by = _rock_levels[prop.shape][_level_of(y / prop.high) * WAYS + _way_of(x, z)]
		Form.LOG:
			var above := maxf(0, y - LOG_MIDDLE)
			half_x = LOG_HALF
			half_z = sqrt(maxf(0, LOG_RADIUS * LOG_RADIUS - above * above))
		Form.CAMPFIRE: round_by = FIRE_RADIUS
		Form.TABLE:
			half_x = TABLE_HALF
			half_z = TABLE_BENCH
		Form.OLD_TREE:
			round_by = Spot.OLD_TREE.bench.to if y < Spot.OLD_TREE.bench.height else Spot.OLD_TREE.trunk
		Form.WRECK:
			half_x = Spot.wreck_width(clampf(z / Spot.WRECK.half, -1, 1))
			half_z = Spot.WRECK.half
	var over_x := absf(x) - half_x
	var over_z := absf(z) - half_z
	var sign_x := -1.0 if x < 0 else 1.0
	var sign_z := -1.0 if z < 0 else 1.0
	_out_x = maxf(0, over_x) * sign_x
	_out_z = maxf(0, over_z) * sign_z
	var distance := sqrt(_out_x * _out_x + _out_z * _out_z)
	if distance == 0:
		# Inside it: out through the nearest side
		distance = maxf(over_x, over_z)
		_out_x = sign_x if over_x > over_z else 0.0
		_out_z = 0.0 if over_x > over_z else sign_z
	else:
		_out_x /= distance
		_out_z /= distance
	_depth = (round_by - distance) * prop.scale + wide


static func _push_from_tent(x: float, z: float, y: float, radius: float) -> Point:
	var cloth := TENT_HALF * (1 - minf(1, maxf(0, y) / TENT_HEIGHT))
	var side := -1.0 if x < 0 else 1.0
	var beside := absf(x)
	var inwards := side * minf(0, ROOM - beside)
	if absf(z) > TENT_DEPTH:
		# In front of it or behind it
		var out_x := maxf(0, beside - cloth)
		var out_z := absf(z) - TENT_DEPTH
		var far := sqrt(out_x * out_x + out_z * out_z)
		if far >= radius or (z > 0 and beside <= ROOM): return null
		# Through the opening, if that's closer
		if z > 0 and beside - ROOM < radius - far: return Point.new(inwards, 0)
		var depth := (radius - far) / maxf(far, TINY)
		return Point.new(side * out_x * depth, signf(z) * maxf(out_z, TINY) * depth)
	if beside >= cloth + radius: return null
	# Out through the cloth for those who are outside, and back in for everyone else
	if beside > (ROOM + cloth + radius) / 2: return Point.new(side * (cloth + radius - beside), 0)
	var back := maxf(0, radius - TENT_DEPTH - z)
	return Point.new(inwards, back) if inwards or back else null


## The rail is thin, as high above the planks everywhere, and there's nothing below them.
static func _push_from_rail(x: float, z: float, y: float, radius: float) -> Point:
	var planks := _bridge_at(x)
	if y > planks + Deck.BRIDGE.rail or y + PLAYER_HEIGHT < planks: return null
	var beyond := maxf(0, absf(x) - Deck.BRIDGE.length / 2)
	var beside := absf(z)
	var wide := sqrt(maxf(0, radius * radius - beyond * beyond))
	if not wide or beside >= Deck.BRIDGE.thick + wide: return null
	return Point.new(0, (-1 if z < 0 else 1) * (Deck.BRIDGE.thick + wide - beside))


# --- For those who lie down or sit, which only the game itself has to know about

## Lying on a bench this far off its height, in metres, is lying on it.
const ON_BENCH := 0.1
## Where people lie on the bench of the old tree, from its middle, in metres.
const TREE_BENCH := 1.5


## The lowest branches of a pine: how far out they get, how high their tips are, and how much higher they are for each metre further in, up
## to so far in, in metres.
const BRANCHES := { reach = 2.05, tips = 0.9, up = 0.75, inwards = 0.8 }
## The boards of a sign, as wide as the longest name, and what a rack for floaties takes up, wherever that is wider than what keeps players out, in metres.
const BOARDS := { half = 0.98, thick = 0.15, above = 0.88 }
const RACK := { half = 0.72, back = -0.1, front = 0.28 }
## The ropes of a tent, from its ridge down to their pegs: how high they begin, how much lower and further out they are for each metre to the
## side, where that is, and how thick a rope is taken for, in metres. The cloth is a bit wider than what keeps players out as well.
const ROPES := { high = 2.3, falls = 1.467, from = 1.79, out = 0.707, half = 1.55, thick = 0.12 }
const WIDER_CLOTH := 0.12
const PEGS := { reach = 2.0, high = 0.17 }
## How much wider than what players stand on a log is, and how far around a spot planks are looked at, in metres.
const BARK := 0.08
## The same for what's round, and the step in front of a lighthouse, in metres.
const WIDER_ROUND: Dictionary[StringName, float] = { &"stone": 0.09, &"lighthouse": 0.09, &"post": 0.03 }
const DOORSTEP := { half = 0.5, front = 1.9, high = 0.3 }
const AROUND_IT: Array[Vector2] = [Vector2(0.06, 0.06), Vector2(-0.06, 0.06), Vector2(0.06, -0.06), Vector2(-0.06, -0.06)]
const OVERHANGS: Array[StringName] = [&"pine", &"sign", &"tent"]
const REACH_OF: Dictionary[StringName, float] = { &"pine": BRANCHES.reach, &"sign": 1.0, &"lighthouse": 2.0, &"rack": 0.8, &"tent": 3.35 }


## How far it gets from its middle at most.
static func reach_of(prop: Prop) -> float:
	if prop.form < 0: _look_at(prop)
	if REACH_OF.has(prop.kind): return REACH_OF[prop.kind] * prop.scale
	return prop.radius if prop.form == Form.ROUND else prop.reach


## How high something begins at a spot that people fit under, or INF: branches, the boards of a sign and the ropes of a tent.
static func hangs_at(prop: Prop, x: float, z: float) -> float:
	if prop.kind not in OVERHANGS: return INF
	var dx := (x - prop.x) / prop.scale
	var dz := (z - prop.z) / prop.scale
	if prop.form < 0: _look_at(prop)
	var across := absf(dx * prop.aside - dz * prop.ahead)
	var along := absf(dx * prop.ahead + dz * prop.aside)
	if prop.kind == &"pine":
		var inwards := BRANCHES.reach - sqrt(dx * dx + dz * dz)
		return INF if inwards < 0 or inwards > BRANCHES.inwards else prop.y + (BRANCHES.tips + inwards * BRANCHES.up) * prop.scale
	if prop.kind == &"sign": return prop.y + BOARDS.above if across < BOARDS.half and along < BOARDS.thick else INF
	if across > ROPES.half or absf(along - ROPES.from - across * ROPES.out) > ROPES.thick: return INF
	return prop.y + ROPES.high - across * ROPES.falls


## How high it is at a spot for someone at `y` who isn't in it, with everything that's thin taken for so much wider: INF for what nobody
## gets on top of, and -INF where there's nothing of it.
static func solid_at(prop: Prop, x: float, z: float, y: float, wider: float) -> float:
	if prop.form < 0: _look_at(prop)
	var dx := x - prop.x
	var dz := z - prop.z
	var is_rack := prop.kind == &"rack"
	var is_round := prop.form == Form.ROUND
	if is_round: wider += WIDER_ROUND.get(prop.kind, 0.0)
	var far := (RACK.half if is_rack else (DOORSTEP.front if prop.kind == &"lighthouse" else (prop.radius if is_round else prop.reach))) + wider
	if dx * dx + dz * dz > far * far: return -INF
	dx /= prop.scale
	dz /= prop.scale
	var across := dx * prop.aside - dz * prop.ahead
	var along := dx * prop.ahead + dz * prop.aside
	if is_rack: return INF if absf(across) < RACK.half + wider and along > RACK.back - wider and along < RACK.front + wider else -INF
	var top := -INF
	if prop.kind == &"lighthouse" and dx * dx + dz * dz > (prop.radius / prop.scale + wider) ** 2:
		return prop.y + DOORSTEP.high if absf(across) < DOORSTEP.half + wider and along > 0 else -INF
	match prop.form:
		Form.ROUND: return INF
		Form.TABLE: return INF if absf(across) < TABLE_HALF and absf(along) < TABLE_BENCH else -INF
		Form.RAIL: return INF if absf(across) < Deck.BRIDGE.length / 2 + wider and absf(along) < Deck.BRIDGE.thick + wider else -INF
		Form.OLD_TREE:
			if across * across + along * along < Spot.OLD_TREE.trunk * Spot.OLD_TREE.trunk: return INF
			var inwards := 1.0 - wider / maxf(1.0, sqrt(across * across + along * along))
			top = _top(prop, across * inwards, along * inwards)
		Form.SHELTER:
			var roof: Dictionary = Shelters.KINDS[prop.shape].roof
			if y < prop.y + (roof.eaves - PLAYER_HEIGHT / 2) * prop.scale: top = Shelters.solid_at(prop.shape, across, along, wider)
			else: top = _top(prop, across, along)
		Form.TENT:
			top = _top(prop, maxf(0.0, absf(across) - WIDER_CLOTH), maxf(0.0, absf(along) - WIDER_CLOTH))
			if absf(across) < PEGS.reach and absf(along) < TENT_DEPTH + WIDER_CLOTH: top = maxf(top, PEGS.high)
		Form.LOG: top = _top(prop, maxf(0.0, absf(across) - BARK), maxf(0.0, absf(along) - BARK))
		_: top = _top(prop, across, along)
	return prop.y + top * prop.scale


## The same for a rock, right there.
static func rock_at(prop: Prop, x: float, z: float) -> float:
	if prop.form < 0: _look_at(prop)
	var dx := (x - prop.x) / prop.scale
	var dz := (z - prop.z) / prop.scale
	return prop.y + _top(prop, dx * prop.aside - dz * prop.ahead, dx * prop.ahead + dz * prop.aside) * prop.scale


## The same in a tent for whoever is inside: its floor and its bed, and the cloth behind them.
static func floor_in_tent(tent: Prop, x: float, z: float) -> float:
	var dx := (x - tent.x) / tent.scale
	var dz := (z - tent.z) / tent.scale
	var across := absf(dx * tent.aside - dz * tent.ahead)
	var along := dx * tent.ahead + dz * tent.aside
	if across > TENT_HALF or along > TENT_DEPTH: return -INF
	if along < CLOTH - TENT_DEPTH: return INF
	# Its blanket hangs over the edge
	return tent.y + BED_HEIGHT * tent.scale if across < BED_HALF + CLOTH and along > BED_BACK and along < BED_FRONT + CLOTH else tent.y + TENT_FLOOR * tent.scale


static func cloth_above(tent: Prop, x: float, z: float) -> float:
	var dx := (x - tent.x) / tent.scale
	var dz := (z - tent.z) / tent.scale
	if absf(dx * tent.ahead + dz * tent.aside) > TENT_DEPTH: return INF
	return tent.y + TENT_HEIGHT * (1 - minf(1, absf(dx * tent.aside - dz * tent.ahead) / TENT_HALF)) * tent.scale


## The middle line of a log or a bench that someone is on: its { x, z } closest to them, and which way it goes as `yaw`, or empty.
static func narrow_at(land: Land, x: float, z: float, y: float) -> Dictionary:
	ground_at(land, x, z, y, 0.0)
	var prop := under
	if not prop: return {}
	var dx := (x - prop.x) / prop.scale
	var dz := (z - prop.z) / prop.scale
	var across := dx * prop.aside - dz * prop.ahead
	var along := dx * prop.ahead + dz * prop.aside
	# The spot on its line, and which way that goes, as the prop sees itself
	var spot := Vector2(across, 0)
	var way := Vector2(1, 0)
	match prop.form:
		Form.LOG: pass
		Form.SHELTER:
			if absf(y - prop.y - Shelters.floor_below(prop.shape, across, along) * prop.scale) > ON_BENCH: return {}
			var bench := Shelters.bench_at(prop.shape, across, along)
			if not bench: return {}
			spot = bench.spot
			way = bench.way
		Form.OLD_TREE:
			var out := Vector2(across, along).normalized()
			spot = out * TREE_BENCH
			way = Vector2(out.y, -out.x)
		_: return {}
	var turned := Vector2(way.x * prop.aside + way.y * prop.ahead, way.y * prop.aside - way.x * prop.ahead)
	return {
		x = prop.x + (spot.x * prop.aside + spot.y * prop.ahead) * prop.scale,
		z = prop.z + (spot.y * prop.aside - spot.x * prop.ahead) * prop.scale,
		yaw = atan2(turned.x, turned.y),
	}
