class_name StandinLand
extends Land
# An island with the numbers that Pawfire worked out, to test everything on it without waiting for what works them out here

const NEARBY := 4.0
const SQUARES := 1024
var fields: Dictionary[String, PackedFloat32Array]
var about: Dictionary
var strand: Point
var strand_seed: int
var shift: Point
var woods_from: float
var squares := PackedFloat32Array()
var close := {}

func _init(standin: Standin) -> void:
	about = JSON.parse_string(standin.about)
	super(StringName(about.size), int(about.seed))
	fields = standin.fields
	half = about.half
	clearing = about.clearing
	heading = about.heading
	squares = PackedFloat32Array(about.squares)
	area = squares.size() / 2 * 4.0
	if about.strand: strand = Point.new(about.strand.x, about.strand.z)
	strand_seed = seed + 3
	shift = Point.new(about.shift.x, about.shift.z)
	woods_from = { few = 0.6, some = 0.0, many = -0.55 }[about.woods]
	for one: Dictionary in about.props: props.append(prop_of(one))
	for one: Dictionary in about.decks: decks.append(Deck.make(StringName(one.kind), Point.new(one.x, one.z), one.rotation, one.length))
	for one: Dictionary in about.fires: fires.append(Point.new(one.x, one.z))
	for one: Dictionary in about.springs: springs.append(Spring.new(one.x, one.z, one.water))
	for one: Dictionary in about.spots: spots.append(Spot.make(StringName(one.kind), Point.new(one.x, one.z), one.heading, one.isApart))
	for one: Dictionary in about.hangouts:
		var hangout := Hangout.new(one.x, one.z)
		hangout.kind = StringName(one.kind)
		hangout.heading = one.heading
		hangout.clearing = one.clearing
		hangouts.append(hangout)
	for one: Dictionary in about.ways:
		var along: Array[Point] = []
		for spot: Dictionary in one.spots: along.append(Point.new(spot.x, spot.z))
		ways.append(Way.new(StringName(one.to), along, one.half))
	if about.river:
		river = StandinRiver.new()
		for one: Dictionary in about.river.bends:
			var bend := River.Bend.new(one.x, one.z)
			bend.width = one.width
			bend.along = one.along
			bend.turn = one.turn
			river.bends.append(bend)
		if about.river.pond:
			river.pond = River.Pond.new(about.river.pond.x, about.river.pond.z)
			river.pond.radius = about.river.pond.radius
	for prop in props:
		var reach := maxf(prop.radius, 2.5 * prop.scale) + 0.5
		for column in range(floori((prop.x - reach) / NEARBY), floori((prop.x + reach) / NEARBY) + 1):
			for row in range(floori((prop.z - reach) / NEARBY), floori((prop.z + reach) / NEARBY) + 1):
				var key := (column + 512) * SQUARES + row + 512
				if not close.has(key): close[key] = [] as Array[Prop]
				close[key].append(prop)

static func prop_of(one: Dictionary) -> Prop: return Prop.make(StringName(one.kind), one.x, one.y, one.z, one.radius, one.rotation, one.scale, int(one.shape))

func value(field: PackedFloat32Array, x: float, z: float) -> float:
	var last := side() - 1
	var gx := clampf((x + half) / CELL, 0, last)
	var gz := clampf((z + half) / CELL, 0, last)
	var column := mini(last - 1, int(gx))
	var row := mini(last - 1, int(gz))
	var fx := gx - column
	var fz := gz - row
	var at := row * (last + 1) + column
	var right := field[at + 1]
	var below := field[at + last + 1]
	if fx + fz <= 1:
		var corner := field[at]
		return corner + fx * (right - corner) + fz * (below - corner)
	var corner := field[at + last + 2]
	return corner + (1 - fx) * (below - corner) + (1 - fz) * (right - corner)

func coast_distance(x: float, z: float) -> float: return value(fields.coast, x, z)
func beach_height(x: float, z: float) -> float: return value(fields.beach, x, z)
func terrain_height(x: float, z: float) -> float: return value(fields.terrain, x, z)
func terrain_corners() -> PackedFloat32Array: return fields.terrain
func bare_corners(_above := -0.3) -> PackedFloat32Array: return fields.bare
func path_distance(x: float, z: float) -> float: return value(fields.trodden, x, z)
func is_on_path(x: float, z: float, margin := 0.0) -> bool: return value(fields.trodden, x, z) < margin
func bare_distance(x: float, z: float) -> float: return value(fields.bare, x, z)

func deck_at(x: float, z: float) -> Deck:
	for deck in decks:
		if deck.top_at(x, z) > -INF: return deck
	return null

func floor_height(x: float, z: float, y := INF) -> float:
	var height := terrain_height(x, z)
	for deck in decks:
		var top := deck.top_at(x, z)
		if top <= y: height = maxf(height, top)
	return height

func on_strand(x: float, z: float) -> float:
	if not strand: return 0.0
	var away := Exact.hypot(x - strand.x, z - strand.z)
	if away > 26: return 0.0
	return 1 - smoothstep(8.0, 17.0, away + (noise(strand_seed, x / 6, z / 6) - 0.5) * 9)

static func hashed(seed: int, x: int, z: int) -> float:
	var h := ((x * 0x27d4eb2d) ^ (z * 0x165667b1) ^ seed) & 0xffffffff
	h = ((h ^ (h >> 15)) * 0x2c1b3c6d) & 0xffffffff
	h = ((h ^ (h >> 12)) * 0x297a2d39) & 0xffffffff
	return (h ^ (h >> 15)) / 4294967296.0

static func noise(seed: int, x: float, z: float) -> float:
	var cx := floori(x)
	var cz := floori(z)
	var fx := x - cx
	var fz := z - cz
	fx = fx * fx * (3 - 2 * fx)
	fz = fz * fz * (3 - 2 * fz)
	return lerpf(lerpf(hashed(seed, cx, cz), hashed(seed, cx + 1, cz), fx), lerpf(hashed(seed, cx, cz + 1), hashed(seed, cx + 1, cz + 1), fx), fz)

func camp_distance(x: float, z: float) -> float:
	var least := Exact.hypot(x, z) - clearing
	for one in hangouts: least = minf(least, Exact.hypot(x - one.x, z - one.z) - one.clearing)
	return least

func in_spring(x: float, y: float, z: float) -> float:
	for spring in springs:
		if Exact.hypot(x - spring.x, z - spring.z) < 3.4: return maxf(0, spring.water - y)
	return 0.0

func woods(x: float, z: float) -> float:
	x += shift.x
	z += shift.z
	var wave := sin(x * 0.19 + sin(z * 0.11 + 1) * 1.6) + sin(z * 0.17 + sin(x * 0.14) * 1.5 + 2)
	return smoothstep(woods_from - 0.35, woods_from + 0.45, wave)

func anywhere(random: Callable) -> Point:
	var i := int(random.call() * (squares.size() / 2)) * 2
	var x: float = squares[i] + random.call() * STRIDE
	return Point.new(x, squares[i + 1] + random.call() * STRIDE)

const NONE: Array[Prop] = []
func near(x: float, z: float) -> Array[Prop]: return close.get((floori(x / NEARBY) + 512) * SQUARES + floori(z / NEARBY) + 512, NONE)

func is_blocked(x: float, z: float) -> bool:
	if floor_height(x, z) < -WADE_DEPTH: return true
	return near(x, z).any(func(prop: Prop) -> bool: return prop.kind != &"rail" and Exact.hypot(x - prop.x, z - prop.z) < prop.radius)

class StandinRiver:
	extends River
	func near(x: float, z: float) -> River.Near:
		var least := INF
		var found := River.Near.new()
		for i in range(1, bends.size()):
			var a := bends[i - 1]
			var b := bends[i]
			var dx := b.x - a.x
			var dz := b.z - a.z
			var at := clampf(((x - a.x) * dx + (z - a.z) * dz) / (dx * dx + dz * dz), 0, 1)
			var px := x - a.x - dx * at
			var pz := z - a.z - dz * at
			var square := px * px + pz * pz
			if square >= least: continue
			least = square
			found.distance = sqrt(square) * (-1 if dx * pz - dz * px < 0 else 1)
			found.along = lerpf(a.along, b.along, at)
			found.width = lerpf(a.width, b.width, at)
		return found if least < 24 * 24 else null
	func away(x: float, z: float, _bridges: Array[Point] = []) -> float:
		var one := near(x, z)
		return absf(one.distance) - one.width if one else 24.0
