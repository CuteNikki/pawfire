extends "res://tests/checks.gd"
# What programs prepare at the first start: godot --headless --path . --script tests/shaders.gd

const OTHERS := 20

func run() -> void:
	var known := ShaderKinds.read()
	files(known)
	what_it_depends_on()
	takes()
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

func takes() -> void:
	var gallery := ShaderGallery.new()
	var kind := ShaderKinds.Kind.new()
	kind.is_seen = true
	var steps := func() -> Array: return ShaderGallery.STEPS.filter(func(step: int) -> bool: return gallery.takes(kind, step))
	is_equal(steps.call(), [ShaderGallery.ALONE], "what shines by itself is drawn once")
	kind.is_lit = true
	kind.layers = 1
	is_equal(steps.call(), [ShaderGallery.ALONE, ShaderGallery.BY_FIRE, ShaderGallery.BY_BOTH], "what's lit is drawn by lamps too")
	kind.layers = Animal.IS_ONE
	is_equal(steps.call(), [ShaderGallery.ALONE], "characters aren't, as their shader has that light")
	kind.casts = true
	is_equal(steps.call(), [ShaderGallery.ALONE, ShaderGallery.WITH_SHADOW, ShaderGallery.BY_FIRE], "but their shadows are")
	gallery.has_shadows = false
	is_equal(steps.call(), [ShaderGallery.ALONE], "without shadows, there's one picture")
	gallery.free()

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
	return kind.is_seen and not before.is_seen or kind.casts and not before.casts or kind.is_lit_by_lamps() and not before.is_lit_by_lamps()
