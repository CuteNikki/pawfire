class_name Fireworks
extends MultiMeshInstance3D
# Rockets that go up all around the island once it gets dark, the same ones at the same time for everyone. Here it's only worked out
# which rockets there are. The shader makes their sparks out of that, and `Ambience` has what's heard of them.
# They come as a show in parts: some by themselves, then rows of them that go across the sky, or big ones, and a moment of quiet
# after each. All of that happens on several sides at once, as everyone looks another way.

# Some may go up every so many ms, and so many of those turns are one part of the show
const EVERY := 400.0
const PART := 27
# How many turns back there can still be something of a rocket, and the most of them at once, as in the shader
const TURNS := 20
const MOST := 48
# How long one takes to get up there, and how long its smoke stays after its sparks, in seconds, as in the shader
const RISE := 1.5
const SMOKE_STAYS := 2.0
# What a rocket is made of, as in the shader
const PARTS := 152
# The kinds, as in the shader
enum { PEONY, CHRYSANTHEMUM, DOUBLE, WILLOW, CRACKLE }
# How many rows of corners a trail has
const ROWS := 7

# The parts of the show, by how often there are any
enum { SINGLES, ROWS_OF_THEM, BIG_ONES }
const SHOW: Array[int] = [SINGLES, SINGLES, ROWS_OF_THEM, ROWS_OF_THEM, BIG_ONES]
# By themselves they go up every so many turns, up to the last, one on each side within so many turns
const SINGLE_EVERY := 3
const LAST_SINGLE := 24
const SINGLE_SIDES := 5
const SINGLES_WITHIN := 2.5
# Rows are of so many, one row after the other on each side, that far apart, in radians, all this high up and the middle ones higher,
# in metres, with some by themselves before the next
const ROW := 5
const ROW_EVERY := 8
const ROWS_AFTER := 3
const SIDES := 4
const ROW_APART := 0.17
const ROW_HIGH := 36.0
const ROW_HIGHER := 7.0
const AFTER_ROW := 6
# Big ones and small ones in between, on each side within so many turns
const BIG_WITHIN := 2.0
const BIG_EVERY := 6
const LAST_BIG := 21
# The row at midnight: so many big ones on each side, which together go all around. One goes up after the other, so many ms apart, and
# the show goes on so many ms after the last. The first may only go up so many ms after midnight, once everyone's clock has noticed.
const MIDNIGHT_ROW := 5
const MIDNIGHT_APART := 350.0
const MIDNIGHT_RESTS := 1500.0
const MIDNIGHT_AFTER := 1500.0
# Lower than other big ones, for their sparks to come down into the picture of someone who doesn't look up
const MIDNIGHT_HIGH := 25.0

const KINDS_ALONE: Array[int] = [PEONY, PEONY, CHRYSANTHEMUM, CHRYSANTHEMUM, DOUBLE, DOUBLE, CRACKLE]
const KINDS_IN_ROWS: Array[int] = [PEONY, CHRYSANTHEMUM, DOUBLE, CRACKLE]
const KINDS_BIG: Array[int] = [WILLOW, WILLOW, CHRYSANTHEMUM, DOUBLE]
# One after the other in the row at midnight
const KINDS_AT_MIDNIGHT: Array[int] = [WILLOW, CHRYSANTHEMUM]

# How far from the campfire they burst, how high up, and how far their sparks fly, in metres: right above the trees, where someone
# who looks at their character sees them
const AWAY := Vector2(85, 125)
const HIGH := Vector2(28, 42)
const REACH := Vector2(13, 18)
const REACH_IN_ROWS := Vector2(9, 11)
const BIG_AWAY := Vector2(105, 125)
const BIG_HIGH := Vector2(44, 52)
const BIG_REACH := Vector2(25, 30)
# How long sparks glow, in seconds, and those of a willow, which come down a long way
const GLOW := Vector2(1.8, 2.5)
const BIG_GLOW := Vector2(2.6, 3.2)
const WILLOW_GLOW := Vector2(3.9, 4.6)

const COLORS: Array[String] = ["#ff9a1f", "#ff2f55", "#2f8dff", "#3fdc6a", "#a94bff", "#ff62c0", "#25d8d8"]
const GOLD := "#ffb03a"
# How likely sparks change from one color to the other
const CHANGES := 0.4
const GOLDEN_ONES := 0.5
const SEED := 0x9e3779b9
const GOLDEN_ANGLE := 2.39996
# How dark it has to be for the first of their light, and for all of it
const FIRST := 0.2
const ALL := 0.6
# After the sea and the clouds, but before flames and everything else on the island that they are behind
const PRIORITY := -3
# How much of their light falls onto the island, how quickly it fades, by the second, and how much there is without quick changes
const LIGHTS_UP := 0.05
const LIGHT_FADES := 2.2
const LIGHT_COMES := 0.12
const CALMER := 0.3

# One that went up at `at` on the server's clock in ms
class Rocket:
	extends RefCounted
	# The turn it goes up in, and any number of its own
	var turn: int
	var any: float
	var at: float
	var spot: Vector3
	var kind: int
	# To the right for whoever is at the camp, in radians
	var way: float
	var reach: float
	var glow: float
	var color: Color
	var other: Color
	var changes := false
	var is_big := false

var turn := 0
# What the times in the shader are counted from, on the server's clock in ms
var base := 0.0
# What that clock said the last time, by day as well
var _was := 0.0
# Those that are in the air or have just burst
var rockets: Array[Rocket] = []
# The light of all of them together that falls onto the island
var light := Color.BLACK
# None of the show go up from then until then, on the server's clock in ms
var _rests_from := INF
var _rests_until := INF
var _is_over := false
# Those that go up because it's midnight where the player is
var _midnight: Array[Rocket] = []

func _init() -> void:
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_2D
	multimesh.mesh = make_ribbon()
	multimesh.instance_count = MOST * PARTS
	material_override = ShaderMaterial.new()
	material_override.shader = load("res://game/sky/fireworks.gdshader")
	material_override.render_priority = PRIORITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = Heaven.EVERYWHERE
	visible = false

# x is how far along a trail each corner is, from 0 to 1, y its side, and z is 1 for those in front of its head
static func make_ribbon() -> ArrayMesh:
	var corners := PackedVector3Array()
	var order := PackedInt32Array()
	for row in ROWS:
		for side: float in [-1.0, 1.0]: corners.append(Vector3(maxf(0.0, (row - 1.0) / (ROWS - 2.0)), side, float(row == 0)))
		if row: for corner: int in [-2, -1, 0, 0, -1, 1]: order.append(row * 2 + corner)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = corners
	arrays[Mesh.ARRAY_INDEX] = order
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made

# Those that go up in a turn, at most one on each side
static func rockets_of(its_turn: int) -> Array[Rocket]:
	var all: Array[Rocket] = []
	var part := floori(float(its_turn) / PART)
	var step := its_turn - part * PART
	# Those of one part have some things in common
	var together := PawRandom.new(part * SEED)
	var kind_of_part := SHOW[floori(together.next() * SHOW.size())]
	var from := together.next() * TAU
	var random := PawRandom.new(its_turn * SEED + 1)
	match kind_of_part:
		SINGLES:
			if step % SINGLE_EVERY or step > LAST_SINGLE: return all
			_add_singles(all, its_turn, random, from + step / SINGLE_EVERY * GOLDEN_ANGLE)
		ROWS_OF_THEM:
			var row := step / ROW_EVERY
			var place := step % ROW_EVERY
			if row < ROWS_AFTER and place == AFTER_ROW: _add_singles(all, its_turn, random, from + row * GOLDEN_ANGLE)
			if row >= ROWS_AFTER or place >= ROW: return all
			var middle := place - (ROW - 1) / 2.0
			for side in SIDES:
				var style := PawRandom.new((part * PART + row * SIDES + side) * SEED + 2)
				var way := from + (side + float(row) / ROWS_AFTER) * TAU / SIDES + middle * ROW_APART
				var one := _make(its_turn, random, style, KINDS_IN_ROWS, way, 0.0)
				one.reach = random.between(REACH_IN_ROWS.x, REACH_IN_ROWS.y)
				one.spot = _spot(way, AWAY.y, ROW_HIGH + ROW_HIGHER * (1.0 - absf(middle) / ROW * 2.0))
				all.append(one)
		BIG_ONES:
			if step > LAST_BIG or step % (BIG_EVERY / 2): return all
			var is_big := step % BIG_EVERY == 0
			for side in SIDES:
				var way := from + step * TAU / SIDES / LAST_BIG + side * TAU / SIDES
				var one := _make(its_turn, random, random, KINDS_BIG if is_big else KINDS_ALONE, way, BIG_WITHIN)
				all.append(one)
				if not is_big: continue
				_make_big(one, random)
	return all

static func _make_big(one: Rocket, random: PawRandom) -> void:
	one.is_big = true
	one.reach = random.between(BIG_REACH.x, BIG_REACH.y)
	one.spot = _spot(one.way, random.between(BIG_AWAY.x, BIG_AWAY.y), random.between(BIG_HIGH.x, BIG_HIGH.y))
	if one.kind != WILLOW: one.glow = random.between(BIG_GLOW.x, BIG_GLOW.y)

# The row at midnight, the first of which goes up at `from`. The next one is always on the next side.
static func row_at_midnight(from: float) -> Array[Rocket]:
	var all: Array[Rocket] = []
	var random := PawRandom.new(SEED)
	for i in MIDNIGHT_ROW * SIDES:
		var place := i / SIDES
		var way := (i % SIDES + float(place) / MIDNIGHT_ROW) * TAU / SIDES
		var one := _make(0, random, random, [KINDS_AT_MIDNIGHT[place % KINDS_AT_MIDNIGHT.size()]], way, 0.0)
		_make_big(one, random)
		one.spot.y = MIDNIGHT_HIGH
		one.at = from + i * MIDNIGHT_APART
		all.append(one)
	return all

# One on every side, in between those of the turn before
static func _add_singles(all: Array[Rocket], its_turn: int, random: PawRandom, from: float) -> void:
	for side in SINGLE_SIDES: all.append(_make(its_turn, random, random, KINDS_ALONE, from + side * TAU / SINGLE_SIDES, SINGLES_WITHIN))

# `style` is the chances for its kind and colors, which several can have in common, and it goes up `within` so many turns
static func _make(its_turn: int, random: PawRandom, style: PawRandom, kinds: Array[int], way: float, within: float) -> Rocket:
	var one := Rocket.new()
	one.turn = its_turn
	one.any = random.next()
	one.at = (its_turn + random.next() * within) * EVERY
	one.way = way
	one.spot = _spot(way, random.between(AWAY.x, AWAY.y), random.between(HIGH.x, HIGH.y))
	one.kind = kinds[floori(style.next() * kinds.size())]
	one.reach = random.between(REACH.x, REACH.y)
	var first := floori(style.next() * COLORS.size())
	# Never the same one twice
	var second := (first + 1 + floori(style.next() * (COLORS.size() - 1))) % COLORS.size()
	one.changes = style.next() < CHANGES and one.kind in [PEONY, CHRYSANTHEMUM]
	# Those that crackle are gold as often as not, and so are some of the others before they change
	var is_golden := one.kind == WILLOW or (one.kind == CRACKLE or one.changes) and style.next() < GOLDEN_ONES
	one.color = SeasonLook.linear(GOLD if is_golden else COLORS[first])
	one.other = SeasonLook.linear(COLORS[second])
	var glow := WILLOW_GLOW if one.kind == WILLOW else GLOW
	one.glow = random.between(glow.x, glow.y)
	return one

static func _spot(way: float, away: float, high: float) -> Vector3: return Vector3(sin(way) * away, high, cos(way) * away)

# `now` is the server's clock in ms. Once it doesn't go on anymore, those in the air still burst and burn out.
func update(now: float, dark: float, share := 1.0, goes_on := true) -> void:
	# A server that was started anew counts from 0 again, and would get to the same midnight once more
	if now < _was - EVERY:
		_midnight = []
		_rests_from = now if _is_over else INF
	_was = now
	if goes_on == _is_over: _end(now, not goes_on)
	var there := smoothstep(FIRST, ALL, dark)
	visible = there > 0 and share > 0
	light = Color.BLACK
	if not visible:
		rockets.clear()
		turn = 0
		return
	var material: ShaderMaterial = material_override
	var newest := floori(now / EVERY)
	if newest != turn:
		turn = newest
		base = now
		launch(material)
	material.set_shader_parameter("time", (now - base) / 1000)
	material.set_shader_parameter("strength", there)
	material.set_shader_parameter("share", share)
	material.set_shader_parameter("calm", float(WeatherNow.less_motion))
	for one in rockets:
		var since := (now - one.at) / 1000.0 - RISE
		if since <= 0.0: continue
		var bright := minf(1.0, since / LIGHT_COMES) * exp(-since * LIGHT_FADES) * one.reach / REACH.y
		light += one.color * bright * there * LIGHTS_UP * (CALMER if WeatherNow.less_motion else 1.0)

# For someone whose year began at `began`, on the server's clock in ms. Only they see it, as it's another hour elsewhere, and
# whoever has the same one sees the same. The show rests meanwhile, so that it's never more at once than usual.
func greet(now: float, began: float) -> void:
	if _is_over: return
	var from := maxf(began + MIDNIGHT_AFTER, now + EVERY)
	_midnight = row_at_midnight(from)
	_rests_from = from
	_rests_until = _midnight[-1].at + MIDNIGHT_RESTS

# The show ends, or goes on after all
func _end(now: float, is_over: bool) -> void:
	_is_over = is_over
	if is_over:
		_midnight = _midnight.filter(func(one: Rocket) -> bool: return one.at < now)
		if now < _rests_from or now >= _rests_until: _rests_from = now
	_rests_until = INF if is_over else now
	# Some of those that are ready haven't gone up yet
	turn = 0

func launch(material: ShaderMaterial) -> void:
	rockets.clear()
	for one in _midnight: if one.at < base + EVERY: _add(one)
	for back in TURNS: for one in rockets_of(turn - back): if one.at < _rests_from or one.at >= _rests_until: _add(one)
	multimesh.visible_instance_count = rockets.size() * PARTS
	var spots := PackedVector4Array()
	var looks := PackedVector4Array()
	var colors := PackedVector4Array()
	for one in rockets:
		spots.append(Vector4(one.spot.x, one.spot.y, one.spot.z, (one.at - base) / 1000))
		looks.append(Vector4(one.kind, one.reach, one.glow, fposmod(one.way, TAU)))
		colors.append(Vector4(one.color.r, one.color.g, one.color.b, 0))
		colors.append(Vector4(one.other.r, one.other.g, one.other.b, float(one.changes)))
	material.set_shader_parameter("spots", spots)
	material.set_shader_parameter("looks", looks)
	material.set_shader_parameter("colors", colors)

# If there's still something of it to be seen
func _add(one: Rocket) -> void:
	var ends := one.at + (RISE + one.glow + SMOKE_STAYS) * 1000.0
	if ends > base and rockets.size() < MOST: rockets.append(one)
