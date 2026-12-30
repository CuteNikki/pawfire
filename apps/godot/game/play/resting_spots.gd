class_name RestingSpots
extends RefCounted
## Finds out where and which way someone can lie down or sit, for all of them to have something below them and nothing and nobody to be in
## the same place: right there, or else with the smallest step and turn that does it.
##
##   var spots := RestingSpots.new(land, things, body, yaw, animal, others)
##   spots.fits(&"sleep")          # right where they are
##   spots.find(&"sleep")          # { x, z, yaw }, or empty if it's nowhere around
##
##   spots.look_for(&"sleep")      # the same bit by bit, so that no frame has to wait for it
##   if spots.go_on(1000): spots.found
##
## Heights around them are only looked up once, in cells, as many places are tried.

## How far they go for it, in metres, in rings around where they are, and in how many ways each. There are so many ways to turn.
const RINGS: Array[float] = [0.15, 0.3, 0.45, 0.6]
const FURTHER: Array[float] = [0.8, 1.0]
const ASIDE: Array[float] = [0.08, 0.16, 0.24, 0.32, 0.4, 0.5, 0.6]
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
const CORNERS := SIDE + 1
const MIDDLE := 20
## How much lower or higher than the rest of them something can be to lie on, how much of a step it can be to get there, how far anything may get into them, and the ground, which
## is never quite even, and how much what's thin is taken for wider, so that it's in some cell, in metres.
const LEVEL := 0.16
const STEP := 0.2
const SOFT := 0.03
const UPHILL := 0.1
const THIN := 0.06
## About how many columns looking at a cell and at a way to a place count for.
const CELLS_COUNT := 8
const WAYS_COUNT := 30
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
## What's looked for to step aside from what's in the way of someone who stands there, how far things may get into them, and from how low
## down arms are next to them, in metres.
const ASIDE_FROM := &"aside"
const TOUCHES := 0.04
const ARMS_LOW := 0.15
## How far tails get from where they begin, wherever they swing, in metres. Those that aren't in here are in their fur. They may touch
## things and each other, but no one. For whoever sits or stands they begin that far behind the feet and swing all around there, and for
## those who lie on their side they get so far down and up beside them, as seen from above, and up to so high.
const TAILS: Dictionary[String, float] = {
	cat = 0.54, dog = 0.51, fox = 0.62, redPanda = 0.66, raccoon = 0.59, monkey = 0.69, mouse = 0.5, otter = 0.51, axolotl = 0.52,
}
const TAIL_BEGINS := 0.16
const TAIL_BESIDE := Vector2(-0.2, 0.3)
const TAIL_BELOW := Vector2(0.12, -0.4)
const TAIL_HIGH := 0.45
## On their belly it's up in the air above them: from where to where, and from how high up on.
const TAIL_ABOVE := Rect2(-0.18, -0.28, 0.36, 0.33)
const TAIL_ABOVE_FROM := 0.3
## How far to their side arms get for those who lie on their belly or back, on their side, and who sit or stand, from where on they are, as
## seen from the feet, and how high up.
const ARMS_LIE := 0.37
const ARMS_SIDE := 0.26
const ARMS_SIT := 0.31
const ARMS := Vector2(0.06, 0.34)
const ARMS_HIGH := 0.3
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
	## And only so many mind things. The others are tails, which only mind others.
	var hard := 0
	## In which order the columns are looked at: those that were in the way before move ahead, as they most likely are the next time as well.
	var order := PackedInt32Array()

## The places to try, those that count the least first: how far away and which way that is, how often they turned, and what it counts for.
static var _tries: Array[Vector4] = _in_order(RINGS)
## The same for those who only stand up, as they have to get out of someone.
static var _ways_out: Array[Vector4] = _in_order(RINGS + FURTHER)
## The same for those who only step aside from what they stand against, and keep facing the way they do.
static var _steps_aside: Array[Vector4] = _in_order(ASIDE, 1)
static var _shapes: Dictionary[String, Shape] = {}

var land: Land
var things: Array[Prop]
var body: Body
var yaw: float
var one: Animal

## The middle of all cells, which are the same ones for everybody who's around there, or somebody would fit in and a step later wouldn't.
var _middle: Vector2
## What `go_on` found: { x, z, yaw }, or empty.
var found := {}
## How much work it was, for tests, as the time that takes depends on what else a computer does: columns that were looked at.
var worked := 0
## How long it took to find out what's around, in millionths of a second.
var looked_around_for := 0
## What it's looking for: their shape, the places to try as x, z, which way they face and what it counts for, and how many it has tried.
var _shape: Shape
var _left: Array[Vector4] = []
var _tried := 0
## Whether that's a list of its own rather than one of those that are the same everywhere.
var _is_listed := false
var _is_narrow := false
## Whether it only turns them, and there's no way to get to anywhere.
var _only_turns := false
var _props: Array[Prop] = []
## How far each of them reaches, squared.
var _reaches := PackedFloat32Array()
## The rocks, and how high those get at the corners between cells, as looking that up takes the longest. NAN is what nobody looked at yet.
var _rocks: Array[Prop] = []
var _corners := PackedFloat32Array()
var _decks: Array[Deck] = []
## The tent they are in, whose cloth is above them.
var _tent: Prop
## How much the ground goes up for each metre towards x and z in each place that's been tried, which they lie along there, and how high that is.
var _places: Dictionary[Vector2, Vector3] = {}
## Whether they get to each of them.
var _ways: Dictionary[Vector2, bool] = {}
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
var _tails := PackedFloat32Array()


static func _in_order(rings: Array[float], turns := TURNS) -> Array[Vector4]:
	var all: Array[Vector4] = []
	var half := TURNS / 2.0
	for turn in range((1 - turns) / 2, turns / 2 + 1):
		var turning := absf(turn) / half * TURNING
		all.append(Vector4(0, 0, turn, turning))
		for far in rings: for way in AROUND: all.append(Vector4(far, way * TAU / AROUND, turn, far + turning))
	all.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.w < b.w)
	return all


## `others` is everyone who is there, and `soon` where some of them will be in a moment.
func _init(its_land: Land, its_things: Array[Prop], its_body: Body, its_yaw: float, its_one: Animal, others: Array[Animal] = [], soon := PackedVector3Array()) -> void:
	var began := Time.get_ticks_usec()
	land = its_land
	things = its_things
	# They may get elsewhere while it's still looking
	body = Body.new()
	body.x = its_body.x
	body.y = its_body.y
	body.z = its_body.z
	body.grounded = its_body.grounded
	yaw = its_yaw
	one = its_one
	_middle = (Vector2(body.x, body.z) / CELL).round() * CELL
	_look_around()
	for other in others: _add_other(_shape_of(other, other.emote), other.position, other.rotation.y)
	for spot in soon: _add_other(_shape_for("stand", "cat", "none", false), spot, 0.0)
	looked_around_for = Time.get_ticks_usec() - began


## Whether they fit in right where they are, or in a place as `find` has it.
func fits(kind: StringName, place := {}) -> bool:
	if place: return _fits(_shape_of(one, kind), place.x, place.z, place.yaw)
	return _fits(_shape_of(one, kind), body.x, body.z, yaw, not _line_for(kind).is_empty())


## The closest to `way` that whoever sits or lies there already can turn to without a step, which is how they are if nothing is closer.
func turn_to(kind: StringName, way: float) -> float:
	look_where_to_turn(kind, way)
	go_on()
	return found.yaw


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
	look_for(kind)
	go_on()
	return found


## Begins to look for the closest place for it.
func look_for(kind: StringName) -> void:
	var line := _line_for(kind)
	_begin(kind, not line.is_empty(), false)
	if line: _list_along(line)
	else: _left = _steps_aside if kind == ASIDE_FROM else (_tries if kind else _ways_out)
	_is_listed = not line.is_empty()


## Begins to look whether they fit in right where they are.
func look_right_here(kind: StringName) -> void:
	_begin(kind, not _line_for(kind).is_empty(), false)
	_left = [Vector4(body.x, body.z, yaw, 0.0)]
	_is_listed = true


## Begins to look for the closest to `way` that they can turn to where they are.
func look_where_to_turn(kind: StringName, way: float) -> void:
	var line := _line_for(kind)
	_begin(kind, not line.is_empty(), true)
	_left = []
	var ways: Array[float] = []
	if line: ways = [line.yaw, line.yaw + PI]
	else: for turn in range(1 - TURNS, TURNS + 1): ways.append(way + turn * PI / TURNS)
	var most := absf(angle_difference(way, yaw))
	for to in ways:
		var counts := absf(angle_difference(way, to))
		if counts < most: _left.append(Vector4(body.x, body.z, to, counts))
	_left.append(Vector4(body.x, body.z, yaw, most))
	_sort_left()
	_is_listed = true


func _begin(kind: StringName, is_narrow: bool, only_turns: bool) -> void:
	_shape = _shape_of(one, kind)
	_is_narrow = is_narrow
	_only_turns = only_turns
	_tried = 0
	found = {}


func _sort_left() -> void: _left.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.w < b.w)


## Goes on looking for about so many millionths of a second. Returns whether that's all, and `found` has it.
func go_on(micro := INF) -> bool:
	var ends := Time.get_ticks_usec() + micro
	while _tried < _left.size():
		var place := _left[_tried]
		_tried += 1
		var x := place.x
		var z := place.y
		var way := place.z
		if not _is_listed:
			x = body.x + sin(place.y) * place.x
			z = body.z + cos(place.y) * place.x
			way = yaw + place.z * TAU / TURNS
		# Nothing keeps them from staying the way they are
		if (_only_turns and _tried == _left.size()) or ((_only_turns or _gets_to(x, z)) and _fits(_shape, x, z, way, _is_narrow)):
			found = { x = x, z = z, yaw = way }
			return true
		if Time.get_ticks_usec() > ends: return false
	return true


## On the middle of a log or a bench and along it, whichever way is closer to how they turn already.
func _list_along(line: Dictionary) -> void:
	_left = []
	var along := Vector2(sin(line.yaw), cos(line.yaw))
	for turned: float in [0.0, PI]:
		var way: float = line.yaw + turned
		var turning := absf(angle_difference(yaw, way)) / PI * TURNING
		for i in range(1 - ALONG_STEPS, ALONG_STEPS): for beside in ACROSS:
			var x: float = line.x + along.x * i * ALONG_STEP + along.y * beside
			var z: float = line.z + along.y * i * ALONG_STEP - along.x * beside
			var far := Exact.hypot(x - body.x, z - body.z)
			if far <= RINGS[-1]: _left.append(Vector4(x, z, way, far + turning + absf(beside) * ACROSS_COUNTS))
	_sort_left()


## The log or bench they would lie along.
func _line_for(kind: StringName) -> Dictionary:
	return Surfaces.narrow_at(land, body.x, body.z, body.y) if Animal.is_lying(kind) and not _is_open else {}


func _gets_to(x: float, z: float) -> bool:
	var way := Vector2(x - body.x, z - body.z)
	if way not in _ways:
		var far := way.length()
		worked += WAYS_COUNT
		_ways[way] = far < HERE or Movement.free_way(land, body, way / far, far, things) >= far
	return _ways[way]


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
	if not _props and not _decks and not _rocks: return
	if _rocks:
		_corners.resize(CORNERS * CORNERS)
		_corners.fill(NAN)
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
	if prop.kind == &"rock":
		_rocks.append(prop)
		return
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
		_tails.resize(SIDE * SIDE)
		_tails.fill(-INF)
		_hangs.fill(INF)
	var ahead_x := sin(way)
	var ahead_z := cos(way)
	var up := at.y - body.y
	for n in shape.columns.size():
		var column := shape.columns[n]
		var x := (at.x - _middle.x + column.x * ahead_z + column.y * ahead_x) / CELL + MIDDLE
		var z := (at.z - _middle.y + column.y * ahead_z - column.x * ahead_x) / CELL + MIDDLE
		for cell_x: int in [floori(x), ceili(x)]: for cell_z: int in [floori(z), ceili(z)]:
			if cell_x < 0 or cell_z < 0 or cell_x >= SIDE or cell_z >= SIDE: continue
			var cell := cell_z * SIDE + cell_x
			if n >= shape.hard: _tails[cell] = maxf(_tails[cell], up + column.w)
			elif column.z < HANGS_FROM: _taken[cell] = maxf(_taken[cell], up + column.w)
			else: _hangs[cell] = minf(_hangs[cell], up + column.z)


func _look_at(cell: int, x: float, z: float) -> void:
	_known[cell] = 1
	worked += CELLS_COUNT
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
	if _rocks:
		var corner := cell + cell / SIDE
		for at: int in [corner, corner + 1, corner + CORNERS, corner + CORNERS + 1]: solid = maxf(solid, _corners[at] if not is_nan(_corners[at]) else _look_at_corner(at))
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


func _look_at_corner(corner: int) -> float:
	var x := _middle.x + (corner % CORNERS - MIDDLE - 0.5) * CELL
	var z := _middle.y + (corner / CORNERS - MIDDLE - 0.5) * CELL
	var top := -INF
	for rock in _rocks: top = maxf(top, Surfaces.rock_at(rock, x, z))
	_corners[corner] = top
	return top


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
	for i in shape.order.size():
		worked += 1
		var n := shape.order[i]
		var column := shape.columns[n]
		var out_x := column.x * ahead_z + column.y * ahead_x
		var out_z := column.y * ahead_z - column.x * ahead_x
		# On a slope they lean along with it
		var middle := (column.z + column.w) / 2.0
		var cell := _cell_at(x + out_x - slope.x * middle, z + out_z - slope.y * middle)
		var level := up + slope.x * out_x + slope.y * out_z
		var low := level + column.z
		var high := level + column.w
		if (n < shape.hard and (_solid[cell] > low + SOFT or _ground[cell] > low + UPHILL or _above[cell] < high or (n < shape.firm and _branches[cell] < high))) \
			or (_has_others and (_taken[cell] > low + SOFT or _hangs[cell] < high or (n < shape.hard and _tails[cell] > low + SOFT))):
			shape.order[i] = shape.order[i / 2]
			shape.order[i / 2] = n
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
		ASIDE_FROM: how = "aside"
		&"lie": how = "belly"
		&"lieBack": how = "back"
		&"lieLeft", &"lieRight", &"sleep": how = "side"
		&"rise": how = "rise"
	return _shape_for(how, animal.look.species, animal.trunk.hat, animal.has_floatie)


static func _shape_for(how: String, species: String, hat: String, has_ring: bool) -> Shape:
	var key := "%s %s %s %s" % [how, species, hat, has_ring]
	if key not in _shapes:
		_shapes[key] = _make_shape(how, species, hat, has_ring)
		_shapes[key].hard = _shapes[key].columns.size()
		_add_tail(_shapes[key], how, TAILS.get(species, 0.0))
		if not _shapes[key].firm: _shapes[key].firm = _shapes[key].columns.size()
		_shapes[key].order = range(_shapes[key].columns.size())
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
	if how in ["sit", "stand", "aside"]:
		var head := SITS_HEAD if how == "sit" else STANDS_HEAD
		var less := TOUCHES if how == "aside" else 0.0
		aside -= less
		brim -= less
		_add_round(shape, Vector2.ZERO, WIDE - less, 0.0, head)
		_add_ball(shape, Vector3(0, head, 0), HEAD - less)
		shape.firm = shape.columns.size()
		_add_box(shape, Vector2(-aside, 0), Vector2(aside, 0), head, head + up)
		if brim > HEAD: _add_round(shape, Vector2.ZERO, brim, head, head + up)
		if how == "aside": _add_box(shape, Vector2(less - ARMS_SIT, 0), Vector2(ARMS_SIT - less, 0), ARMS_LOW, ARMS_HIGH)
		if how == "sit":
			_add_box(shape, Vector2(-WIDE, LEGS_FROM), Vector2(WIDE, LEGS_TO), 0.0, LEGS_HIGH)
			_add_box(shape, Vector2(-ARMS_SIT, 0), Vector2(ARMS_SIT, 0), BRIM_LOW, ARMS_HIGH)
			shape.on.assign(SITS_ON)
		return shape
	shape.on.assign(LIES_ON + HEAD_ON)
	_add_box(shape, Vector2(-BODY_WIDE, BODY_FROM), Vector2(BODY_WIDE, BODY_TO), 0.0, BODY_HIGH)
	_add_ball(shape, Vector3(0, HEAD_HIGH, HEAD_AHEAD), HEAD)
	if how == "side": _add_box(shape, Vector2(-ARMS_SIDE, ARMS.x), Vector2(-ARMS_SIDE, ARMS.y), BRIM_LOW, ARMS_HIGH)
	else: for side: float in [-1.0, 1.0]: _add_box(shape, Vector2(side * ARMS_LIE, ARMS.x), Vector2(side * ARMS_LIE, ARMS.y), BRIM_LOW, ARMS_HIGH)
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


static func _add_tail(shape: Shape, how: String, long: float) -> void:
	if not long: return
	if how == "belly": _add_box(shape, TAIL_ABOVE.position, TAIL_ABOVE.end, TAIL_ABOVE_FROM, TAIL_ABOVE_FROM + long)
	elif how == "side": _add_box(shape, Vector2(BODY_WIDE, TAIL_BESIDE.x), Vector2(BODY_WIDE + long, TAIL_BESIDE.y), BRIM_LOW, TAIL_HIGH)
	elif how == "back": _add_box(shape, Vector2(-TAIL_BELOW.x, TAIL_BELOW.y), Vector2(TAIL_BELOW.x, BODY_FROM), BRIM_LOW, TAIL_HIGH)
	else: for spot in _spots(Vector2(0, -TAIL_BEGINS), long): if spot.y <= 0.0: shape.columns.append(Vector4(spot.x, spot.y, BRIM_LOW, TAIL_HIGH))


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
