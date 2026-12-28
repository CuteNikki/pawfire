extends SceneTree
# Draws all eyes, mouths, cheeks and markings of all animals:
# bun tools/bakery/mouths.ts && godot --headless --path . --script tools/bakery/faces.gd
# made/characters/faces.res has a cell for each feature, and furs.res one picture below the other of how far each spot of a head is from its markings.
# The numbers of `red`, `green` and `blue` there are times how much of a spot is covered.

const Art := preload("res://tools/bakery/face_art.gd")
const Drawing := preload("res://tools/bakery/sketch.gd")
const OUT := "res://made/characters/"
const MOUTHS := "res://raw/characters/mouths.json"
# How many times finer the fur is drawn than it's kept
const FINER := 5

# What every mouth is drawn from
var mouths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MOUTHS))

func cell(at: Vector2, span: Vector2, size := FaceCells.CELL) -> Drawing:
	var pixels := size.x / span.x
	var art := Drawing.new(size.x, size.y)
	art.use_degrees(pixels, span.x / 2.0 - at.x, size.y / pixels / 2.0 + at.y)
	return art

func small_cell(at: Vector2) -> Drawing: return cell(at, FaceCells.MOUTH_SPAN, FaceCells.CELL / FaceCells.SMALL)

func mouth(shape: String, kind: String) -> Drawing:
	var art := small_cell(FaceCells.MOUTH_AT)
	Art.mouth(art, mouths[kind][shape])
	return art

# Puts all of these into the picture, in rows, from cell number `first` on
func place(some: Array[Drawing], picture: Image, size: Vector2i, columns: int, first: int) -> void:
	for i in some.size():
		var one := some[i].picture()
		one.convert(Image.FORMAT_RGBA8)
		picture.blit_rect(one, Rect2i(Vector2i.ZERO, size), Vector2i((first + i) % columns, (first + i) / columns) * size)

func features() -> void:
	var narrow := Vector2i(FaceCells.CELL.x / FaceCells.SMALL, FaceCells.CELL.y)
	var eyes: Array[Drawing] = []
	for kind in FaceCells.EYES: for side: float in [1.0, -1.0]:
		eyes.append(cell(FaceCells.EYE_AT * Vector2(side, 1.0), FaceCells.EYE_SPAN, narrow))
		Art.eye(eyes[-1], kind, side)
	var all: Array[Drawing] = []
	for has_line: bool in [true, false]:
		all.append(cell(FaceCells.NOSE_AT, FaceCells.MOUTH_SPAN))
		Art.nose(all[-1], has_line)
	for kind in FaceCells.CHEEKS:
		all.append(cell(FaceCells.CHEEK_AT, FaceCells.CHEEK_SPAN))
		Art.cheek(all[-1], kind)
	for kind in FaceCells.WHISKERS:
		all.append(cell(FaceCells.whiskers_at(kind), FaceCells.CHEEK_SPAN))
		Art.whiskers(all[-1], kind)
	var small: Array[Drawing] = []
	for shape in FaceCells.PLAIN_MOUTHS: small.append(mouth(shape, "cat"))
	for kind in FaceCells.MOUTHS: for shape in FaceCells.OWN_MOUTHS: small.append(mouth(shape, kind))
	for kind in FaceCells.TOOTHY: small.append(mouth("yawn", kind))
	for kind in FaceCells.LASHES: for state in FaceCells.LASH_STATES:
		small.append(small_cell(FaceCells.lash_at(kind, state)))
		Art.lashes(small[-1], kind, state)
	for kind in FaceCells.BROWS:
		small.append(small_cell(Vector2.ZERO))
		Art.brow(small[-1], kind)
	assert(eyes.size() <= FaceCells.LARGE_FROM * FaceCells.COLUMNS * FaceCells.SMALL and FaceCells.FIRST_NOSE + all.size() <= FaceCells.SMALL_FROM * FaceCells.COLUMNS)
	assert(FaceCells.FIRST_BROW + FaceCells.BROWS.size() == FaceCells.FIRST_MOUTH + small.size())
	assert(FaceCells.FIRST_MOUTH + small.size() <= FaceCells.ROWS * FaceCells.SMALL * FaceCells.COLUMNS * FaceCells.SMALL)
	var picture := Image.create_empty(FaceCells.CELL.x * FaceCells.COLUMNS, FaceCells.CELL.y * FaceCells.ROWS, false, Image.FORMAT_RGBA8)
	place(eyes, picture, narrow, FaceCells.COLUMNS * FaceCells.SMALL, 0)
	place(all, picture, FaceCells.CELL, FaceCells.COLUMNS, FaceCells.FIRST_NOSE)
	place(small, picture, FaceCells.CELL / FaceCells.SMALL, FaceCells.COLUMNS * FaceCells.SMALL, FaceCells.FIRST_MOUTH)
	picture.save_png("res://raw/characters/faces.png")
	picture.premultiply_alpha()
	picture.generate_mipmaps()
	ResourceSaver.save(ImageTexture.create_from_image(picture), OUT + "faces.res", ResourceSaver.FLAG_COMPRESS)
	print(eyes.size(), " eyes, ", all.size(), " cells and ", small.size(), " small ones, ", picture.get_size())

# How far each number of a line is from the closest one that counts, squared, with what they have already
func spread(line: PackedFloat32Array) -> PackedFloat32Array:
	var count := line.size()
	var at := PackedInt32Array()
	var until := PackedFloat32Array()
	at.resize(count)
	until.resize(count + 1)
	var last := 0
	until[0] = -INF
	until[1] = INF
	for q in range(1, count):
		var meets := 0.0
		while true:
			var v := at[last]
			meets = ((line[q] + q * q) - (line[v] + v * v)) / (2.0 * q - 2.0 * v)
			if meets > until[last]: break
			last -= 1
		last += 1
		at[last] = q
		until[last] = meets
		until[last + 1] = INF
	var out := PackedFloat32Array()
	out.resize(count)
	last = 0
	for q in count:
		while until[last + 1] < q: last += 1
		var v := at[last]
		out[q] = (q - v) * (q - v) + line[v]
	return out

func distances(covers: PackedByteArray, size: Vector2i, inside: bool) -> PackedFloat32Array:
	var all := PackedFloat32Array()
	all.resize(covers.size())
	for i in covers.size(): all[i] = 0.0 if (covers[i] > 127) == inside else 1e6
	for y in size.y:
		var line := spread(all.slice(y * size.x, (y + 1) * size.x))
		for x in size.x: all[y * size.x + x] = line[x]
	var line := PackedFloat32Array()
	line.resize(size.y)
	for x in size.x:
		for y in size.y: line[y] = all[y * size.x + x]
		var far := spread(line)
		for y in size.y: all[y * size.x + x] = far[y]
	return all

var layers: Array[Image] = []

func layer(number: int) -> void:
	var fine := FaceCells.FUR_FINE * FINER
	var size := Vector2i(360, 180) * fine
	var art := Drawing.new(size.x, size.y)
	art.use_degrees(fine, 180.0, 90.0)
	Art.fur(art, FaceCells.FURS[number])
	var picture := art.picture()
	picture.convert(Image.FORMAT_RGBA8)
	var pixels := picture.get_data()
	var small := size / FINER
	var out := PackedByteArray()
	out.resize(small.x * small.y * 2)
	for channel in 2:
		var covers := PackedByteArray()
		covers.resize(size.x * size.y)
		for i in covers.size(): covers[i] = pixels[i * 4 + channel] * pixels[i * 4 + 3] / 255
		var to := distances(covers, size, true)
		var from := distances(covers, size, false)
		for y in small.y: for x in small.x:
			# The middle of all in there, or edges would go in little steps
			var sum := 0.0
			for down in FINER: for right in FINER:
				var at := (y * FINER + down) * size.x + x * FINER + right
				sum += sqrt(to[at]) - sqrt(from[at])
			var far := sum / (FINER * FINER) / fine
			out[(y * small.x + x) * 2 + channel] = clampi(roundi((far / FaceCells.FUR_FAR * 0.5 + 0.5) * 255.0), 0, 255)
	layers[number] = Image.create_from_data(small.x, small.y, false, Image.FORMAT_RG8, out)

func _initialize() -> void:
	features()
	layers.resize(FaceCells.FURS.size())
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(layer, layers.size()))
	# One below the other, as Godot can't write textures with layers without a screen
	var furs := Image.create_empty(layers[0].get_width(), layers[0].get_height() * layers.size(), false, Image.FORMAT_RG8)
	for i in layers.size(): furs.blit_rect(layers[i], Rect2i(Vector2i.ZERO, layers[i].get_size()), Vector2i(0, i * layers[i].get_height()))
	ResourceSaver.save(furs, OUT + "furs.res", ResourceSaver.FLAG_COMPRESS)
	print(layers.size(), " furs")
	quit()
