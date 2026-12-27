class_name GroundMaps
extends RefCounted
# Pictures of an island for its shaders, with a pixel for every corner of the squares it's made of: see ground.gdshaderinc

const FAR_OFF := Vector2(-1000, -1000)
# Where the woods begin, as `WOODED` of land.ts
const WOODED := { &"few": 0.6, &"some": 0.0, &"many": -0.55 }
# How far around what stands on the ground is known, in metres
const CLEAR_REACH := 1.0

var land: Land
var corners: PackedFloat32Array
var side: int
var heights: ImageTexture
# The same, but only as exact as pictures can be that are blurred
var smooth_heights: ImageTexture
var bare: ImageTexture
var coast: ImageTexture
var beaches: ImageTexture
var clear: ImageTexture
var clear_image: PackedByteArray
var _values := {}

func make(its_land: Land, pause: Pause) -> void:
	land = its_land
	side = land.side()
	corners = land.terrain_corners()
	heights = _picture(corners, Image.FORMAT_RF)
	smooth_heights = _picture(corners, Image.FORMAT_RH)
	bare = _picture(land.bare_corners(), Image.FORMAT_RH)
	await _ask(pause)
	clear_image.resize(side * side)
	clear_image.fill(255)

func _picture(values: PackedFloat32Array, format: Image.Format) -> ImageTexture:
	var wide := roundi(sqrt(values.size()))
	var image := Image.create_from_data(wide, wide, false, Image.FORMAT_RF, values.to_byte_array())
	if format != Image.FORMAT_RF: image.convert(format)
	return ImageTexture.create_from_image(image)

# Every so many of the island's squares, for what doesn't change much from one to the next
const EVERY := 2
# From this deep on the beach is as deep as the ground is, and it's far from land, in metres
const DEEP := -2.5
const OUT_AT_SEA := 10.0
func _ask(pause: Pause) -> void:
	var wide := (side - 1) / EVERY + 1
	var coasts := PackedFloat32Array()
	var heights_there := PackedFloat32Array()
	coasts.resize(wide * wide)
	coasts.fill(OUT_AT_SEA)
	heights_there.resize(wide * wide)
	for row in wide:
		var z := row * EVERY * Land.CELL - land.half
		for column in wide:
			var i := row * wide + column
			var height := corners[row * EVERY * side + column * EVERY]
			heights_there[i] = height
			if height < DEEP: continue
			var x := column * EVERY * Land.CELL - land.half
			coasts[i] = land.coast_distance(x, z)
			# Above the water it's the same as the ground, other than in the river
			heights_there[i] = land.beach_height(x, z)
		if pause.is_due(): await pause.over()
	coast = _picture(coasts, Image.FORMAT_RH)
	beaches = _picture(heights_there, Image.FORMAT_RH)

# How high the ground is at a corner of a square
func height(column: int, row: int) -> float: return corners[clampi(row, 0, side - 1) * side + clampi(column, 0, side - 1)]

# Tells a shader with ground.gdshaderinc about all of it
func tell(material: ShaderMaterial) -> void:
	var values := {
		heights = heights, bare = bare, coast = coast, half_wide = land.half, strand = FAR_OFF, strand_seed = 0,
		wood_shift = Vector2.ZERO, wood_from = 0.0,
	}
	values.merge(_values, true)
	for name: String in values: material.set_shader_parameter(name, values[name])

func set_values(values: Dictionary) -> void: _values = values

# Keeps grass away from a spot, by how far a function says it's outside of something there, up to `reach` metres from x and z
func keep_clear(x: float, z: float, reach: float, outside: Callable) -> void:
	reach += CLEAR_REACH
	var from_column := clampi(floori((x - reach + land.half) / Land.CELL), 0, side - 1)
	var to_column := clampi(ceili((x + reach + land.half) / Land.CELL), 0, side - 1)
	var from_row := clampi(floori((z - reach + land.half) / Land.CELL), 0, side - 1)
	var to_row := clampi(ceili((z + reach + land.half) / Land.CELL), 0, side - 1)
	for row in range(from_row, to_row + 1):
		for column in range(from_column, to_column + 1):
			var away: float = outside.call(column * Land.CELL - land.half, row * Land.CELL - land.half)
			if away >= CLEAR_REACH: continue
			var i := row * side + column
			clear_image[i] = mini(clear_image[i], roundi((clampf(away / CLEAR_REACH, -1, 1) * 0.5 + 0.5) * 255))

func keep_round_clear(x: float, z: float, radius: float) -> void:
	keep_clear(x, z, radius, func(at_x: float, at_z: float) -> float: return sqrt((at_x - x) ** 2 + (at_z - z) ** 2) - radius)

func finish_clear() -> void:
	clear = ImageTexture.create_from_image(Image.create_from_data(side, side, false, Image.FORMAT_R8, clear_image))
	clear_image = PackedByteArray()
