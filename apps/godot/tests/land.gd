extends SceneTree
## Compares islands with what Pawfire's own code says about them, which `tools/compare/land.ts` wrote down:
## `godot --headless --path . --script tests/land.gd`. With `-- <folder>`, everything in that folder.

const TOLERANCE := 1e-9
const SEASONS: Array[StringName] = [&'winter', &'valentines', &'easter', &'pride', &'halloween', &'christmas', &'newyear']
## What `ask` in land.ts writes about each spot, after x, z and how high someone's feet are there.
const ASKED: Array[String] = [
	'coast_distance', 'beach_height', 'terrain_height', 'floor_height', 'floor_height up to', 'is_deep', 'path_distance',
	'bare_distance', 'on_strand', 'camp_distance', 'woods', 'out_at_sea', 'is_blocked', 'fire_near', 'in_spring', 'near',
	'is_home', 'deck_at', 'river away', 'river banks', 'river distance', 'river along', 'river width', 'surface_at',
	'surface_at prop', 'ceiling_at', 'is_under_roof', 'is_under_tent', 'has_roof_above', 'is_in_fire', 'planks_over',
	'is_reachable', 'can_fly_to', 'has_snow',
]

var _about: Dictionary
var _numbers: PackedFloat64Array
var _name: String
var _failed := 0
var _compared := 0
var _worst := 0.0


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := args[0] if args else 'res://tests/expected'
	for file in DirAccess.get_files_at(folder):
		if not file.begins_with('land-') or not file.ends_with('.bin'): continue
		_read(folder.path_join(file))
		_name = file.get_basename()
		var before := _failed
		_compared = 0
		_worst = 0
		if file == 'land-sums.bin': _check_sums()
		else: _check_land()
		print('%s: %d numbers, %s, off by %s at most' % [
			_name, _compared, 'the same' if _failed == before else 'DIFFERENT', String.num_scientific(_worst),
		])
	print('%d differences' % _failed)
	quit(1 if _failed else 0)


func _read(path: String) -> void:
	var file := FileAccess.open(path, FileAccess.READ)
	var length := file.get_32()
	var bytes := file.get_buffer(file.get_length() - 4).decompress(length, FileAccess.COMPRESSION_GZIP)
	var end := bytes.find(10)
	_about = JSON.parse_string(bytes.slice(0, end).get_string_from_utf8())
	_numbers = bytes.slice(end + 1).to_float64_array()


func _expected(name: String) -> PackedFloat64Array:
	var place: Array = _about.numbers[name]
	return _numbers.slice(int(place[0]), int(place[0] + place[1]))


func _fail(what: String) -> void:
	_failed += 1
	if _failed <= 40: print('%s: %s' % [_name, what])


func _is_same(what: String, found: float, expected: float) -> bool:
	_compared += 1
	var off := absf(found - expected)
	if off <= TOLERANCE:
		_worst = maxf(_worst, off)
		return true
	if found == expected: return true
	_fail('%s is %s instead of %s' % [what, String.num(found, 12), String.num(expected, 12)])
	return false


func _compare(name: String, found: PackedFloat64Array) -> void:
	var expected := _expected(name)
	if found.size() != expected.size():
		_fail('%s has %d numbers instead of %d' % [name, found.size(), expected.size()])
	var wrong := 0
	for i in mini(found.size(), expected.size()):
		if not _is_same('%s %d' % [name, i], found[i], expected[i]): wrong += 1
		if wrong >= 5: return


func _compare_names(name: String, found: Array) -> void:
	var expected: Array = _about[name]
	_compared += expected.size()
	if found.size() != expected.size(): _fail('%s are %s instead of %s' % [name, found, expected])
	for i in mini(found.size(), expected.size()):
		if String(found[i]) == expected[i]: continue
		_fail('%s: %d is %s instead of %s' % [name, i, found[i], expected[i]])
		return


static func _all_props(props: Array[Prop]) -> PackedFloat64Array:
	var all := PackedFloat64Array()
	for one in props: all.append_array([one.x, one.y, one.z, one.rotation, one.scale, one.radius, one.shape])
	return all


func _check_sums() -> void:
	var expected := _expected('exact')
	for k in range(0, expected.size(), 8):
		var x := expected[k]
		var y := expected[k + 1]
		var found: Array[float] = [
			Exact.sin(x), Exact.cos(x), Exact.atan2(y, x), Exact.exp(-absf(x)), Exact.exp(y / 20), Exact.hypot(x, y),
		]
		# These have to be the same to the last digit
		for i in found.size():
			_compared += 1
			if found[i] != expected[k + 2 + i]: _fail('sum %d of %s, %s is off by %s' % [i, x, y, found[i] - expected[k + 2 + i]])
	var rocks := PackedFloat64Array()
	for kind in RockShapes.triangles: rocks.append_array(kind)
	_compare('rocks', rocks)
	for i in _about.kinds.size(): if String(Prop.SEASONAL_KINDS[i]) != _about.kinds[i]: _fail('another kind of the season')
	for kind in Prop.LAND_KINDS + Prop.SEASONAL_KINDS: if not PropKinds.KINDS.has(kind): _fail('nothing known about %s' % kind)


func _check_land() -> void:
	var land := Land.new(StringName(_about.size), int(_about.seed))
	var character: Dictionary = _about.character
	if [String(land.character.shape), String(land.character.woods), String(land.character.hills)] \
		!= [character.shape, character.woods, character.hills]: _fail('another character')
	_check_places(land)
	var kinds := []
	var boards := []
	for prop in land.props:
		kinds.append(prop.kind)
		if prop.kind == &'sign': boards.append(prop.boards.map(
			func(board: Prop.Board) -> Dictionary: return { name = board.name, way = String(board.way) }
		))
	_compare_names('kinds', kinds)
	if JSON.stringify(boards, '', true) != JSON.stringify(_about.boards, '', true):
		_fail('signs say %s instead of %s' % [boards, _about.boards])
	_compare('props', _all_props(land.props))
	var racks := PackedFloat64Array()
	for rack in land.racks: racks.append(land.props.find(rack))
	_compare('racks', racks)
	var extras := Extras.new(land)
	var seasonal: Array[Prop] = []
	for season in SEASONS: seasonal.append_array(extras.in_season(season))
	_compare_names('extraKinds', seasonal.map(func(prop: Prop) -> StringName: return prop.kind))
	_compare('extras', _all_props(seasonal))
	if _about.numbers.has('wholeTerrain'): _check_whole(land)
	_check_points(land)
	var shores := _expected('shores')
	for k in range(0, shores.size(), 4):
		var shore := land.shore_near(shores[k], shores[k + 1])
		_is_same('shore_near x', shore.x, shores[k + 2])
		_is_same('shore_near z', shore.z, shores[k + 3])
	_compare('buoys', _spots_of(land.buoys(7)))
	_check_walks(land, extras)
	_check_throws(land)


static func _spots_of(points: Array) -> PackedFloat64Array:
	var all := PackedFloat64Array()
	for point: Point in points: all.append_array([point.x, point.z])
	return all


func _check_places(land: Land) -> void:
	_compare('bends', _bends_of(land.river))
	var pond := PackedFloat64Array()
	if land.river and land.river.pond: pond.append_array([land.river.pond.x, land.river.pond.z, land.river.pond.radius])
	_compare('pond', pond)
	_compare('decks', _flat(land.decks, ['x', 'z', 'rotation', 'length', 'half', 'top', 'arch']))
	_compare('hangouts', _flat(land.hangouts, ['x', 'z', 'heading', 'clearing']))
	_compare('spots', _flat(land.spots, ['x', 'z', 'heading', 'is_apart']))
	_compare('springs', _flat(land.springs, ['x', 'z', 'water']))
	_compare('fires', _spots_of(land.fires))
	var kind_of := func(one: Point) -> StringName: return one.get('kind')
	_compare_names('hangouts', land.hangouts.map(kind_of))
	_compare_names('spots', land.spots.map(kind_of))
	_compare_names('decks', land.decks.map(kind_of))
	_compare_names('ways', land.ways.map(func(way: Way) -> StringName: return way.to))
	var ways := PackedFloat64Array()
	for way in land.ways:
		ways.append_array([way.half, way.spots.size()])
		ways.append_array(_spots_of(way.spots))
	_compare('ways', ways)
	_compare('camp', [land.spawn.x, land.spawn.z, land.heading, land.area, land.clearing, land.half])
	var winter := [land.winter.snowman, land.winter.tree]
	winter.append_array(land.winter.canes)
	_compare('winter', _spots_of(winter))


static func _bends_of(river: River) -> PackedFloat64Array:
	return _flat(river.bends, ['x', 'z', 'width', 'along', 'turn']) if river else PackedFloat64Array()


static func _flat(things: Array, names: Array[String]) -> PackedFloat64Array:
	var all := PackedFloat64Array()
	for thing: Object in things: for name in names: all.append(float(thing.get(name)))
	return all


## Every corner of the ground, for finding out where a difference comes from.
func _check_whole(land: Land) -> void:
	var fields := {
		wholeCoast = land._coast, wholeBeach = land._beach, wholeTerrain = land._terrain, wholePaths = land._paths,
		wholeBare = land._bare,
	}
	for name: String in fields:
		var field: LandField = fields[name]
		var place: Array = _about.numbers[name]
		var from := int(place[0])
		var wrong := 0
		var most := 0.0
		for i in field.values.size():
			var off := absf(field.corner(i) - _numbers[from + i])
			if off == 0: continue
			wrong += 1
			if wrong <= 3: print('  %s at %s, %s is %s instead of %s' % [
				name, i % field.side * 0.5 - land.half, i / field.side * 0.5 - land.half, field.corner(i), _numbers[from + i],
			])
			most = maxf(most, off)
		print('  %s: %d of %d corners are different, by %s at most' % [name, wrong, field.values.size(), most])
		if most > TOLERANCE: _fail('%s is different' % name)


func _check_points(land: Land) -> void:
	var expected := _expected('points')
	var width := ASKED.size() + 3
	var wrong := {}
	for k in range(0, expected.size(), width):
		var x := expected[k]
		var z := expected[k + 1]
		var y := expected[k + 2]
		var deck := land.deck_at(x, z)
		var near: River.Near = land.river.near(x, z) if land.river else null
		var found: Array[float] = [
			land.coast_distance(x, z), land.beach_height(x, z), land.terrain_height(x, z), land.floor_height(x, z),
			land.floor_height(x, z, y), float(land.is_deep(x, z)), land.path_distance(x, z), land.bare_distance(x, z),
			land.on_strand(x, z), land.camp_distance(x, z), land.woods(x, z), land.out_at_sea(x, z),
			float(land.is_blocked(x, z)), land.fires.find(land.fire_near(x, z)), land.in_spring(x, y, z),
			land.near(x, z).size(), float(land.is_home(Point.new(x, z))), land.decks.find(deck) if deck else -1,
			land.river.away(x, z) if land.river else 1000.0, land.river.banks if land.river else 1000.0,
			near.distance if near else 1000.0, near.along if near else 1000.0, near.width if near else 1000.0,
		]
		for i in found.size():
			if wrong.get(i, 0) >= 3: continue
			if not _is_same('%s at %.3f, %.3f' % [ASKED[i], x, z], found[i], expected[k + 3 + i]): wrong[i] = wrong.get(i, 0) + 1


func _check_walks(_land: Land, _extras: Extras) -> void:
	pass


func _check_throws(_land: Land) -> void:
	pass
