class_name LandFile
extends RefCounted
## Islands that were grown beforehand, for everyone's camp to be there at once. `tools/bakery/land.gd` writes them, and
## `tests/land.gd` checks that they are still what grows out of their seed.

const FOLDER := 'res://made/land'
## How far the coast is only matters for looks and sounds once an island is there. In these steps it takes less than half of the room.
const COAST_STEP := 1.0 / 32


static func path_of(size: StringName, seed: int) -> String:
	return '%s/%s-%d.bytes' % [FOLDER, size, seed]


## Null if there is none for that island.
static func read(size: StringName, seed: int) -> Land:
	var path := path_of(size, seed)
	if not FileAccess.file_exists(path): return null
	var file := FileAccess.open(path, FileAccess.READ)
	var length := file.get_32()
	var bytes := file.get_buffer(file.get_length() - file.get_position())
	return _open(size, seed, bytes_to_var(bytes.decompress(length, FileAccess.COMPRESSION_ZSTD)))


static func write(land: Land) -> void:
	var bytes := var_to_bytes(_pack(land))
	var file := FileAccess.open(path_of(land.size, land.seed), FileAccess.WRITE)
	file.store_32(bytes.size())
	file.store_buffer(bytes.compress(FileAccess.COMPRESSION_ZSTD))


static func _pack(land: Land) -> Dictionary:
	var ground := land.terrain_corners()
	var coast := PackedFloat32Array()
	var beach := PackedFloat32Array()
	for i in ground.size():
		coast.append(snappedf(land._coast.corner(i), COAST_STEP))
		# Most of it is the same as the ground, which takes no room
		var height := land._beach.corner(i)
		beach.append(NAN if height == ground[i] else height)
	var kinds: Array[StringName] = []
	var numbers := PackedFloat64Array()
	var boards := []
	for prop in land.props:
		kinds.append(prop.kind)
		numbers.append_array([prop.x, prop.y, prop.z, prop.rotation, prop.scale, prop.radius, prop.shape])
		boards.append(prop.boards.map(func(board: Prop.Board) -> Array: return [board.name, board.way]))
	var bends := PackedFloat64Array()
	if land.river: for one in land.river.bends: bends.append_array([one.x, one.z, one.width, one.along, one.turn])
	return {
		coast = coast,
		beach = beach,
		ground = ground,
		bare = land.bare_corners(),
		strand = _pack_points([land._beach.strand] if land._beach.strand else []),
		about = [land.spawn.x, land.spawn.z, land.heading, land.area, land._shift.x, land._shift.z, land._woods_from],
		character = [land.character.shape, land.character.woods, land.character.hills],
		bends = bends,
		pond = [land.river.pond.x, land.river.pond.z, land.river.pond.radius] if land.river and land.river.pond else [],
		noise = land.river._noise_seed if land.river else 0,
		crossings = _pack_points(land._beach.crossings),
		decks = land.decks.map(func(one: Deck) -> Array: return [one.kind, one.x, one.z, one.rotation, one.length]),
		ways = land.ways.map(func(one: Way) -> Array: return [one.to, _pack_points(one.spots), one.half]),
		hangouts = land.hangouts.map(func(one: Hangout) -> Array: return [one.kind, one.x, one.z, one.heading]),
		spots = land.spots.map(func(one: Spot) -> Array: return [one.kind, one.x, one.z, one.heading, one.is_apart]),
		springs = land.springs.map(func(one: Spring) -> Array: return [one.x, one.z, one.water]),
		winter = _pack_points([land.winter.snowman, land.winter.tree] + land.winter.canes),
		kinds = kinds,
		props = numbers,
		boards = boards,
		racks = land.racks.map(func(one: Prop) -> int: return land.props.find(one)),
		squares = land._squares,
		sides = land._outline._sides,
		inner = land._outline._inner,
	}


static func _pack_points(points: Array) -> PackedFloat64Array:
	var numbers := PackedFloat64Array()
	for point: Point in points: numbers.append_array([point.x, point.z])
	return numbers


static func _points(numbers: PackedFloat64Array) -> Array[Point]:
	var points: Array[Point] = []
	for i in range(0, numbers.size(), 2): points.append(Point.new(numbers[i], numbers[i + 1]))
	return points


static func _open(size: StringName, seed: int, kept: Dictionary) -> Land:
	var land := Land.new(size, seed, false)
	var about: Array = kept.about
	land.spawn = Point.new(about[0], about[1])
	land.heading = about[2]
	land.area = about[3]
	land._shift = Point.new(about[4], about[5])
	land._woods_from = about[6]
	land.character = Land.Character.new()
	land.character.shape = kept.character[0]
	land.character.woods = kept.character[1]
	land.character.hills = kept.character[2]
	if kept.bends: land.river = _river_of(kept)

	for one: Array in kept.decks: land.decks.append(Deck.make(one[0], Point.new(one[1], one[2]), one[3], one[4]))
	for one: Array in kept.ways: land.ways.append(Way.new(one[0], _points(one[1]), one[2]))
	for one: Array in kept.hangouts: land.hangouts.append(Hangout.make(one[0], Point.new(one[1], one[2]), one[3]))
	for one: Array in kept.spots: land.spots.append(Spot.make(one[0], Point.new(one[1], one[2]), one[3], one[4]))
	for one: Array in kept.springs: land.springs.append(Spring.new(one[0], one[1], one[2]))
	land.fires.append(Point.new())
	land.fires.append_array(land.hangouts)
	var winter := _points(kept.winter)
	land.winter = Land.Winter.new()
	land.winter.snowman = winter[0]
	land.winter.tree = winter[1]
	land.winter.canes = winter.slice(2)

	land._coast = LandCoast.new(null, land._plan, land.character.shape)
	land._coast.values = kept.coast
	land._beach = LandBeach.new(land._coast, land.river, land._plan, land._shift, seed)
	land._beach.values = kept.beach
	land._beach.crossings = _points(kept.crossings)
	if kept.strand: land._beach.strand = _points(kept.strand)[0]
	land._terrain = LandTerrain.new(land._beach)
	land._terrain.values = kept.ground
	land._beach.ground = land._terrain
	land._paths = LandPaths.new(land.half, land.ways)
	land._bare = LandBare.new(land, land._paths, seed + LandMaker.BARE_SEED)
	land._bare.picture = kept.bare
	land._painted = land._rows()
	land._outline = LandOutline.new([])
	land._outline._sides = kept.sides
	land._outline._inner = kept.inner
	land._squares = kept.squares
	land._find_planks()

	var numbers: PackedFloat64Array = kept.props
	for i in kept.kinds.size():
		var k: int = i * 7
		var prop := Prop.make(
			kept.kinds[i], numbers[k], numbers[k + 1], numbers[k + 2], numbers[k + 5], numbers[k + 3], numbers[k + 4],
			int(numbers[k + 6])
		)
		for board: Array in kept.boards[i]: prop.boards.append(Prop.Board.new(board[0], board[1]))
		land.props.append(prop)
	land._sort_props()
	for i: int in kept.racks: land.racks.append(land.props[i])
	return land


static func _river_of(kept: Dictionary) -> River:
	var bends: Array[River.Bend] = []
	var numbers: PackedFloat64Array = kept.bends
	for k in range(0, numbers.size(), 5):
		var bend := River.Bend.new(numbers[k], numbers[k + 1])
		bend.width = numbers[k + 2]
		bend.along = numbers[k + 3]
		bend.turn = numbers[k + 4]
		bends.append(bend)
	var pond: River.Pond = null
	if kept.pond:
		pond = River.Pond.new(kept.pond[0], kept.pond[1])
		pond.radius = kept.pond[2]
	return River.new(bends, pond, kept.noise)
