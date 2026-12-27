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

func run(on: Node) -> void:
	var gallery := ShaderGallery.new()
	on.add_child(gallery)
	var stops := _stops(gallery)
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

# What's needed first comes first, in case someone closes it. All kinds of shadows take the same programs, but none at all takes others.
# So does a picture that's drawn smaller than it's shown: that has its colors changed in the end, not with every thing.
func _stops(gallery: ShaderGallery) -> Array[Stop]:
	var stops: Array[Stop] = []
	for path in ShaderKinds.shaders("canvas_item"):
		var stop := Stop.new()
		stop.canvas = path
		stops.append(stop)
	var has_shadows: bool = Settings.of(&"shadows") != &"off"
	var is_scaled := Settings.picture_scale() != 1.0
	var kinds := ShaderKinds.read()
	for look: Array in [[has_shadows, is_scaled], [has_shadows, not is_scaled], [not has_shadows, is_scaled], [not has_shadows, not is_scaled]]:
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
