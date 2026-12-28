class_name ShaderTour
extends RefCounted
# Has the graphics driver compile all of the game's shaders behind the loading screen of the program, as the game would stop for each of
# them at the moment it's first drawn. The driver's work is kept after that (user://shader_cache), so it's only for the first start,
# after shaders have changed, or with another graphics card or driver. Browsers have tools/shaders/page.ts instead.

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
# How long to go on before the loading screen gets its turn, in ms
const WORKS := 25.0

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

static var _due := -1

static func is_due() -> bool:
	if ALWAYS in OS.get_cmdline_user_args(): return true
	if OS.has_feature("web") or OS.has_feature("editor") or DisplayServer.get_name() == "headless": return false
	if _due < 0: _due = int(_done() != PackedStringArray([_driver(), _shaders()]))
	return _due == 1

static func _done() -> PackedStringArray: return FileAccess.get_file_as_string(DONE).split("\n") if FileAccess.file_exists(DONE) else PackedStringArray()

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
	var is_same_driver := _done().slice(0, 1) == PackedStringArray([_driver()])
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
	var gallery := ShaderGallery.new()
	on.add_child(gallery)
	var stops := _stops(gallery, looks)
	var all: float = stops.reduce(func(sum: float, stop: Stop) -> float: return sum + stop.work, 0.0)
	var done := 0.0
	# Nothing has to wait for the screen here
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await on.get_tree().process_frame
	var from := Time.get_ticks_msec()
	for stop in stops:
		gallery.has_shadows = stop.has_shadows
		gallery.is_scaled = stop.is_scaled
		if stop.canvas:
			gallery.show_canvas(stop.canvas)
			await on.get_tree().process_frame
		else: gallery.show_kind(stop.kind, stop.step)
		# At once, as a frame has more to do than that
		RenderingServer.force_draw(false)
		done += stop.work
		progressed.emit(done / all)
		if Time.get_ticks_msec() - from < WORKS: continue
		await on.get_tree().process_frame
		from = Time.get_ticks_msec()
	gallery.queue_free()
	FrameLimit.follow(not on.get_window().has_focus())
	var file := FileAccess.open(DONE, FileAccess.WRITE)
	if file: file.store_string("%s\n%s" % [_driver(), _shaders()])
	_due = 0

# Whether there are shadows and whether the picture is drawn smaller than it's shown, for each time it goes through everything. What's needed
# first comes first, in case someone closes it. All kinds of shadows take the same programs, but none at all takes others. So does a picture
# that's drawn smaller: that has its colors changed in the end, not with every thing.
static func _looks() -> Array[Array]:
	var has_shadows: bool = Settings.of(&"shadows") != &"off"
	var is_scaled := Settings.picture_scale() != 1.0
	return [[has_shadows, is_scaled], [has_shadows, not is_scaled], [not has_shadows, is_scaled], [not has_shadows, not is_scaled]]

func _stops(gallery: ShaderGallery, looks: Array[Array]) -> Array[Stop]:
	var stops: Array[Stop] = []
	for path in ShaderKinds.shaders("canvas_item"):
		var stop := Stop.new()
		stop.canvas = path
		stops.append(stop)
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
				stops.append(stop)
	return stops
