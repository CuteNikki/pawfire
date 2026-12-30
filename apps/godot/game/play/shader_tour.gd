class_name ShaderTour
extends RefCounted
# Has the graphics driver compile all of the game's shaders behind the loading screen of the program, as the game would stop for each of
# them at the moment it's first drawn. The driver's work is kept after that (user://shader_cache), so it's only for the first start,
# after shaders have changed, or with another graphics card or driver. Browsers have tools/shaders/page.ts instead, and Vulkan `Pipelines`.

signal progressed(part: float)

# For which shaders and graphics card that was done
const DONE := "user://shaders"
# Does it in any case, for tests
const ALWAYS := "--shader-tour"
# Where Godot keeps the compiled ones of the world, in a folder for each version of it
const CACHE := "user://shader_cache/SceneShaderGLES3"
# What its files are called there, one for each shader, which `tools/shaders/names.gd` writes down
const NAMES := "res://made/shader-names.bytes"
# A file of its cache (drivers/gles3/shader_gles3.cpp) that holds none of the four variants of a shader yet
const HEAD := "GLSC"
const EMPTY: Array[int] = [3, 4, 0, 0, 0, 0]
const EMPTY_SIZE := 28
# How long to go on before the loading screen gets its turn, in ms. A single stop takes longer than that often enough.
const WORKS := 8.0

# One thing to draw
class Stop:
	extends RefCounted
	var kind: ShaderKinds.Kind
	var step := 0
	var has_shadows := true
	var is_scaled := false
	# Instead of a kind, for what's painted on the screen
	var canvas := ""
	var work := 1.0

# All of them with the same shader, whose programs Godot keeps in one file
class Unit:
	extends RefCounted
	# Which of the world's shaders it is, the same in every process. It's -1 for what `ShaderHelpers` leave to this one: what's painted on the
	# screen, and shadows of nothing in particular.
	var number := -1
	var stops: Array[Stop] = []
	func is_shared() -> bool: return number >= 0
	func work() -> float: return stops.reduce(func(sum: float, stop: Stop) -> float: return sum + stop.work, 0.0)

static var _due := -1
var _done := 0.0
var _all := 1.0
# When this frame began to work, in ms
var _from := 0

static func is_due() -> bool:
	if ALWAYS in OS.get_cmdline_user_args(): return true
	if OS.has_feature("web") or OS.has_feature("editor") or DisplayServer.get_name() == "headless" or Pipelines.are_needed(): return false
	if _due < 0: _due = int(_done_before() != PackedStringArray([_driver(), _shaders()]))
	return _due == 1

static func _done_before() -> PackedStringArray: return FileAccess.get_file_as_string(DONE).split("\n") if FileAccess.file_exists(DONE) else PackedStringArray()

# What the compiled shaders depend on: what compiles them, and what they are
static func _driver() -> String: return " ".join([Engine.get_version_info().string, RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version()])
static func _shaders() -> String:
	var texts := PackedStringArray([FileAccess.get_file_as_string(ShaderKinds.FILE)])
	var known := {}
	for path in ShaderKinds.shaders("spatial") + ShaderKinds.shaders("canvas_item"): _read(path, texts, known)
	return "\n".join(texts).sha256_text()

# A shader's own text, and what it includes
static func _read(path: String, texts: PackedStringArray, known: Dictionary) -> void:
	if known.has(path): return
	known[path] = true
	var text := FileAccess.get_file_as_string(path)
	texts.append(text)
	for part in text.split("#include \"").slice(1): _read(part.get_slice("\"", 0), texts, known)

# Godot compiles four variants of every shader for light maps, fog and all kinds of lights, which nothing in the game ever has, and only
# then what's really drawn. That takes most of the time, unless it finds a file for the shader, even if there's nothing in there. Where a
# name isn't right anymore, or Godot has another kind of file, that shader only takes longer.
static func _skip_unused() -> void:
	var is_same_driver := _done_before().slice(0, 1) == PackedStringArray([_driver()])
	for folder in DirAccess.get_directories_at(CACHE):
		for name in FileAccess.get_file_as_string(NAMES).split("\n", false):
			var path := CACHE.path_join(folder).path_join(name + ".cache")
			# Another driver couldn't read what's in there
			if is_same_driver and FileAccess.file_exists(path): continue
			var file := FileAccess.open(path, FileAccess.WRITE)
			if not file: return
			file.store_buffer(HEAD.to_ascii_buffer())
			for number in EMPTY: file.store_32(number)

# `looks` says which shadows and sizes to go through, as in `_looks`
func run(on: Node, looks := _looks()) -> void:
	_skip_unused()
	# If someone closes it before the end, what's there by then stays
	_note("")
	var gallery := ShaderGallery.new()
	on.add_child(gallery)
	var all := units(gallery, looks)
	_all = all.reduce(func(sum: float, unit: Unit) -> float: return sum + unit.work(), 0.0)
	# Nothing has to wait for the screen here
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await on.get_tree().process_frame
	for unit in all: if not unit.is_shared(): await go(on, gallery, unit)
	var shared: Dictionary[int, Unit] = {}
	for unit in all: if unit.is_shared(): shared[unit.number] = unit
	# Drivers don't keep everything they do for another process: what's left takes a quarter of the time. So this one draws each shader too,
	# once one of the others has it, and the rest if there are none.
	var helpers := ShaderHelpers.new()
	on.tree_exiting.connect(helpers.stop)
	helpers.start()
	var next := await helpers.next(on)
	while next >= 0:
		if shared.has(next): await go(on, gallery, shared[next])
		shared.erase(next)
		# Whoever is done may take long to end
		next = await helpers.next(on) if shared else -1
	helpers.stop()
	on.tree_exiting.disconnect(helpers.stop)
	for unit: Unit in shared.values(): await go(on, gallery, unit)
	gallery.queue_free()
	FrameLimit.follow(not on.get_window().has_focus())
	_note(_shaders())
	_due = 0

static func _note(shaders: String) -> void:
	var file := FileAccess.open(DONE, FileAccess.WRITE)
	if file: file.store_string("%s\n%s" % [_driver(), shaders])

func go(on: Node, gallery: ShaderGallery, unit: Unit) -> void:
	for stop in unit.stops:
		gallery.has_shadows = stop.has_shadows
		gallery.is_scaled = stop.is_scaled
		if stop.canvas:
			gallery.show_canvas(stop.canvas)
			await on.get_tree().process_frame
		else: gallery.show_kind(stop.kind, stop.step)
		# At once, as a frame has more to do than that
		RenderingServer.force_draw(false)
		_done += stop.work
		progressed.emit(_done / _all)
		if Time.get_ticks_msec() - _from < WORKS: continue
		await on.get_tree().process_frame
		_from = Time.get_ticks_msec()

# Whether there are shadows and whether the picture is drawn smaller than it's shown, for each time it goes through everything. What's needed
# first comes first, in case someone closes it. All kinds of shadows take the same programs, but none at all takes others. So does a picture
# that's drawn smaller: that has its colors changed in the end, not with every thing.
static func _looks() -> Array[Array]:
	var has_shadows: bool = Settings.of(&"shadows") != &"off"
	var is_scaled := Settings.picture_scale() != 1.0
	return [[has_shadows, is_scaled], [has_shadows, not is_scaled], [not has_shadows, is_scaled], [not has_shadows, not is_scaled]]

# Everything there is to draw, those shaders first that take longest
static func units(gallery: ShaderGallery, looks := _looks()) -> Array[Unit]:
	var by_shader: Dictionary[String, Unit] = {}
	var numbers := ShaderKinds.shaders("spatial")
	var add := func(shader: String, stop: Stop) -> void:
		if not by_shader.has(shader):
			by_shader[shader] = Unit.new()
			by_shader[shader].number = numbers.find(shader)
		by_shader[shader].stops.append(stop)
	for path in ShaderKinds.shaders("canvas_item"):
		var stop := Stop.new()
		stop.canvas = path
		add.call(path, stop)
	var kinds := ShaderKinds.read()
	for look in looks:
		gallery.has_shadows = look[0]
		for kind in kinds.all:
			for step: int in ShaderGallery.STEPS:
				if not gallery.takes(kind, step): continue
				var stop := Stop.new()
				stop.kind = kind
				stop.step = step
				stop.has_shadows = look[0]
				stop.is_scaled = look[1]
				stop.work = ShaderGallery.WORK[step]
				add.call(kind.shader, stop)
	var all: Array[Unit] = by_shader.values()
	all.sort_custom(func(a: Unit, b: Unit) -> bool: return a.work() > b.work())
	return all
