class_name IslandMap
extends SubViewport
# A map of an island with north up, drawn once: the ground by a shader out of a few numbers for each square metre, and what stands
# there on top of it. Its texture is the picture.

const PIXELS := 720
# How many metres it is from one of those numbers to the next
const APART := 1.0
# Heights and distances further than this look the same as this
const MOST := 30.0
const MOST_SPOTS := 8
# How long working out the numbers may take in a frame, in ms
const WORKS := 4.0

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

var land: Land
var _ground := ColorRect.new()
var _things := Node2D.new()

func _init(its_land: Land) -> void:
	land = its_land
	size = Vector2i(PIXELS, PIXELS)
	disable_3d = true
	msaa_2d = Viewport.MSAA_4X
	render_target_update_mode = UPDATE_DISABLED
	_ground.size = size
	add_child(_ground)
	var share := PIXELS / (land.half * 2)
	_things.transform = Transform2D(Vector2(share, 0), Vector2(0, share), Vector2(size) / 2.0)
	_things.draw.connect(_draw_things)
	add_child(_things)

func make() -> void:
	var count := ceili(land.half * 2 / APART)
	var numbers := PackedFloat32Array()
	numbers.resize(count * count * 4)
	var began := ServerClock.here()
	var i := 0
	for row in count:
		var z := (row + 0.5) / count * land.half * 2 - land.half
		for column in count:
			var x := (column + 0.5) / count * land.half * 2 - land.half
			var height := land.terrain_height(x, z)
			numbers[i] = clampf(height, -MOST, MOST)
			numbers[i + 1] = clampf(land.coast_distance(x, z), -MOST, MOST)
			if height > 0:
				numbers[i + 2] = land.woods(x, z)
				numbers[i + 3] = clampf(land.bare_distance(x, z), -MOST, MOST)
			else: numbers[i + 3] = MOST
			i += 4
		if ServerClock.here() - began > WORKS and is_inside_tree():
			await get_tree().process_frame
			began = ServerClock.here()
	var picture := Image.create_from_data(count, count, false, Image.FORMAT_RGBAF, numbers.to_byte_array())
	# Those with halves are the finest that every browser smooths
	picture.convert(Image.FORMAT_RGBAH)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://game/pictures/island_map.gdshader")
	paint.set_shader_parameter(&"ground", ImageTexture.create_from_image(picture))
	paint.set_shader_parameter(&"across", land.half * 2)
	var blooms := land.spots.filter(func(spot: Spot) -> bool: return spot.kind == &"flowers").map(func(spot: Spot) -> Vector3: return Vector3(spot.x, spot.z, Spot.FLOWERS.reach))
	var water := land.springs.map(func(spring: Spring) -> Vector3: return Vector3(spring.x, spring.z, Spot.SPRING.radius))
	paint.set_shader_parameter(&"flower_count", mini(MOST_SPOTS, blooms.size()))
	paint.set_shader_parameter(&"flowers", PackedVector3Array(blooms.slice(0, MOST_SPOTS)))
	paint.set_shader_parameter(&"spring_count", mini(MOST_SPOTS, water.size()))
	paint.set_shader_parameter(&"springs", PackedVector3Array(water.slice(0, MOST_SPOTS)))
	_ground.material = paint
	render_target_update_mode = UPDATE_ONCE

# --- In metres, around the fire

static func _flat(at: Point) -> Vector2: return Vector2(at.x, at.z)

func _round(at: Vector2, radius: float, colors: Array) -> void:
	_things.draw_circle(at, radius, colors[0])
	_things.draw_circle(at - Vector2(0.22, 0.26) * radius, radius * 0.62, colors[1])

# From one end to the other, as wide as it is
func _bar(from: Vector2, to: Vector2, wide: float, color: Color, is_round := true) -> void:
	_things.draw_line(from, to, color, wide)
	if is_round: for end: Vector2 in [from, to]: _things.draw_circle(end, wide / 2, color)

func _draw_things() -> void:
	for deck in land.decks:
		var end := _flat(deck.beside(deck.rotation, deck.length))
		_bar(_flat(deck), end, deck.half * 2 + 0.9, WOOD[0], false)
		_bar(_flat(deck), end, deck.half * 2, WOOD[1], false)
	# Those in the back first
	var props := land.props.duplicate()
	props.sort_custom(func(a: Prop, b: Prop) -> bool: return a.z < b.z)
	for prop: Prop in props:
		var at := _flat(prop)
		if SCALED.has(prop.kind): _round(at, SCALED[prop.kind][0] * prop.scale, SCALED[prop.kind][1])
		elif ROUND.has(prop.kind): _round(at, ROUND[prop.kind][0], ROUND[prop.kind][1])
		else:
			match prop.kind:
				&"log": _bar(_flat(prop.beside(prop.rotation, 0, -0.9)), _flat(prop.beside(prop.rotation, 0, 0.9)), 0.9, WOOD[0])
				&"wreck":
					var ends: Array[Vector2] = [_flat(prop.beside(prop.rotation, -2.3)), _flat(prop.beside(prop.rotation, 2.3))]
					_bar(ends[0], ends[1], 2.4, WOOD[0])
					_bar(ends[0], ends[1], 1.2, WOOD[1])
				&"tent":
					_things.draw_set_transform(at, -prop.rotation)
					_things.draw_rect(Rect2(-1.8, -1.9, 3.6, 3.8), TENT[1])
					_things.draw_rect(Rect2(-0.3, -1.9, 0.6, 3.8), TENT[0])
				&"shelter": _draw_roof(prop)
			_things.draw_set_transform(Vector2.ZERO)

func _draw_roof(prop: Prop) -> void:
	var kind: StringName = Shelters.NAMES[prop.shape]
	var roof: Dictionary = Shelters.KINDS[prop.shape].roof
	var colors: Array = ROOFS[kind]
	_things.draw_set_transform(_flat(prop), -prop.rotation)
	# One half of it, and then the other one
	if roof.falls == &"around":
		_things.draw_circle(Vector2.ZERO, roof.half, colors[0])
		var points := PackedVector2Array()
		for i in 25: points.append(Vector2.from_angle(PI + PI * i / 24) * Vector2(roof.half, roof.depth))
		_things.draw_colored_polygon(points, colors[1])
	elif roof.falls == &"sides":
		_things.draw_rect(Rect2(0, -roof.depth, roof.half, roof.depth * 2), colors[0])
		_things.draw_rect(Rect2(-roof.half, -roof.depth, roof.half, roof.depth * 2), colors[1])
	else:
		_things.draw_rect(Rect2(-roof.half, 0, roof.half * 2, roof.depth), colors[0])
		_things.draw_rect(Rect2(-roof.half, -roof.depth, roof.half * 2, roof.depth), colors[1])
