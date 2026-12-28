class_name RestingSpots
extends RefCounted
## Finds out where and which way someone can lie down or sit, for all of them to have something below them and nothing and nobody to be in
## the same place: right there, or else with the smallest step and turn that does it.
##
##   var spots := RestingSpots.new(land, things, body, yaw, animal, others)
##   spots.fits(&"sleep")          # right where they are
##   spots.find(&"sleep")          # { x, z, yaw }, or empty if it's nowhere around
##
## Heights around them are only looked up once, in cells, as many places are tried.

## How far they go for it, in metres, in rings around where they are, and in how many ways each. There are so many ways to turn.
const RINGS: Array[float] = [0.15, 0.3, 0.45, 0.6]
const AROUND := 12
const TURNS := 16
## What turning all the way around counts for, in metres of walking.
const TURNING := 1.1
## Along something narrow they try so many steps to both sides of where they are, so long, and beside its middle line as well, which counts
## for so much more, in metres.
const ALONG_STEPS := 7
const ALONG_STEP := 0.1
const ACROSS: Array[float] = [0.0, 0.06, -0.06, 0.12, -0.12, 0.18, -0.18]
const ACROSS_COUNTS := 2.0
## Everything is looked at in cells this wide, for as far as someone reaches from the furthest place, in metres, with so many cells in a row.
const CELL := 0.1
const REACH := 2.0
const SIDE := 41
const NEARBY := float(Land.NEARBY)
const MIDDLE := 20
## How much lower or higher than the rest of them something can be to lie on, how much of a step it can be to get there, how far anything may get into them, and the ground, which
## is never quite even, and how much what's thin is taken for wider, so that it's in some cell, in metres.
const LEVEL := 0.16
const STEP := 0.2
const SOFT := 0.03
const UPHILL := 0.1
const THIN := 0.06
## Closer than this is where they are, in metres.
const HERE := 0.02
## How closely together somebody's shape is looked at, in metres.
const APART := 0.12
## The middle of a head that lies there, seen from the feet, how big it is, and how long, wide and high the rest is.
const HEAD_AHEAD := 0.58
const HEAD_HIGH := 0.36
const HEAD := 0.38
const BODY_FROM := -0.14
const BODY_TO := 0.4
const BODY_WIDE := 0.18
const BODY_HIGH := 0.38
## Where there has to be something below them, seen from the feet: along their middle, and below both sides of the head, where that isn't on
## something narrow.
const LIES_ON: Array[Vector2] = [Vector2(0, 0), Vector2(0, 0.8), Vector2(0, HEAD_AHEAD), Vector2(0, 0.35), Vector2(0, -0.12), Vector2(0, 0.18)]
const HEAD_ON: Array[Vector2] = [Vector2(0.22, HEAD_AHEAD), Vector2(-0.22, HEAD_AHEAD)]
const SITS_ON: Array[Vector2] = [Vector2(0, 0), Vector2(0, -0.1), Vector2(0.1, -0.04), Vector2(-0.1, -0.04)]
## Those who sit or stand: how high the middle of their head is, how wide the rest is, and how far ahead and how high legs are.
const SITS_HEAD := 0.72
const STANDS_HEAD := 0.8
## How far ahead and how high it is halfway up from a crouch or from all fours, and how much of it has to have room, in metres: as they walk
## around, heads touch things as well.
const RISES_HEAD := Vector2(0.24, 0.74)
const RISES_WIDE := 0.32
const WIDE := 0.2
const LEGS_TO := 0.22
const LEGS_HIGH := 0.25
const LEGS_FROM := 0.05
## How far ears get from the middle of a head: up, and out to each side, in metres, and how wide both are where they are on top.
const EARS: Dictionary[String, Vector2] = {
	cat = Vector2(0.43, 0.4), dog = Vector2(0.38, 0.52), fox = Vector2(0.5, 0.47), bunny = Vector2(0.66, 0.4), bear = Vector2(0.38, 0.4),
	redPanda = Vector2(0.45, 0.44), raccoon = Vector2(0.4, 0.44), monkey = Vector2(0.38, 0.51), mouse = Vector2(0.5, 0.48),
	otter = Vector2(0.38, 0.41), deer = Vector2(0.49, 0.56), sheep = Vector2(0.38, 0.51), axolotl = Vector2(0.38, 0.57),
}
const EARS_WIDE := 0.24
const BRIM_LOW := 0.05
## Others are looked at from this close, in metres. What's higher than this on them only hangs over what's below it.
const NEAR := 2.5
const HANGS_FROM := 0.5

## How far two can be in each other before one of them gets up, or for two who sit, in metres.
const GIVES := 0.06
const GIVES_SITTING := 0.3

## What someone takes up in one way to rest: columns of it with where they are, and from where to where they go up, in metres, and where
## there has to be something below them.
class Shape:
	var columns: Array[Vector4] = []
	var on: Array[Vector2] = []
	## Only so many of the columns mind branches: whoever sits below a tree may touch it with their ears and hat.
	var firm := 0
	## The column that was in the way last, which most likely is the one next time as well.
	var last := 0

## The places to try, those that count the least first: how far away and which way that is, how often they turned, and what it counts for.
static var _tries: Array[Vector4] = _in_order()
static var _shapes: Dictionary[String, Shape] = {}

var land: Land
var things: Array[Prop]
var body: Body
var yaw: float
var one: Animal

## The middle of all cells, which are the same ones for everybody who's around there, or somebody would fit in and a step later wouldn't.
var _middle: Vector2
var _props: Array[Prop] = []
## How far each of them reaches, squared.
var _reaches := PackedFloat32Array()
var _decks: Array[Deck] = []
## The tent they are in, whose cloth is above them.
var _tent: Prop
## How much the ground goes up for each metre towards x and z in each place that's been tried, which they lie along there, and how high that is.
var _places: Dictionary[Vector2, Vector3] = {}
## Whether there's anything around that could be in the way.
var _is_open := true
var _has_others := false
## Of each cell, seen from the height of their feet: the ground, the top of what stands there, and where something begins above it.
var _ground := PackedFloat32Array()
var _solid := PackedFloat32Array()
var _above := PackedFloat32Array()
var _branches := PackedFloat32Array()
var _known := PackedByteArray()
## The same for others who are there.
var _taken := PackedFloat32Array()
var _hangs := PackedFloat32Array()


static func _in_order() -> Array[Vector4]:
	var all: Array[Vector4] = []
	var half := TURNS / 2.0
	for turn in range(1 - TURNS / 2, TURNS / 2 + 1):
		var turning := absf(turn) / half * TURNING
		all.append(Vector4(0, 0, turn, turning))
		for far in RINGS: for way in AROUND: all.append(Vector4(far, way * TAU / AROUND, turn, far + turning))
	all.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.w < b.w)
	return all


## `others` is everyone who is there, and `soon` where some of them will be in a moment.
func _init(its_land: Land, its_things: Array[Prop], its_body: Body, its_yaw: float, its_one: Animal, others: Array[Animal] = [], soon := PackedVector3Array()) -> void:
	land = its_land
	things = its_things
	body = its_body
	yaw = its_yaw
	one = its_one
	_middle = (Vector2(body.x, body.z) / CELL).round() * CELL
	_look_around()
	for other in others: _add_other(_shape_of(other, other.emote), other.position, other.rotation.y)
	for spot in soon: _add_other(_shape_for("stand", "cat", "none", false), spot, 0.0)


## Whether they fit in right where they are, or in a place as `find` has it.
func fits(kind: StringName, place := {}) -> bool:
	if place: return _fits(_shape_of(one, kind), place.x, place.z, place.yaw)
	return _fits(_shape_of(one, kind), body.x, body.z, yaw, not _line_for(kind).is_empty())


## The closest to `way` that whoever sits or lies there already can turn to without a step, which is how they are if nothing is closer.
func turn_to(kind: StringName, way: float) -> float:
	var shape := _shape_of(one, kind)
	var line := _line_for(kind)
	var ways: Array[float] = []
	if line: ways = [line.yaw, line.yaw + PI]
	else: for turn in range(1 - TURNS, TURNS + 1): ways.append(way + turn * PI / TURNS)
	ways.sort_custom(func(a: float, b: float) -> bool: return absf(angle_difference(way, a)) < absf(angle_difference(way, b)))
	for to in ways:
		if absf(angle_difference(way, to)) >= absf(angle_difference(way, yaw)): break
		if _fits(shape, body.x, body.z, to, not line.is_empty()): return to
	return yaw


## Whether two who lie or sit are really in each other, rather than close.
static func are_in_each_other(first: Animal, second: Animal) -> bool:
	if absf(first.position.y - second.position.y) > HANGS_FROM: return false
	var is_calm := first.emote == &"sit" and second.emote == &"sit"
	var give := GIVES_SITTING if is_calm else GIVES
	var heads := [_head_of(first), _head_of(second)]
	if heads[0].distance_to(heads[1]) < HEAD * 2.0 - give: return true
	if is_calm: return false
	var bellies := [_belly_of(first), _belly_of(second)]
	for i in 2: if heads[i].distance_to(bellies[1 - i]) < HEAD + BODY_WIDE - give: return true
	return bellies[0].distance_to(bellies[1]) < BODY_WIDE * 2.0 - give


static func _head_of(animal: Animal) -> Vector2:
	return Vector2(animal.position.x, animal.position.z) + _ahead(animal) * (HEAD_AHEAD if Animal.is_lying(animal.emote) else 0.0)


static func _belly_of(animal: Animal) -> Vector2:
	return Vector2(animal.position.x, animal.position.z) + _ahead(animal) * ((BODY_FROM + BODY_TO) / 2.0 if Animal.is_lying(animal.emote) else 0.0)


static func _ahead(animal: Animal) -> Vector2: return Vector2(sin(animal.rotation.y), cos(animal.rotation.y))


## The closest place for it, or an empty one.
func find(kind: StringName) -> Dictionary:
	var shape := _shape_of(one, kind)
	var line := _line_for(kind)
	if line: return _find_along(line, shape)
	if _fits(shape, body.x, body.z, yaw): return { x = body.x, z = body.z, yaw = yaw }
	for place in _tries:
		var x := body.x + sin(place.y) * place.x
		var z := body.z + cos(place.y) * place.x
		var way := yaw + place.z * TAU / TURNS
		if _fits(shape, x, z, way) and _gets_to(x, z): return { x = x, z = z, yaw = way }
	return {}


## On the middle of a log or a bench and along it, whichever way is closer to how they turn already.
func _find_along(line: Dictionary, shape: Shape) -> Dictionary:
	var least := INF
	var best := {}
	var along := Vector2(sin(line.yaw), cos(line.yaw))
	for turned: float in [0.0, PI]:
		var way: float = line.yaw + turned
		var turning := absf(angle_difference(yaw, way)) / PI * TURNING
		for i in ALONG_STEPS * 2 - 1:
			var step := ceilf(i / 2.0) * ALONG_STEP * (1.0 if i % 2 else -1.0)
			for beside in ACROSS:
				var x: float = line.x + along.x * step + along.y * beside
				var z: float = line.z + along.y * step - along.x * beside
				var far := Exact.hypot(x - body.x, z - body.z)
				var counts := far + turning + absf(beside) * ACROSS_COUNTS
				if counts >= least or far > RINGS[-1] or not _fits(shape, x, z, way, true) or not _gets_to(x, z): continue
				least = counts
				best = { x = x, z = z, yaw = way }
	return best


## The log or bench they would lie along.
func _line_for(kind: StringName) -> Dictionary:
	return Surfaces.narrow_at(land, body.x, body.z, body.y) if Animal.is_lying(kind) and not _is_open else {}


func _gets_to(x: float, z: float) -> bool:
	var way := Vector2(x - body.x, z - body.z)
	var far := way.length()
	return far < HERE or Movement.free_way(land, body, way / far, far, things) >= far


# --- What's around

func _look_around() -> void:
	var had: Dictionary[Prop, bool] = {}
	for cell_x: float in [-NEARBY, 0.0, NEARBY]: for cell_z: float in [-NEARBY, 0.0, NEARBY]:
		for prop in land.near(body.x + cell_x, body.z + cell_z):
			if not had.has(prop): _add(prop)
			had[prop] = true
	for prop in things: _add(prop)
	for deck in land.decks:
		var middle := deck.middle()
		if Exact.hypot(middle.x - body.x, middle.z - body.z) < deck.length / 2 + deck.half + REACH: _decks.append(deck)
	if not _props and not _decks: return
	_tent = Surfaces.tent_around(land, body.x, body.z, body.y)
	_open_up()


func _open_up() -> void:
	_is_open = false
	_known.resize(SIDE * SIDE)
	_ground.resize(SIDE * SIDE)
	_solid.resize(SIDE * SIDE)
	_above.resize(SIDE * SIDE)
	_branches.resize(SIDE * SIDE)


func _add(prop: Prop) -> void:
	var reach := Surfaces.reach_of(prop) + CELL * 2
	if Exact.hypot(prop.x - body.x, prop.z - body.z) > reach + REACH: return
	_props.append(prop)
	_reaches.append(reach * reach)


## Whoever sits or lies there takes up all of that, down to the ground.
func _add_other(shape: Shape, at: Vector3, way: float) -> void:
	if Exact.hypot(at.x - body.x, at.z - body.z) > NEAR: return
	if _is_open: _open_up()
	if not _has_others:
		_has_others = true
		_taken.resize(SIDE * SIDE)
		_hangs.resize(SIDE * SIDE)
		_taken.fill(-INF)
		_hangs.fill(INF)
	var ahead_x := sin(way)
	var ahead_z := cos(way)
	var up := at.y - body.y
	for column in shape.columns:
		var x := (at.x - _middle.x + column.x * ahead_z + column.y * ahead_x) / CELL + MIDDLE
		var z := (at.z - _middle.y + column.y * ahead_z - column.x * ahead_x) / CELL + MIDDLE
		for cell_x: int in [floori(x), ceili(x)]: for cell_z: int in [floori(z), ceili(z)]:
			if cell_x < 0 or cell_z < 0 or cell_x >= SIDE or cell_z >= SIDE: continue
			var cell := cell_z * SIDE + cell_x
			if column.z < HANGS_FROM: _taken[cell] = maxf(_taken[cell], up + column.w)
			else: _hangs[cell] = minf(_hangs[cell], up + column.z)


func _look_at(cell: int, x: float, z: float) -> void:
	_known[cell] = 1
	var solid := -INF
	var above := INF
	var branches := INF
	for i in _props.size():
		var prop := _props[i]
		if (x - prop.x) ** 2 + (z - prop.z) ** 2 > _reaches[i]: continue
		if prop == _tent:
			solid = maxf(solid, Surfaces.floor_in_tent(prop, x, z))
			above = minf(above, Surfaces.cloth_above(prop, x, z))
		else: solid = maxf(solid, Surfaces.solid_at(prop, x, z, body.y, THIN))
		if prop.kind == &"pine": branches = minf(branches, Surfaces.hangs_at(prop, x, z))
		elif prop.kind in Surfaces.OVERHANGS: above = minf(above, Surfaces.hangs_at(prop, x, z))
	var ground := land.floor_height(x, z, body.y + Surfaces.STEP_HEIGHT)
	# Planks don't give way as the ground does
	for deck in _decks: for out in Surfaces.AROUND_IT:
		var top := deck.top_at(x + out.x, z + out.y)
		if top > body.y + Surfaces.STEP_HEIGHT: above = minf(above, top - Deck.BEAMS)
		elif top > land.terrain_height(x + out.x, z + out.y): solid = maxf(solid, top)
	_ground[cell] = ground - body.y
	_solid[cell] = solid - body.y
	_above[cell] = above - body.y
	_branches[cell] = branches - body.y


## The slope there and how high up it is, which is INF if that means up onto something or down from it.
func _place_at(x: float, z: float) -> Vector3:
	var height := Surfaces.surface_at(land, x, z, body.y, Movement.PROP_STEP, things).height
	var slope := Avatar.climb_at(land, Vector3(x, height, z))
	var is_level := absf(height - body.y - slope.x * (x - body.x) - slope.y * (z - body.z)) <= STEP
	return Vector3(slope.x, slope.y, height - body.y if is_level else INF)


func _cell_at(x: float, z: float) -> int:
	var column := clampi(roundi((x - _middle.x) / CELL) + MIDDLE, 0, SIDE - 1)
	var row := clampi(roundi((z - _middle.y) / CELL) + MIDDLE, 0, SIDE - 1)
	var cell := row * SIDE + column
	if not _known[cell]: _look_at(cell, _middle.x + (column - MIDDLE) * CELL, _middle.y + (row - MIDDLE) * CELL)
	return cell


# --- Whether someone fits in there

func _fits(shape: Shape, x: float, z: float, way: float, is_narrow := false) -> bool:
	if _is_open: return true
	var spot := Vector2(x - body.x, z - body.z)
	if spot not in _places: _places[spot] = _place_at(x, z)
	var up := _places[spot].z
	if up == INF: return false
	var slope := Vector2(_places[spot].x, _places[spot].y)
	var ahead_x := sin(way)
	var ahead_z := cos(way)
	for i in range(-1, shape.columns.size()):
		var n := shape.last if i < 0 else i
		var column := shape.columns[n]
		var out_x := column.x * ahead_z + column.y * ahead_x
		var out_z := column.y * ahead_z - column.x * ahead_x
		# On a slope they lean along with it
		var middle := (column.z + column.w) / 2.0
		var cell := _cell_at(x + out_x - slope.x * middle, z + out_z - slope.y * middle)
		var level := up + slope.x * out_x + slope.y * out_z
		var low := level + column.z
		var high := level + column.w
		if _solid[cell] > low + SOFT or _ground[cell] > low + UPHILL or _above[cell] < high or (n < shape.firm and _branches[cell] < high) \
			or (_has_others and (_taken[cell] > low + SOFT or _hangs[cell] < high)):
			shape.last = n
			return false
	for i in shape.on.size() - (HEAD_ON.size() if is_narrow else 0):
		var at := shape.on[i]
		var out_x := at.x * ahead_z + at.y * ahead_x
		var out_z := at.y * ahead_z - at.x * ahead_x
		var cell := _cell_at(x + out_x, z + out_z)
		if maxf(_ground[cell], _solid[cell]) < up + slope.x * out_x + slope.y * out_z - LEVEL: return false
	return true


# --- How much room they take up

static func _shape_of(animal: Animal, kind: StringName) -> Shape:
	var how := "stand"
	match kind:
		&"sit": how = "sit"
		&"lie": how = "belly"
		&"lieBack": how = "back"
		&"lieLeft", &"lieRight", &"sleep": how = "side"
		&"rise": how = "rise"
	return _shape_for(how, animal.look.species, animal._hat, animal.has_floatie)


static func _shape_for(how: String, species: String, hat: String, has_ring: bool) -> Shape:
	var key := "%s %s %s %s" % [how, species, hat, has_ring]
	if key not in _shapes:
		_shapes[key] = _make_shape(how, species, hat, has_ring)
		if not _shapes[key].firm: _shapes[key].firm = _shapes[key].columns.size()
	return _shapes[key]


static func _make_shape(how: String, species: String, hat: String, has_ring: bool) -> Shape:
	var shape := Shape.new()
	var brim := HEAD + Pats.wider(hat)
	var up := maxf(EARS[species].x, CharacterShapes.on_head(Vector3.UP, hat).length())
	var aside := EARS[species].y
	if has_ring: _add_round(shape, Vector2.ZERO, SwimRing.RADIUS + SwimRing.THICKNESS, 0.0, SwimRing.HEIGHT + SwimRing.THICKNESS)
	if how == "rise":
		# Only their head is somewhere else than before
		_add_ball(shape, Vector3(0, RISES_HEAD.y, RISES_HEAD.x), RISES_WIDE)
		_add_ball(shape, Vector3(0, STANDS_HEAD, 0), RISES_WIDE)
		shape.firm = shape.columns.size()
		_add_box(shape, Vector2(-aside, 0), Vector2(aside, 0), STANDS_HEAD, STANDS_HEAD + up)
		return shape
	if how in ["sit", "stand"]:
		var head := SITS_HEAD if how == "sit" else STANDS_HEAD
		_add_round(shape, Vector2.ZERO, WIDE, 0.0, head)
		_add_ball(shape, Vector3(0, head, 0), HEAD)
		shape.firm = shape.columns.size()
		_add_box(shape, Vector2(-aside, 0), Vector2(aside, 0), head, head + up)
		if brim > HEAD: _add_round(shape, Vector2.ZERO, brim, head, head + up)
		if how == "sit":
			_add_box(shape, Vector2(-WIDE, LEGS_FROM), Vector2(WIDE, LEGS_TO), 0.0, LEGS_HIGH)
			shape.on.assign(SITS_ON)
		return shape
	shape.on.assign(LIES_ON + HEAD_ON)
	_add_box(shape, Vector2(-BODY_WIDE, BODY_FROM), Vector2(BODY_WIDE, BODY_TO), 0.0, BODY_HIGH)
	_add_ball(shape, Vector3(0, HEAD_HIGH, HEAD_AHEAD), HEAD)
	if how == "belly":
		# Its ears and its hat are on top, as they are for those who stand
		_add_box(shape, Vector2(-aside, HEAD_AHEAD), Vector2(aside, HEAD_AHEAD), HEAD_HIGH / 2, HEAD_HIGH + up)
		if brim > HEAD: _add_round(shape, Vector2(0, HEAD_AHEAD), brim, HEAD_HIGH, HEAD_HIGH + up)
		return shape
	if up > HEAD: _add_box(shape, Vector2(-EARS_WIDE, HEAD_AHEAD + HEAD), Vector2(EARS_WIDE, HEAD_AHEAD + up), HEAD_HIGH / 2, HEAD_HIGH * 1.5)
	# On its back they are to both sides, and on its side above and below it. Brims go all around.
	if how == "back": _add_box(shape, Vector2(-aside, HEAD_AHEAD), Vector2(aside, HEAD_AHEAD + EARS_WIDE), HEAD_HIGH / 2, HEAD_HIGH * 1.5)
	if brim > HEAD: _add_box(shape, Vector2(-brim, HEAD_AHEAD), Vector2(brim, HEAD_AHEAD + up), BRIM_LOW, HEAD_HIGH + brim)
	return shape


static func _add_box(shape: Shape, from: Vector2, to: Vector2, low: float, high: float) -> void:
	var columns := maxi(1, ceili((to.x - from.x) / APART))
	var rows := ceili((to.y - from.y) / APART)
	for column in columns + 1: for row in rows + 1:
		shape.columns.append(Vector4(lerpf(from.x, to.x, float(column) / columns), lerpf(from.y, to.y, float(row) / maxi(1, rows)), low, high))


static func _add_round(shape: Shape, at: Vector2, wide: float, low: float, high: float) -> void:
	for spot in _spots(at, wide): shape.columns.append(Vector4(spot.x, spot.y, low, high))


static func _add_ball(shape: Shape, at: Vector3, wide: float) -> void:
	var middle := Vector2(at.x, at.z)
	for spot in _spots(middle, wide):
		# Heads are flatter than a ball at the bottom
		var high := wide * sqrt(1.0 - (spot.distance_squared_to(middle) / (wide * wide)) ** 2)
		shape.columns.append(Vector4(spot.x, spot.y, at.y - high, at.y + high))


## Everywhere in a circle, from its edge to its middle.
static func _spots(at: Vector2, wide: float) -> PackedVector2Array:
	var spots := PackedVector2Array()
	var rings := ceili(wide / APART)
	for ring in range(rings, -1, -1):
		var far := wide * ring / rings
		var count := maxi(1, ceili(TAU * far / APART))
		for i in count: spots.append(at + Vector2.from_angle(i * TAU / count) * far)
	return spots
