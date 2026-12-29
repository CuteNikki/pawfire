class_name IslandMap
extends SubViewport
# A map of an island with north up, drawn once: the ground by a shader out of a few numbers for each square metre, and what stands
# there on top of it. Its texture is the picture.

# How wide it is in pixels, and once someone looks at it more closely
const PIXELS := 720
const FINE_PIXELS := 2160
# How many metres it is from one of those numbers to the next, and between those about how far the coast is
const APART := 1.0
const COAST_APART := 4.0
# There's only deep water this far from the coast, in metres
const FAR_OUT := 14.0
# Heights and distances further than this look the same as this
const MOST := 30.0
const MOST_SPOTS := 8
# A lot is a fraction next to a whole number, so it has to stay below the next one
const MOST_LOT := 0.99
# How long working out the numbers may take in a frame, in ms
const WORKS := 6.0

const PINE: Array[Color] = [Color("#2f6b4a"), Color("#4d9160")]
const OAK: Array[Color] = [Color("#4b8a45"), Color("#86bf5f")]
const BIRCH: Array[Color] = [Color("#8fb04c"), Color("#cfe07c")]
const LIGHTHOUSE: Array[Color] = [Color("#d14b3f"), Color("#fff3e0")]
const STONE: Array[Color] = [Color("#4f5566"), Color("#8b90a3")]
const ROCK: Array[Color] = [Color("#7d838c"), Color("#a9aeb5")]
const TENT: Array[Color] = [Color("#a8503c"), Color("#ead6aa")]
const WOOD: Array[Color] = [Color("#6f482c"), Color("#b98352")]
const FIRE: Array[Color] = [Color("#e8622c"), Color("#ffc84a")]
# Roofs from above: the side in the shadow and the one in the light
const ROOFS := {
	&"hut": [Color("#8f4a36"), Color("#b0614a")], &"long": [Color("#4d6653"), Color("#66846c")], &"round": [Color("#c49a4c"), Color("#e2bb68")],
	&"mushroom": [Color("#b03f33"), Color("#cf5344")], &"boat": [Color("#3f7779"), Color("#57989a")],
}
# How wide each round thing is and its colors. All but the first three are as big as they are.
const SCALED := { &"pine": [1.5, PINE], &"oak": [2.0, OAK], &"birch": [1.1, BIRCH], &"rock": [0.95, ROCK] }
const ROUND := { &"oldTree": [4.6, OAK], &"stone": [0.8, STONE], &"lighthouse": [2.1, LIGHTHOUSE], &"campfire": [1.5, FIRE] }

# How many numbers a shape has, and which there are: see `island_things.gdshader`
const SHAPE := 16
enum { DISC, HALF_DISC, BOX }
# What the seasons do to it, by the shader: nothing, only snow on top, or as it is for each kind of tree
enum { STAYS, SNOWY, OAK_LIKE, BIRCH_LIKE, OLD_TREE_LIKE }
const IN_SEASON := {
	&"pine": SNOWY, &"oak": OAK_LIKE, &"birch": BIRCH_LIKE, &"oldTree": OLD_TREE_LIKE, &"rock": SNOWY, &"stone": SNOWY, &"log": SNOWY, &"wreck": SNOWY,
	&"tent": SNOWY, &"shelter": SNOWY,
}

var land: Land
# What the island around the player is drawn with, which knows all of it already
var _maps: GroundMaps
var _ground := ColorRect.new()
var _things := MultiMeshInstance2D.new()
# All shapes on it, one after the other as a MultiMesh keeps them: see `_shape`
var _shapes: PackedFloat32Array = []
var _stands := Transform2D.IDENTITY
# What the seasons do to what's drawn next, for the part of it in the shade
var _about := 0.0
# How many pixels a metre is. Everything is drawn in pixels, as edges are only smooth over one of them then.
var _share := 1.0

func _init(its_land: Land, maps: GroundMaps = null) -> void:
	land = its_land
	_maps = maps
	disable_3d = true
	render_target_update_mode = UPDATE_DISABLED
	add_child(_ground)
	# As one draw: with a shape of its own for each tree they were thousands of buffers, which is too much for phones
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://game/pictures/island_things.gdshader")
	_things.material = paint
	_things.multimesh = MultiMesh.new()
	_things.multimesh.transform_format = MultiMesh.TRANSFORM_2D
	_things.multimesh.use_colors = true
	_things.multimesh.use_custom_data = true
	_things.multimesh.mesh = QuadMesh.new()
	(_things.multimesh.mesh as QuadMesh).size = Vector2(2, 2)
	add_child(_things)
	_fit(PIXELS)

func _fit(pixels: int) -> void:
	size = Vector2i(pixels, pixels)
	_ground.size = size
	_share = pixels / (land.half * 2)
	_things.position = Vector2(size) / 2.0
	_shapes.clear()
	_draw_things()
	@warning_ignore("integer_division")
	_things.multimesh.instance_count = _shapes.size() / SHAPE
	_things.multimesh.buffer = _shapes
	_shapes.clear()

# Draws it once more, sharp enough to get closer to
func sharpen(on: bool) -> void:
	var pixels := FINE_PIXELS if on else PIXELS
	if size.x == pixels: return
	_fit(pixels)
	render_target_update_mode = UPDATE_ONCE

# The season is another one, which the shaders see by themselves
func draw_again() -> void: render_target_update_mode = UPDATE_ONCE
# It's about to be, which is only drawn while the map is seen
func turn_along() -> void: render_target_update_mode = UPDATE_WHEN_VISIBLE

# So many numbers in a row, from one edge to the other
func _count(apart: float) -> int: return ceili(land.half * 2 / apart) + 1

static func _picture(numbers: PackedFloat32Array, count: int, format: Image.Format, halves: Image.Format) -> ImageTexture:
	var picture := Image.create_from_data(count, count, false, format, numbers.to_byte_array())
	# Those with halves are the finest that every browser smooths
	picture.convert(halves)
	return ImageTexture.create_from_image(picture)

func make() -> void:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://game/pictures/island_map.gdshader")
	var pause := Pause.new(WORKS)
	var coarse := _count(COAST_APART)
	var coast := PackedFloat32Array()
	coast.resize(coarse * coarse)
	for i in coast.size():
		coast[i] = clampf(land.coast_distance((i % coarse) * COAST_APART - land.half, (i / coarse) * COAST_APART - land.half), -MOST, MOST)
		if pause.is_due(): await pause.over()
	paint.set_shader_parameter(&"coast", _picture(coast, coarse, Image.FORMAT_RF, Image.FORMAT_RH))
	if _maps:
		paint.set_shader_parameter(&"heights", _maps.smooth_heights)
		paint.set_shader_parameter(&"about", _maps.about)
	else:
		var count := _count(APART)
		var heights := PackedFloat32Array()
		var about := PackedFloat32Array()
		heights.resize(count * count)
		heights.fill(-MOST)
		about.resize(count * count * 4)
		for row in count:
			var z := row * APART - land.half
			var coast_row := roundi(row * APART / COAST_APART) * coarse
			for column in count:
				if coast[coast_row + roundi(column * APART / COAST_APART)] > FAR_OUT: continue
				var x := column * APART - land.half
				var height := land.terrain_height(x, z)
				var i := row * count + column
				heights[i] = clampf(height, -MOST, MOST)
				# As in `GroundMaps`: the third is how deep in the woods it is, and the last how far it is to bare ground
				if height > 0:
					about[i * 4 + 2] = land.woods(x, z)
					about[i * 4 + 3] = clampf(land.bare_distance(x, z), -MOST, MOST)
				else: about[i * 4 + 3] = MOST
			if pause.is_due(): await pause.over()
		paint.set_shader_parameter(&"heights", _picture(heights, count, Image.FORMAT_RF, Image.FORMAT_RH))
		paint.set_shader_parameter(&"about", _picture(about, count, Image.FORMAT_RGBAF, Image.FORMAT_RGBAH))
	paint.set_shader_parameter(&"across", land.half * 2)
	var blooms := land.spots.filter(func(spot: Spot) -> bool: return spot.kind == &"flowers").map(func(spot: Spot) -> Vector3: return Vector3(spot.x, spot.z, Spot.FLOWERS.reach))
	var water := land.springs.map(func(spring: Spring) -> Vector3: return Vector3(spring.x, spring.z, Spot.SPRING.radius))
	paint.set_shader_parameter(&"flower_count", mini(MOST_SPOTS, blooms.size()))
	paint.set_shader_parameter(&"flowers", PackedVector3Array(blooms.slice(0, MOST_SPOTS)))
	paint.set_shader_parameter(&"spring_count", mini(MOST_SPOTS, water.size()))
	paint.set_shader_parameter(&"springs", PackedVector3Array(water.slice(0, MOST_SPOTS)))
	_ground.material = paint
	render_target_update_mode = UPDATE_ONCE

# --- Given in metres, around the fire

static func _flat(at: Point) -> Vector2: return Vector2(at.x, at.z)

func _round(at: Vector2, radius: float, colors: Array) -> void:
	_disc(at, radius, colors[0])
	_disc(at - Vector2(0.22, 0.26) * radius, radius * 0.62, colors[1], true)

# Puts a shape around a point, as far to each side as that, with the numbers in the order MultiMesh has them in: where it is, its color, and
# what the shader wants to know
func _shape(kind: int, at: Vector2, reach: Vector2, color: Color, turned := 0.0, is_light := false) -> void:
	var to := _stands * Transform2D(turned, at)
	_shapes.append_array([
		to.x.x, to.y.x, 0.0, to.origin.x * _share, to.x.y, to.y.y, 0.0, to.origin.y * _share, color.r, color.g, color.b, color.a,
		kind, reach.x * _share, reach.y * _share, _about + float(is_light),
	])

func _disc(at: Vector2, radius: float, color: Color, is_light := false) -> void: _shape(DISC, at, Vector2(radius, radius), color, 0.0, is_light)

func _box(from: Vector2, room: Vector2, color: Color, is_light := false) -> void: _shape(BOX, from + room / 2, room / 2, color, 0.0, is_light)

# Has everything be seen from there, until it's back at the fire
func _stand(at := Vector2.ZERO, turned := 0.0) -> void: _stands = Transform2D(turned, at)

# From one end to the other, as wide as it is
func _bar(from: Vector2, to: Vector2, wide: float, color: Color, is_round := true, is_light := false) -> void:
	_shape(BOX, (from + to) / 2, Vector2(from.distance_to(to), wide) / 2, color, (to - from).angle(), is_light)
	if is_round: for end: Vector2 in [from, to]: _disc(end, wide / 2, color, is_light)

func _draw_things() -> void:
	_about = SNOWY * 2
	for deck in land.decks:
		var end := _flat(deck.beside(deck.rotation, deck.length))
		_bar(_flat(deck), end, deck.half * 2 + 0.9, WOOD[0], false)
		_bar(_flat(deck), end, deck.half * 2, WOOD[1], false, true)
	# Those in the back first
	var props := land.props.duplicate()
	props.sort_custom(func(a: Prop, b: Prop) -> bool: return a.z < b.z)
	for prop: Prop in props:
		var at := _flat(prop)
		_about = IN_SEASON.get(prop.kind, STAYS) * 2 + minf(SeasonLook.lot_of(prop.x, prop.z), MOST_LOT)
		if SCALED.has(prop.kind): _round(at, SCALED[prop.kind][0] * prop.scale, SCALED[prop.kind][1])
		elif ROUND.has(prop.kind): _round(at, ROUND[prop.kind][0], ROUND[prop.kind][1])
		else:
			match prop.kind:
				&"log": _bar(_flat(prop.beside(prop.rotation, 0, -0.9)), _flat(prop.beside(prop.rotation, 0, 0.9)), 0.9, WOOD[0], true, true)
				&"wreck":
					var ends: Array[Vector2] = [_flat(prop.beside(prop.rotation, -2.3)), _flat(prop.beside(prop.rotation, 2.3))]
					_bar(ends[0], ends[1], 2.4, WOOD[0])
					_bar(ends[0], ends[1], 1.2, WOOD[1], true, true)
				&"tent":
					_stand(at, -prop.rotation)
					_box(Vector2(-1.8, -1.9), Vector2(3.6, 3.8), TENT[1], true)
					_box(Vector2(-0.3, -1.9), Vector2(0.6, 3.8), TENT[0])
				&"shelter": _draw_roof(prop)
			_stand()

func _draw_roof(prop: Prop) -> void:
	var kind: StringName = Shelters.NAMES[prop.shape]
	var roof: Dictionary = Shelters.KINDS[prop.shape].roof
	var colors: Array = ROOFS[kind]
	_stand(_flat(prop), -prop.rotation)
	# One half of it, and then the other one
	if roof.falls == &"around":
		_disc(Vector2.ZERO, roof.half, colors[0])
		_shape(HALF_DISC, Vector2.ZERO, Vector2(roof.half, roof.depth), colors[1], 0.0, true)
	elif roof.falls == &"sides":
		_box(Vector2(0, -roof.depth), Vector2(roof.half, roof.depth * 2), colors[0])
		_box(Vector2(-roof.half, -roof.depth), Vector2(roof.half, roof.depth * 2), colors[1], true)
	else:
		_box(Vector2(-roof.half, 0), Vector2(roof.half * 2, roof.depth), colors[0])
		_box(Vector2(-roof.half, -roof.depth), Vector2(roof.half * 2, roof.depth), colors[1], true)
