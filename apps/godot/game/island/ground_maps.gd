class_name GroundMaps
extends RefCounted
# Pictures of an island for its shaders, with a pixel for every corner of the squares it's made of: see ground.gdshaderinc

# How far around what stands on the ground is known, in metres
const CLEAR_REACH := 1.0

var land: Land
var corners: PackedFloat32Array
var side: int
var heights: ImageTexture
# The same, but only as exact as pictures can be that are blurred
var smooth_heights: ImageTexture
# How far it is to the coast, below which height there's sand, how deep in the woods it is, and how far it is to bare ground
var about: ImageTexture
var beaches: ImageTexture
var clear: ImageTexture
var clear_image: PackedByteArray

func make(its_land: Land, pause: Pause) -> void:
	land = its_land
	side = land.side()
	var kept := GroundPictures.of(land)
	if kept: corners = land.terrain_corners()
	elif Aside.is_there():
		var found: Array[GroundPictures] = []
		await Aside.run(func() -> void:
			var at_once := Pause.new(INF)
			await _measure(at_once)
			found.append(await ask(at_once)))
		kept = found[0]
	else: await _measure(pause)
	heights = _picture(corners, Image.FORMAT_RF)
	smooth_heights = _picture(corners, Image.FORMAT_RH)
	if pause.is_due(): await pause.over()
	if not kept: kept = await ask(pause)
	about = ImageTexture.create_from_image(kept.about)
	beaches = ImageTexture.create_from_image(kept.beaches)
	clear_image.resize(side * side)
	clear_image.fill(255)

func _picture(values: PackedFloat32Array, format: Image.Format) -> ImageTexture:
	return ImageTexture.create_from_image(_image(values, format))

func _image(values: PackedFloat32Array, format: Image.Format) -> Image:
	var is_colored := format == Image.FORMAT_RGBAH
	var wide := roundi(sqrt(values.size() / (4.0 if is_colored else 1.0)))
	var image := Image.create_from_data(wide, wide, false, Image.FORMAT_RGBAF if is_colored else Image.FORMAT_RF, values.to_byte_array())
	if format != image.get_format(): image.convert(format)
	return image

# This asks the fields of the land for single corners, as `Land` itself would work out those around each of them as well.
# So many squares in a row are left out at once where they're further out at sea than this, in metres, as it's all deep there
const BLOCK := 8
const FAR_OUT := 14.0
func _measure(pause: Pause) -> void:
	corners.resize(side * side)
	corners.fill(Land.SEABED)
	for first_row in range(0, side, BLOCK):
		for first in range(0, side, BLOCK):
			if land.coast_distance((first + BLOCK / 2.0) * Land.CELL - land.half, (first_row + BLOCK / 2.0) * Land.CELL - land.half) > FAR_OUT: continue
			for row in range(first_row, mini(first_row + BLOCK, side)):
				for i in range(row * side + first, row * side + mini(first + BLOCK, side)): corners[i] = land._terrain.corner(i)
			if pause.is_due(): await pause.over()

# Every so many of the island's squares, for what doesn't change much from one to the next
const EVERY := 2
# From this deep on the beach is as deep as the ground is, and it's far from land, in metres
const DEEP := -2.5
const OUT_AT_SEA := 10.0
# Nothing grows below this height, in metres
const DRY := -1.0
# Far away from any bare ground, in metres
const GRASSY := 100.0
# Needs `land`, `side` and `corners`
func ask(pause: Pause) -> GroundPictures:
	var wide := (side - 1) / EVERY + 1
	var spots := PackedFloat32Array()
	var heights_there := PackedFloat32Array()
	spots.resize(wide * wide * 4)
	heights_there.resize(wide * wide)
	for row in wide:
		var z := row * EVERY * Land.CELL - land.half
		for column in wide:
			var i := row * wide + column
			var corner := row * EVERY * side + column * EVERY
			var height := corners[corner]
			heights_there[i] = height
			spots[i * 4] = OUT_AT_SEA
			spots[i * 4 + 3] = GRASSY
			if height < DEEP: continue
			var x := column * EVERY * Land.CELL - land.half
			spots[i * 4] = land._coast.corner(corner)
			if height > DRY:
				spots[i * 4 + 1] = Footing.sand_line(land, x, z)
				spots[i * 4 + 2] = land.woods(x, z)
				spots[i * 4 + 3] = land._bare.corner(corner)
			# Above the water it's the same as the ground, other than in the river
			heights_there[i] = land._beach.corner(corner)
		if pause.is_due(): await pause.over()
	var pictures := GroundPictures.new()
	pictures.about = _image(spots, Image.FORMAT_RGBAH)
	pictures.beaches = _image(heights_there, Image.FORMAT_RH)
	return pictures

# How high the ground is at a corner of a square
func height(column: int, row: int) -> float: return corners[clampi(row, 0, side - 1) * side + clampi(column, 0, side - 1)]

# Tells a shader with ground.gdshaderinc about all of it
func tell(material: ShaderMaterial) -> void:
	var values := { heights = heights, about = about, half_wide = land.half }
	for name: String in values: material.set_shader_parameter(name, values[name])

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
