extends "res://tests/checks.gd"
# What programs prepare at the first start: godot --headless --path . --script tests/shaders.gd

const OTHERS := 20
# From which bit on a mesh says which version of Godot it's from
const VERSION := 35

func run() -> void:
	var known := ShaderKinds.read()
	files(known)
	what_it_depends_on()
	takes()
	pipelines(known)
	helps()
	names()
	noise()
	soft_edges()
	foam()
	await everything(known)

func files(known: ShaderKinds) -> void:
	var all := ShaderKinds.shaders("spatial")
	is_true(all.size() > 50 and ShaderKinds.shaders("canvas_item").size() >= 3, "shaders are found")
	is_equal(Array(all).filter(func(path: String) -> bool: return not known.has(path, false) and not known.has(path, true)), [], "shaders that tools/shaders/kinds.gd hasn't seen")
	is_equal(known.all.map(func(kind: ShaderKinds.Kind) -> String: return kind.shader).filter(func(path: String) -> bool: return path != ShaderKinds.NONE and path not in all), [], "shaders that aren't there anymore")

# It has to happen again when any of it changes, and only then
func what_it_depends_on() -> void:
	var texts := PackedStringArray()
	var read := {}
	ShaderTour._read("res://game/island/thing_clear.gdshader", texts, read)
	is_true(read.has("res://game/light.gdshaderinc") and texts.size() == read.size() and "" not in texts, "what a shader includes counts too")
	is_equal(ShaderTour._shaders(), ShaderTour._shaders(), "the same shaders are the same")

# With Vulkan, one of each kind of mesh is made at every start, of exactly what the real one is made of
func pipelines(known: ShaderKinds) -> void:
	is_equal(known.all.filter(func(kind: ShaderKinds.Kind) -> bool: return not kind.makes).map(func(kind: ShaderKinds.Kind) -> String: return kind.shader), [], "kinds without anything that's drawn like that")
	var all: Array = known.all.reduce(func(sum: Array, kind: ShaderKinds.Kind) -> Array: return sum + kind.makes, [])
	is_equal(all.filter(func(make: Array) -> bool: return _plain(ShaderKinds._make_of(Pipelines.mesh_of(make[0], make[1]), 0)) != _plain(make)), [], "each can be made anew")

# Without how its corners are counted, and which version of Godot it's from, which are above and among the rest
static func _plain(make: Array) -> Array: return [make[0], make[1] & ~Mesh.ARRAY_FORMAT_INDEX & (1 << VERSION) - 1]

func takes() -> void:
	var gallery := ShaderGallery.new()
	var kind := ShaderKinds.Kind.new()
	kind.is_seen = true
	var steps := func() -> Array: return ShaderGallery.STEPS.filter(func(step: int) -> bool: return gallery.takes(kind, step))
	is_equal(steps.call(), [ShaderGallery.ALONE], "what shines by itself is drawn once")
	kind.is_lit = true
	kind.layers = 1
	is_equal(steps.call(), [ShaderGallery.ALONE, ShaderGallery.BY_FIRE, ShaderGallery.BY_BOTH], "what's lit is drawn by lamps too")
	kind.layers = Figure.IS_ONE
	is_equal(steps.call(), [ShaderGallery.ALONE], "characters aren't, as their shader has that light")
	kind.casts = true
	is_equal(steps.call(), [ShaderGallery.ALONE, ShaderGallery.WITH_SHADOW, ShaderGallery.BY_FIRE], "but their shadows are")
	gallery.has_shadows = false
	is_equal(steps.call(), [ShaderGallery.ALONE], "without shadows, there's one picture")
	gallery.free()

# Several processes share the work by its numbers, so they have to mean the same in all of them
func helps() -> void:
	var gallery := ShaderGallery.new()
	var all := ShaderTour.units(gallery, [[true, false], [true, true], [false, false], [false, true]])
	var shared := all.filter(func(unit: ShaderTour.Unit) -> bool: return unit.is_shared())
	var numbers := shared.map(func(unit: ShaderTour.Unit) -> int: return unit.number)
	is_true(shared.size() > 50 and shared.size() < all.size(), "most shaders can be prepared by any process, but not all")
	is_true(numbers.all(func(number: int) -> bool: return numbers.count(number) == 1), "each has its own number")
	var paths := ShaderKinds.shaders("spatial")
	is_true(shared.all(func(unit: ShaderTour.Unit) -> bool: return unit.stops.all(func(stop: ShaderTour.Stop) -> bool: return stop.kind.shader == paths[unit.number])), "which is the one of its shader")
	var works := shared.map(func(unit: ShaderTour.Unit) -> float: return unit.work())
	is_true(range(1, works.size()).all(func(i: int) -> bool: return works[i] <= works[i - 1]), "what takes longest comes first")
	var home := "/somewhere/else"
	is_true(ShaderHelpers._folder_in(home).begins_with(home + "/"), "a helper has a user folder of its own")
	is_equal(ShaderHelpers._folder_in(home).get_file(), OS.get_user_data_dir().get_file(), "which is called like the player's")
	gallery.free()

# With Vulkan, a name of something inside a function that's also one of a uniform means that instead, and it can't be drawn
func names() -> void:
	var types := "(?:float|int|uint|bool|[iub]?vec[234]|mat[234]|sampler2D)"
	var outer := RegEx.create_from_string("\\buniform\\s+(?:(?:lowp|mediump|highp)\\s+)?\\w+\\s+(\\w+)")
	var inner := RegEx.create_from_string("\\b%s\\s+(\\w+)\\s*[=;]" % types)
	var varying := RegEx.create_from_string("\\bvarying [^;]*;")
	var comments := RegEx.create_from_string("//[^\\n]*")
	var clashes := PackedStringArray()
	for path in ShaderKinds.shaders("spatial") + ShaderKinds.shaders("canvas_item") + ShaderKinds.shaders("particles"):
		var texts := PackedStringArray()
		ShaderTour._read(path, texts, {})
		var text := comments.sub("\n".join(texts), "", true)
		var outside := outer.search_all(text).map(func(found: RegExMatch) -> String: return found.get_string(1))
		var inside := inner.search_all(varying.sub(outer.sub(text, "", true), "", true)).map(func(found: RegExMatch) -> String: return found.get_string(1))
		for name: String in outside: if name in inside: clashes.append("%s: %s" % [path.get_file(), name])
	is_equal(clashes, PackedStringArray(), "nothing inside a function is called like a uniform")

# Where something is the same for a few pixels, its edge would be 0 wide. What's on it is then divided by 0, which some graphics chips
# show as specks.
func soft_edges() -> void:
	var bare := RegEx.create_from_string("=\\s*fwidth\\([^;]*\\)\\s*;")
	var hard := PackedStringArray()
	for path in ShaderKinds.shaders("spatial") + ShaderKinds.shaders("canvas_item") + ShaderKinds.shaders("particles"):
		var texts := PackedStringArray()
		ShaderTour._read(path, texts, {})
		if bare.search("\n".join(texts)): hard.append(path.get_file())
	is_equal(hard, PackedStringArray(), "every edge that's as soft as a pixel is always at least a little soft")

# White on water would be dark blue next to a lantern. Wherever daylight falls on foam, lamps have to shine on it as well.
func foam() -> void:
	var comments := RegEx.create_from_string("//[^\\n]*")
	var from_lamps := RegEx.create_from_string("\\b(\\w+)\\s*=\\s*lamplight_in_water\\(")
	var unlit := PackedStringArray()
	var with_foam := 0
	for path in ShaderKinds.shaders("spatial"):
		var text := comments.sub(FileAccess.get_file_as_string(path), "", true)
		if "FOAM" not in text: continue
		with_foam += 1
		var names := PackedStringArray(["lamplight_in_water"])
		for found in from_lamps.search_all(text): names.append(found.get_string(1))
		var lamps := RegEx.create_from_string("\\b(?:%s)\\b" % "|".join(names))
		var foams := Array(text.split(";")).filter(func(line: String) -> bool: return "FOAM" in line)
		var by_day := foams.filter(func(line: String) -> bool: return "daylight" in line).size()
		var by_lamps := foams.filter(func(line: String) -> bool: return lamps.search(line) != null).size()
		if not by_day or by_lamps < by_day: unlit.append(path.get_file())
	is_true(with_foam > 0, "some water has foam")
	is_equal(unlit, PackedStringArray(), "fires and lamps shine on all foam")

# Any numbers for the corners of a grid come from a picture, as Vulkan rounds fractions differently from each of the cells around them
func noise() -> void:
	var next_corner := RegEx.create_from_string("\\w+\\(\\w+ \\+ vec[23]\\((?:1\\.0, [01]\\.0|0\\.0, 1\\.0)")
	var torn := PackedStringArray()
	for path in ShaderKinds.shaders("spatial") + ShaderKinds.shaders("canvas_item") + ShaderKinds.shaders("particles"):
		var texts := PackedStringArray()
		ShaderTour._read(path, texts, {})
		if next_corner.search("\n".join(texts)): torn.append(path.get_file())
	is_equal(torn, PackedStringArray(), "nothing has noise of fractions, which is torn where cells meet")

# Whatever stands around in the game is in the list, in every season
func everything(known: ShaderKinds) -> void:
	change_scene_to_file("res://start.tscn")
	var world: World
	while not world or not world.scene:
		await process_frame
		var main: Main = root.find_child("Main", true, false)
		if main: world = main.world
	var actor := BenchmarkActor.new(world)
	await actor.arrive(OTHERS)
	while not actor.is_all_there(): await process_frame
	var things := world.scene.things
	for season in Settings.SEASONS:
		actor.set_sky({ &"season": season })
		while things.decorations.season != season or not things.decorations.is_made(): await process_frame
		var found := ShaderKinds.new()
		found.collect(world)
		found.collect_clear(things.giving_way)
		found.collect_clear(world.scene.nature.giving_way)
		if things.decorations.party: found.collect_clear(things.decorations.party.giving_way)
		is_equal(found.all.filter(_is_new.bind(known)).map(func(kind: ShaderKinds.Kind) -> String: return kind.shader), [], "tools/shaders/kinds.gd has seen everything in " + season)

static func _is_new(kind: ShaderKinds.Kind, known: ShaderKinds) -> bool:
	if not known.has(kind.shader, kind.is_many): return true
	var before := known._of(kind.shader, kind.is_many)
	if kind.makes.any(func(make: Array) -> bool: return make not in before.makes): return true
	return kind.is_seen and not before.is_seen or kind.casts and not before.casts or kind.is_lit_by_lamps() and not before.is_lit_by_lamps()
