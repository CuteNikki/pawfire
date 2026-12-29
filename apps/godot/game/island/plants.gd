class_name Plants
extends Node3D
# Everything that grows on an island or lies around on it, apart from the trees and the grass: plants.ts of Pawfire, with the same
# spots for all of it.
#
# `await make(...)` finds the spots over many frames. `set_amount` shows only a share of them, and `nature` is which season it is.
# `flowers` are the tops of all flowers, for the bees, and `loose_near` everything that rustles when it's touched.

# How big plants get in each season: spring, summer, fall and winter
const SIZES := {
	&"tulip": Vector4(1, 0, 0, 0),
	&"daisy": Vector4(1, 1, 0.85, 0),
	&"lavender": Vector4(0, 1, 0, 0),
	&"fern": Vector4(0.8, 1, 1, 0),
	&"mushroom": Vector4(0.6, 1, 1.35, 0),
	&"red-mushroom": Vector4(0.6, 1, 1.35, 0),
	&"fallen": Vector4(0, 0, 1, 0),
	&"rose": Vector4(0, 0, 0, 1),
}
# How far away they can be seen, in metres, and from where on only simple shapes
const FAR := {
	&"daisy": 52.0, &"lavender": 52.0, &"tulip": 52.0, &"rose": 52.0, &"bush": 130.0, &"berries": 130.0, &"fern": 52.0,
	&"mushroom": 36.0, &"red-mushroom": 36.0, &"reeds": 70.0, &"pebble": 40.0, &"shell": 34.0, &"star": 34.0, &"fallen": 44.0,
}
const SIMPLE := { &"bush": 24.0, &"berries": 24.0, &"pebble": 10.0 }
const SIMPLE_USUAL := 14.0
# How wide the squares are that flowers are sorted into, in metres: for not all of a field to be close by at once
const FIELD_SQUARE := 14.0
# Everything is counted for an island with this much land, in square metres
const LAND := 5000.0
# The rows of a field of flowers: how far apart, and how far one patch in them is from the next and reaches, in metres
const ROWS := { apart = 1.5, every = 1.15, wide = 0.55, waves = 0.7 }
# How many flowers grow there on a square metre, of each kind
const DENSE := 2.6
# What logs take up: circles along them, and how wide those are, in metres
const LOGS := [-0.75, -0.375, 0.0, 0.375, 0.75]
const LOGS_WIDE := 0.36
# How far around a tree its leaves lie, in metres, and none this close to the fire
const LITTER := { &"oak": 3.4, &"birch": 2.2, &"oldTree": 7.0 }
const CLEARED := 2.0
# What stands there for part of the year is up to this much wider than what players can't walk through, in metres
const STICKS_OUT := 0.5
# How many pebbles lie on a metre of a way
const PEBBLES := 0.5
# Where people sit on the sand and walk into the sea, so many metres around the fire on a beach too
const REEDS_FROM := 6.0

const DAISIES: Array[String] = ["#ffffff", "#ffc4d0", "#ffd98a", "#c9c2ff"]
const LAVENDER: Array[String] = ["#9a80e0", "#b79cf2"]
const LAVENDER_TINTS: Array[String] = ["#ffffff", "#e2ecff", "#ffe4fb"]
const TULIPS: Array[String] = ["#f2596b", "#ffb84d", "#ff9dbb", "#fff3e2", "#b98ae0"]
const ROSES: Array[String] = ["#ffffff", "#ffdbe4", "#f3c3d6"]
const BUSHES := { &"bush": ["#3c8752", "#86c96c"], &"berries": ["#2f7350", "#6bb36a"] }
# How far from the darker to the lighter one the leaves are at least that come off: those outside, which the sun shines on. The dark
# ones are deep inside, or close to the ground.
const OUTSIDE := 0.5
# How far a bush reaches, and how high up the middle of its leaves is, in metres
const BUSH := Vector2(0.5, 0.4)
# Where they are, see `OutOfBranches.Plant`
const BUSH_CROWN := Vector4(0.75, 0, 0.78, 0)
const PEBBLE_COLORS: Array[String] = ["#a9adb2", "#c5b8a4", "#8e9299", "#d8cbb4"]
const SHELLS: Array[String] = ["#ffe3d3", "#fbc9c4", "#fff6ea", "#e8d3ec"]
const STARS: Array[String] = ["#f28a5c", "#ec6f73", "#f2b45c"]
# What rustles is kept in squares this wide, in metres
const SQUARE := 3.0

# A plant that rustles when someone walks through it, and loses petals or leaves. Ferns and reeds lose nothing.
class Loose:
	extends RefCounted
	# 'petal', 'leaf', 'fern' or 'reed'
	var kind: StringName
	var at: Vector3
	var colors: Array
	var radius: float

# All of one kind. What rustles among them has the top of each, how far it reaches, and which of `colors` it has.
class Kind:
	extends RefCounted
	var name: StringName
	var crowd: Crowd
	var loose: StringName
	var tops := PackedVector3Array()
	var reaches := PackedFloat32Array()
	# Only for bushes: which way each is turned
	var turns := PackedFloat32Array()
	var picks := PackedByteArray()
	# The colors of what falls off, for each pick
	var colors: Array = []

var land: Land
var shapes: NatureShapes
var pause: Pause
var giving_way: GivingWay
var room := Room.new()
var kinds: Array[Kind] = []
var flowers := PackedVector3Array()
# Those that are there whatever the player's settings are, for animals to do the same on every screen
var shared_flowers := PackedVector3Array()
var amount := 1.0
var nature := &"summer"
var loose: Dictionary[int, PackedInt32Array] = {}
var materials: Array[ShaderMaterial] = []
var _is_made := false
# Whether there are fallen leaves, or will be soon, and those that are shown, by squares of a metre
var _has_fallen := false
var _leaves: Dictionary[Vector2i, PackedVector3Array] = {}

# `pause` lets a frame pass every now and then
func make(its_land: Land, its_shapes: NatureShapes, its_pause: Pause, its_giving_way: GivingWay) -> void:
	land = its_land
	shapes = its_shapes
	pause = its_pause
	giving_way = its_giving_way
	# So that no two kinds share a bed
	var taken: Array[Beds.Bed] = []
	for spot in land.spots:
		if spot.kind == &"flowers": taken.append(Beds.Bed.new(spot.x, spot.z, Spot.FLOWERS.reach))
	_reserve()
	await _bushes(&"bush", taken)
	await _bushes(&"berries", taken)
	await _mushrooms(&"red-mushroom")
	await _mushrooms(&"mushroom")
	await _daisies(taken)
	await _lavender(taken)
	await _ferns()
	await _reeds()
	await _pebbles()
	await _shells(&"shell")
	await _shells(&"star")
	await _tulips(taken)
	await _roses()
	_is_made = true
	await _let_fall()
	_collect()

# Nothing grows through logs, nor through what else is on the ground
func _reserve() -> void:
	for log in land.props:
		if log.kind != &"log": continue
		for along: float in LOGS:
			var at := log.beside(log.rotation + PI / 2, along * log.scale)
			room.reserve(at.x, at.z, LOGS_WIDE * log.scale)
	for spring in land.springs: room.reserve_round(spring.x, spring.z, Spot.SPRING.radius + Spot.SPRING.shore)
	for spot in land.spots:
		if spot.kind == &"wreck":
			for along: float in [-0.75, -0.25, 0.25, 0.75]:
				var at := spot.beside(spot.heading, along * Spot.WRECK.half)
				room.reserve_round(at.x, at.z, Spot.WRECK.wide)
		elif Spot.STANDS.has(spot.kind): room.reserve_round(spot.x, spot.z, Spot.STANDS[spot.kind].radius)
	for stone in land.props: if stone.kind == &"stone": room.reserve(stone.x, stone.z, stone.radius)

func many(count: float) -> int: return roundi(count * land.area / LAND)

# Whether nothing stands within `margin` metres of a spot, and it's `beyond` as many of any camp and off the ways
func is_free(x: float, z: float, margin: float, beyond := 1.9) -> bool:
	if land.camp_distance(x, z) < beyond or land.is_on_path(x, z, margin): return false
	for prop in land.near(x, z):
		if sqrt((prop.x - x) ** 2 + (prop.z - z) ** 2) <= prop.radius + margin: return false
	return true

# Whether flowers would grow there: on grass, out of the woods
func is_meadow(x: float, y: float, z: float, margin: float) -> bool: return y > 1.2 and land.woods(x, z) < 0.35 and is_free(x, z, margin, 2.4)

func material(shader: String, name: StringName, values := {}) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = ThingPaints.shader(shader)
	if FAR.has(name): made.set_shader_parameter("far", FAR[name])
	if SIZES.has(name): made.set_shader_parameter("sizes", SIZES[name])
	for value: String in values: made.set_shader_parameter(value, values[value])
	materials.append(made)
	return made

func start(name: StringName, whole: ShaderMaterial, square := 28.0) -> Kind:
	var look := Crowd.Look.new()
	look.mesh = shapes.meshes[name]
	look.far = FAR[name]
	look.square = square
	look.whole = whole
	if shapes.meshes.has(name + "-far"):
		look.simple = shapes.meshes[name + "-far"]
		look.simple_from = SIMPLE.get(name, SIMPLE_USUAL)
	var kind := Kind.new()
	kind.name = name
	kind.crowd = Crowd.new(look)
	return kind

func finish(kind: Kind) -> void:
	kind.crowd.finish(giving_way)
	kind.crowd.name = kind.name
	add_child(kind.crowd)
	kinds.append(kind)
	if pause.is_due(): await pause.over()

# Tries spots until there are `count` of them. `put` adds one, or returns false to try another spot.
func scatter(kind: Kind, count: int, put: Callable) -> void:
	if pause.is_due(): await pause.over()
	var left := count * 20
	while left > 0 and kind.crowd.count < count:
		left -= 1
		put.call()
		if left % 8 == 0 and pause.is_due(): await pause.over()
	await finish(kind)

func _bushes(name: StringName, taken: Array[Beds.Bed]) -> void:
	var random := Lots.new(91 if name == &"berries" else 90)
	# Its leaves took the first of them, and its berries
	random.skip(5 * 46 * 4 + (22 * 2 if name == &"berries" else 0))
	var values := { sways = 0.02, gives = 0.17, size = 0.8, steep = 0.3 }
	var kind := start(name, material("bush", name, values))
	var look := kind.crowd.look
	look.clear = material("bush_clear", name, values)
	look.crown = BUSH_CROWN
	for one in [look.whole, look.clear]: SeasonLook.tint(one, SeasonLook.BUSH)
	# Nobody can count the leaves in a shadow
	look.has_shadow = true
	look.caster = look.simple
	kind.loose = &"leaf"
	kind.colors = [BUSHES[name]]
	# Thickets along the edge of the woods
	var is_edge := func(x: float, y: float, z: float) -> bool:
		var depth := land.woods(x, z)
		return y > 1.1 and depth > 0.1 and depth < 0.75 and is_free(x, z, 0.8, 4.4)
	var beds := Beds.new(random)
	await beds.fill(pause, land, many(7 if name == &"berries" else 17), 1.1, 2.2, is_edge, taken)
	await scatter(kind, many(30 if name == &"berries" else 90), func() -> void:
		if not beds.find(): return
		var x := beds.x
		var z := beds.z
		var y := land.terrain_height(x, z)
		# Big in the middle, small around it, and grown into each other
		var middle := 1 - sqrt((beds.bed.x - x) ** 2 + (beds.bed.z - z) ** 2) / beds.bed.radius
		var scale := random.between(0.55, 0.85) + maxf(0, middle) * 0.75
		if y < 1 or not is_free(x, z, 0.6, 3.4) or not room.take(x, z, 0.6 * scale): return
		var turn := random.next() * TAU
		kind.crowd.add(x, y, z, turn, scale, Color.WHITE * random.between(0.9, 1.06))
		kind.turns.append(turn)
		_rustles(kind, Vector3(x, y + BUSH.y * scale, z), BUSH.x * scale))

func _rustles(kind: Kind, top: Vector3, reach := 0.0, pick := 0) -> void:
	kind.tops.append(top)
	kind.reaches.append(reach)
	kind.picks.append(pick)

func _mushrooms(name: StringName) -> void:
	var random := Lots.new(12 if name == &"red-mushroom" else 13)
	var trees: Array[Prop] = []
	for prop in land.props: if prop.kind == &"pine" or prop.kind == &"oak" or prop.kind == &"birch": trees.append(prop)
	if trees.is_empty(): return
	var kind := start(name, material("lying", name))
	kind.crowd.look.has_shadow = true
	kind.crowd.look.caster = kind.crowd.look.simple
	# A few together at the foot of a tree. A list, as functions only get what's in it the way it was.
	var at := { tree = trees[0], left = 0 }
	await scatter(kind, many(80), func() -> void:
		at.left -= 1
		if at.left < 0:
			at.tree = trees[floori(random.next() * trees.size())]
			at.left = floori(random.between(2, 6))
		var tree: Prop = at.tree
		var way := random.between(0, 1.6) + tree.rotation
		var away := tree.radius + random.between(0.1, 0.7)
		var x := tree.x + cos(way) * away
		var z := tree.z + sin(way) * away
		var y := land.terrain_height(x, z) - 0.01
		var scale := random.between(0.7, 1.8)
		if y < 0.9 or not room.take(x, z, 0.13 * scale): return
		var turn := random.next() * TAU
		kind.crowd.add(x, y, z, turn, scale, Color.WHITE * random.between(0.92, 1.05)))

# Every other row of the fields, from the first or the second one on, for flowers that share them with others
class FieldRows:
	extends RefCounted
	# How many flowers there's room for
	var count := 0
	var beds: Beds
	var rows: Dictionary[Beds.Bed, int] = {}

	func _init(random: Lots, land: Land, first: int) -> void:
		beds = Beds.new(random)
		var reach: float = Spot.FLOWERS.reach
		var fields := 0
		for field in land.spots:
			if field.kind != &"flowers": continue
			fields += 1
			var row := first
			while row * ROWS.apart <= reach * 2:
				var across: float = row * ROWS.apart - reach
				var along := -reach
				while along <= reach:
					if sqrt(across * across + along * along) <= reach * random.between(0.86, 1.05):
						var at := field.beside(field.heading, along, across + sin(along * 0.45) * ROWS.waves)
						var bed := Beds.Bed.new(at.x, at.z, ROWS.wide)
						bed.heaps = PackedFloat64Array([at.x, at.z, ROWS.wide])
						beds.add(bed)
						rows[bed] = row / 2
					along += ROWS.every
				row += 2
		count = roundi(fields * reach * reach * PI * DENSE / 2)

	func find() -> bool: return beds.find()
	func row() -> int: return rows[beds.bed]

func _flowers(name: StringName, sways: float, gives: float, size: float, frost := 0.4) -> Kind:
	var kind := start(name, material("flower", name, { sways = sways, gives = gives, size = size, frost = frost }), FIELD_SQUARE)
	kind.loose = &"petal"
	return kind

func _daisies(taken: Array[Beds.Bed]) -> void:
	var random := Lots.new(31)
	var kind := _flowers(&"daisy", 0.3, 0.25, 0.35)
	kind.colors = DAISIES.map(func(one: String) -> Array: return [one])
	var beds := Beds.new(random)
	await beds.fill(pause, land, many(22), 1, 3.6, func(x: float, y: float, z: float) -> bool: return is_meadow(x, y, z, 1), taken)
	var rows := FieldRows.new(random, land, 0)
	var count := many(900) + rows.count
	var tints: Array = DAISIES.map(SeasonLook.linear)
	await scatter(kind, count, func() -> void:
		var x: float
		var z: float
		var bed: Beds.Bed = null
		var row := -1
		# A few grow on their own, anywhere in the grass
		if random.next() < rows.count / float(count) and rows.find():
			x = rows.beds.x
			z = rows.beds.z
			bed = rows.beds.bed
			row = rows.row()
		elif random.next() < 0.12:
			var spot := land.anywhere(random.next)
			x = spot.x
			z = spot.z
		else:
			if not beds.find(): return
			x = beds.x
			z = beds.z
			bed = beds.bed
		var y := land.terrain_height(x, z)
		if y < 1.1 or not is_free(x, z, 0.2, 0.9) or (not bed and land.woods(x, z) > 0.4): return
		var scale := random.between(0.8, 1.35)
		if not room.take(x, z, 0.085 * scale): return
		var turn := random.next() * TAU
		# Every bed has its own color, with a few others in between
		var pick := row
		if row < 0: pick = beds.all.find(bed) if bed and random.next() < 0.8 else floori(random.next() * DAISIES.size())
		pick %= DAISIES.size()
		kind.crowd.add(x, y, z, turn, scale, tints[pick])
		_rustles(kind, Vector3(x, y + 0.27 * scale, z), 0, pick))

func _lavender(taken: Array[Beds.Bed]) -> void:
	var random := Lots.new(58)
	var kind := _flowers(&"lavender", 0.25, 0.3, 0.45)
	kind.colors = [LAVENDER]
	var beds := Beds.new(random)
	await beds.fill(pause, land, many(8), 1.2, 2.4, func(x: float, y: float, z: float) -> bool: return is_meadow(x, y, z, 1.2), taken)
	var rows := FieldRows.new(random, land, 1)
	var count := many(520) + rows.count
	var tints: Array = LAVENDER_TINTS.map(SeasonLook.linear)
	await scatter(kind, count, func() -> void:
		var from := rows.beds if random.next() < rows.count / float(count) else beds
		if not from.find(): return
		var x := from.x
		var z := from.z
		var y := land.terrain_height(x, z)
		if y < 1.1 or not is_free(x, z, 0.3): return
		var scale := random.between(0.85, 1.35)
		if not room.take(x, z, 0.11 * scale): return
		var turn := random.next() * TAU
		kind.crowd.add(x, y, z, turn, scale, tints[floori(random.next() * tints.size())])
		_rustles(kind, Vector3(x, y + 0.44 * scale, z)))

# They come up in spring, each bed in its own color
func _tulips(taken: Array[Beds.Bed]) -> void:
	var random := Lots.new(73)
	var kind := _flowers(&"tulip", 0.2, 0.25, 0.4)
	kind.colors = TULIPS.map(func(one: String) -> Array: return [one])
	var beds := Beds.new(random)
	await beds.fill(pause, land, many(14), 0.7, 1.9, func(x: float, y: float, z: float) -> bool: return is_meadow(x, y, z, 0.8), taken)
	var rows := FieldRows.new(random, land, 1)
	var count := many(460) + rows.count
	var tints: Array = TULIPS.map(SeasonLook.linear)
	await scatter(kind, count, func() -> void:
		var row := -1
		if random.next() < rows.count / float(count) and rows.find(): row = rows.row()
		elif not beds.find(): return
		var from := beds if row < 0 else rows.beds
		var x := from.x
		var z := from.z
		var y := land.terrain_height(x, z)
		if y < 1.1 or not is_free(x, z, 0.2, 0.9): return
		var scale := random.between(0.85, 1.3)
		if not room.take(x, z, 0.07 * scale): return
		var turn := random.next() * TAU
		var pick := row
		if row < 0: pick = beds.all.find(beds.bed) if random.next() < 0.85 else floori(random.next() * TULIPS.size())
		pick %= TULIPS.size()
		kind.crowd.add(x, y, z, turn, scale, tints[pick])
		_rustles(kind, Vector3(x, y + 0.33 * scale, z), 0, pick))

# Christmas roses, the only flowers that bloom in the snow. They grow in the fields where the others are the rest of the year.
func _roses() -> void:
	var random := Lots.new(24)
	var rows := FieldRows.new(random, land, 1)
	var kind := _flowers(&"rose", 0.2, 0.25, 0.35, 0.0)
	kind.colors = ROSES.map(func(one: String) -> Array: return [one])
	var tints: Array = ROSES.map(SeasonLook.linear)
	await scatter(kind, rows.count, func() -> void:
		if not rows.find(): return
		var x := rows.beds.x
		var z := rows.beds.z
		if not is_free(x, z, 0.2, 0.9): return
		var scale := random.between(1, 1.5)
		if not room.take(x, z, 0.09 * scale): return
		var y := land.terrain_height(x, z)
		var turn := random.next() * TAU
		var pick := rows.row() % ROSES.size()
		kind.crowd.add(x, y, z, turn, scale, tints[pick])
		_rustles(kind, Vector3(x, y + 0.27 * scale, z), 0, pick))

func _ferns() -> void:
	var random := Lots.new(64)
	var look := material("leaves", &"fern", { sways = 0.12, gives = 0.24, size = 0.45, frost = 0.5 })
	SeasonLook.tint(look, SeasonLook.FERN)
	var kind := start(&"fern", look)
	kind.loose = &"fern"
	kind.colors = [[]]
	# In the shade of the trees
	var beds := Beds.new(random)
	await beds.fill(pause, land, many(26), 0.9, 2, func(x: float, y: float, z: float) -> bool: return y > 1.1 and land.woods(x, z) > 0.6 and is_free(x, z, 0.3))
	var dark := SeasonLook.linear("#5d9f58")
	var light := SeasonLook.linear("#86b957")
	await scatter(kind, many(280), func() -> void:
		if not beds.find(): return
		var x := beds.x
		var z := beds.z
		var y := land.terrain_height(x, z)
		if y < 1 or not is_free(x, z, 0.2): return
		var scale := random.between(0.7, 1.35)
		if not room.take(x, z, 0.27 * scale): return
		var turn := random.next() * TAU
		kind.crowd.add(x, y, z, turn, scale, dark.lerp(light, random.next()))
		_rustles(kind, Vector3(x, y + 0.3 * scale, z), 0.4 * scale))

# Whether a spot is in the river, or close to its water
func is_at_river(x: float, z: float) -> bool: return land.coast_distance(x, z) < -5 and land.river != null and land.river.away(x, z) < 1

# Whether a spot is under a dock or a bridge, or within `margin` metres of one
func is_at_deck(x: float, z: float, margin: float) -> bool:
	for deck in land.decks:
		var dx := x - deck.x
		var dz := z - deck.z
		var along := dx * deck.ahead + dz * deck.aside
		if along > -margin and along < deck.length + margin and absf(dx * deck.aside - dz * deck.ahead) < deck.half + margin: return true
	return false

func _reeds() -> void:
	var random := Lots.new(45)
	var look := material("leaves", &"reeds", { sways = 0.09, gives = 0.36, size = 0.95, frost = 0.45 })
	SeasonLook.tint(look, SeasonLook.REEDS)
	var kind := start(&"reeds", look)
	kind.loose = &"reed"
	kind.colors = [[]]
	# At the river they stand in the water too. Docks and bridges stay free of them, and where people walk into the sea.
	var fits := func(x: float, y: float, z: float, least: float, most: float) -> bool:
		return (y < most and y > (-0.35 if is_at_river(x, z) else least) and not is_at_deck(x, z, 2) and not land.is_on_path(x, z, 0.5)
			and land.on_strand(x, z) <= 0 and land.camp_distance(x, z) >= REEDS_FROM)
	var beds := Beds.new(random)
	await beds.fill(pause, land, many(13), 1, 2.2, func(x: float, y: float, z: float) -> bool: return fits.call(x, y, z, 0.1, 0.4))
	await scatter(kind, many(180), func() -> void:
		if not beds.find(): return
		var x := beds.x
		var z := beds.z
		var y := land.terrain_height(x, z)
		if not fits.call(x, y, z, 0.02, 0.5) or not room.take(x, z, 0.15): return
		var scale := random.between(0.8, 1.3)
		var turn := random.next() * TAU
		kind.crowd.add(x, y, z, turn, scale, Color.WHITE * random.between(0.92, 1.08))
		_rustles(kind, Vector3(x, y + 0.4 * scale, z), 0.15 * scale))

# A spot for every metre of the ways, only once where several of them are the same
func _along_ways() -> Array[Point]:
	var found: Array[Point] = []
	var squares: Dictionary[Vector2i, Array] = {}
	for way in land.ways:
		var fresh: Array[Point] = []
		var left := 0.0
		for i in range(1, way.spots.size()):
			var from := way.spots[i - 1]
			var to := way.spots[i]
			var long := from.distance_to(to)
			while left < long:
				var at := Point.new(from.x + (to.x - from.x) * left / long, from.z + (to.z - from.z) * left / long)
				var is_new := true
				for dx in range(-1, 2):
					for dz in range(-1, 2):
						for other: Point in squares.get(Vector2i(floori(at.x) + dx, floori(at.z) + dz), []): if other.distance_to(at) <= 1: is_new = false
				if is_new: fresh.append(at)
				left += 1
			left -= long
		for at in fresh:
			var square := Vector2i(floori(at.x), floori(at.z))
			if not squares.has(square): squares[square] = []
			squares[square].append(at)
		found.append_array(fresh)
	return found

# Whether nothing stands at a spot for part of the year, which leaves and pebbles would stick out of
func _is_left_free() -> Callable:
	var standing: Array[Prop] = []
	if Here.extras:
		for season: StringName in SeasonLook.SEASONS: standing.append_array(Here.extras.in_season(season))
	return func(x: float, z: float) -> bool:
		for prop in standing: if sqrt((prop.x - x) ** 2 + (prop.z - z) ** 2) <= prop.radius + STICKS_OUT: return false
		return true

func _pebbles() -> void:
	var is_unused := _is_left_free()
	var random := Lots.new(23)
	var kind := start(&"pebble", material("lying", &"pebble"))
	var beds := Beds.new(random)
	await beds.fill(pause, land, many(34), 0.4, 1.3, func(_x: float, y: float, _z: float) -> bool: return y > 0.05 and y < 0.95)
	var along := _along_ways()
	var bends: Array = land.river.bends if land.river else []
	# All along the ways, more of them at their sides, where nobody walks. A few in the camp, towards its edge. On the beach. And the
	# bed of the river is full of them.
	var left := PackedInt32Array([roundi(along.size() * PEBBLES), roundi(26 * land.clearing / 6.6), many(170), roundi((land.river.length if land.river else 0.0) * 3)])
	var lefts := [left]
	var find := func(which: int) -> Point:
		match which:
			0:
				if along.is_empty(): return null
				var middle := along[floori(random.next() * along.size())]
				var x := middle.x + random.between(-1.6, 1.6)
				var z := middle.z + random.between(-1.6, 1.6)
				var bare := land.bare_distance(x, z)
				if bare > -0.1 or land.camp_distance(x, z) < 0 or land.deck_at(x, z): return null
				return Point.new(x, z) if random.next() < (1.0 if bare > -0.6 else 0.3) else null
			1:
				var turn := random.next() * TAU
				var away := land.clearing * pow(random.next(), 0.35)
				return Point.new(cos(turn) * away, sin(turn) * away)
			2:
				if not beds.find(): return null
				var y := land.terrain_height(beds.x, beds.z)
				return Point.new(beds.x, beds.z) if y > 0.05 and y < 0.95 else null
			_:
				if bends.is_empty(): return null
				var bend: River.Bend = bends[floori(random.next() * bends.size())]
				var ahead := random.between(-1.5, 1.5)
				var at := bend.beside(bend.turn, ahead, random.between(-1, 1) * (bend.width + 0.5))
				return at if land.coast_distance(at.x, at.z) < -4 else null
	var tints: Array = PEBBLE_COLORS.map(SeasonLook.linear)
	await scatter(kind, left[0] + left[1] + left[2] + left[3], func() -> void:
		var which := floori(random.next() * 4)
		if lefts[0][which] <= 0: return
		var spot: Point = find.call(which)
		if not spot: return
		for prop in land.near(spot.x, spot.z): if prop.distance_to(spot) <= prop.radius + 0.25: return
		var size := random.between(0.035, 0.12) * (1.6 if which == 3 else 1.0)
		if not is_unused.call(spot.x, spot.z) or not room.take(spot.x, spot.z, size): return
		var turn := random.next() * TAU
		lefts[0][which] -= 1
		kind.crowd.add(spot.x, land.terrain_height(spot.x, spot.z) - 0.01, spot.z, turn, size, tints[floori(random.next() * tints.size())]))

func _shells(name: StringName) -> void:
	var random := Lots.new(17 if name == &"star" else 16)
	var kind := start(name, material("shell", name))
	var tints: Array = (STARS if name == &"star" else SHELLS).map(SeasonLook.linear)
	await scatter(kind, many(22 if name == &"star" else 70), func() -> void:
		var spot := land.anywhere(random.next)
		var y := land.terrain_height(spot.x, spot.z)
		if y < 0.06 or y > 0.75 or land.coast_distance(spot.x, spot.z) < -14 or not room.take(spot.x, spot.z, 0.15): return
		var turn := random.next() * TAU
		var size := random.between(0.8, 1.5)
		kind.crowd.add(spot.x, y, spot.z, turn, size, tints[floori(random.next() * tints.size())]))

# Leaves on the ground in fall, most of them under the trees they came from
func _fallen() -> void:
	var random := Lots.new(88)
	var kind := start(&"fallen", material("fallen", &"fallen"))
	var trees: Array[Prop] = []
	for prop in land.props: if LITTER.has(prop.kind): trees.append(prop)
	var is_unused := _is_left_free()
	var golden: Array = SeasonLook.GOLDEN.map(SeasonLook.linear)
	var leaves: Array = SeasonLook.FALL_LEAVES.map(SeasonLook.linear)
	await scatter(kind, many(2600), func() -> void:
		var tree: Prop = trees[floori(random.next() * trees.size())] if random.next() < 0.62 and trees else null
		var reach: float = LITTER[tree.kind] * tree.scale if tree else 0.0
		var way := random.next() * TAU
		var away := reach * sqrt(random.next())
		var spot := Point.new(tree.x + cos(way) * away, tree.z + sin(way) * away) if tree else land.anywhere(random.next)
		var x := spot.x
		var z := spot.z
		var y := land.terrain_height(x, z)
		if y < 0.5 or sqrt(x * x + z * z) < CLEARED or land.deck_at(x, z): return
		if Roofs.is_under(land, x, z, 0.05) or land.in_spring(x, y, z) > 0 or not is_unused.call(x, z): return
		var up := random.between(0.025, 0.05)
		var turn := random.next() * TAU
		var size := random.between(0.7, 1.3)
		var color: Color = SeasonLook.drawn(golden if tree.kind == &"birch" else leaves, tree.x, tree.z) if tree else leaves[floori(random.next() * leaves.size())]
		color *= random.between(0.82, 1.08)
		kind.crowd.add(x, y + up, z, turn, size, color)
		kind.tops.append(Vector3(x, y + up, z)))

# The shared ones of another season than the one that's shown
func flowers_in(its_nature: StringName) -> PackedVector3Array:
	var found := PackedVector3Array()
	for kind in kinds:
		if kind.loose != &"petal" or SIZES[kind.name][SeasonLook.NATURES.find(its_nature)] == 0: continue
		found.append_array(kind.tops.slice(0, roundi(kind.tops.size() * (Nature.SHARES[&"few"] as float))))
	return found

# Shows only this share of them, from 0 to 1
func set_amount(share: float) -> void:
	if amount == share: return
	amount = share
	_collect()

# Lets go of what doesn't grow in this season. How big things get is up to their shaders.
func set_nature(its_nature: StringName) -> void:
	if its_nature == nature: return
	nature = its_nature
	if not _is_made: return
	await _let_fall()
	_collect()

# Nobody needs fallen leaves the rest of the year, and there are thousands of them
func _let_fall() -> void:
	if nature != &"fall" or _has_fallen: return
	_has_fallen = true
	await _fallen()

func _collect() -> void:
	if not _is_made: return
	loose.clear()
	_leaves.clear()
	var blooming := PackedVector3Array()
	var always := PackedVector3Array()
	for number in kinds.size():
		var kind := kinds[number]
		kind.crowd.set_share(amount)
		var size: float = SIZES[kind.name][SeasonLook.NATURES.find(nature)] if SIZES.has(kind.name) else 1.0
		kind.crowd.visible = size > 0
		if size > 0 and kind.name == &"fallen": _sort_leaves(kind.tops.slice(0, roundi(kind.tops.size() * amount)))
		if size == 0 or not kind.loose: continue
		var shown := roundi(kind.tops.size() * amount)
		for i in shown:
			var square := Vector2i(floori(kind.tops[i].x / SQUARE), floori(kind.tops[i].z / SQUARE))
			var key := square.x * 4096 + square.y
			if not loose.has(key): loose[key] = PackedInt32Array()
			loose[key].append((number << 20) | i)
		if kind.loose != &"petal": continue
		blooming.append_array(kind.tops.slice(0, shown))
		always.append_array(kind.tops.slice(0, roundi(kind.tops.size() * (Nature.SHARES[&"few"] as float))))
	# Without any flowers the bees sleep, and need to know where
	if blooming: flowers = blooming
	if always: shared_flowers = always

func _sort_leaves(tops: PackedVector3Array) -> void:
	for top in tops:
		var square := Vector2i(floori(top.x), floori(top.z))
		if not _leaves.has(square): _leaves[square] = PackedVector3Array()
		_leaves[square].append(top)

# How many fallen leaves lie within so many metres of a spot on the ground
func leaves_near(at: Vector3, reach: float) -> int:
	if not _leaves: return 0
	var found := 0
	for x in range(floori(at.x - reach), floori(at.x + reach) + 1):
		for z in range(floori(at.z - reach), floori(at.z + reach) + 1):
			for leaf: Vector3 in _leaves.get(Vector2i(x, z), PackedVector3Array()): if leaf.distance_squared_to(at) < reach * reach: found += 1
	return found

# All of the bushes. The same whatever the settings are.
func bushes() -> Array[Prop]: return _first_bushes(1.0)

# The color of a leaf that comes off a bush, as the bush itself has it in this season. `lot` is which of its leaves, from 0 to 1.
static func leaf_color(greens: Array, lot: float, x: float, z: float) -> Color:
	var green := SeasonLook.linear(greens[0]).lerp(SeasonLook.linear(greens[1]), lerpf(OUTSIDE, 1.0, lot))
	return SeasonLook.in_season(green, SeasonLook.BUSH, x, z)

# Those that are there whatever the player's settings are
func shared_bushes() -> Array[Prop]: return _first_bushes(Nature.SHARES[&"few"])

func _first_bushes(share: float) -> Array[Prop]:
	var found: Array[Prop] = []
	for kind in kinds:
		for i in roundi(kind.turns.size() * share):
			var top := kind.tops[i]
			var scale := kind.reaches[i] / BUSH.x
			found.append(Prop.make(kind.name, top.x, top.y - BUSH.y * scale, top.z, kind.reaches[i], kind.turns[i], scale))
	return found

# What rustles when it's touched, close to a spot
func loose_near(x: float, z: float) -> Array[Loose]:
	var found: Array[Loose] = []
	var middle := floori(x / SQUARE) * 4096 + floori(z / SQUARE)
	for across: int in [-4096, 0, 4096]:
		for along in range(-1, 2):
			for id: int in loose.get(middle + across + along, []):
				var kind := kinds[id >> 20]
				var i := id & 0xfffff
				var one := Loose.new()
				one.kind = kind.loose
				one.at = kind.tops[i]
				one.radius = kind.reaches[i]
				one.colors = kind.colors[kind.picks[i]]
				found.append(one)
	return found
