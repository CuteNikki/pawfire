class_name Machine
# What the game runs on, as far as anyone tells (benchmark/device.ts)

const MEGABYTE := 1048576.0
# Written by addons/build-time
const BUILD := "res://build.txt"
# How much is worked out at once, and for how long at least, in microseconds
const STEPS := 10000
const LONG_ENOUGH := 30000

# Everything a browser knows that Godot doesn't ask for
const PAGE := "JSON.stringify((() => {
	const gl = document.createElement('canvas').getContext('webgl2');
	const more = gl?.getExtension('WEBGL_debug_renderer_info');
	const files = performance.getEntriesByType('resource');
	const about = {
		program: navigator.userAgent, card: gl ? String(gl.getParameter(more ? more.UNMASKED_RENDERER_WEBGL : gl.RENDERER)) : '',
		api: gl ? String(gl.getParameter(gl.VERSION)) : '', threads: navigator.hardwareConcurrency || 0, memory: navigator.deviceMemory || 0,
		screen: [screen.width, screen.height], ratio: devicePixelRatio, touch: matchMedia('(pointer: coarse)').matches, isSecure: isSecureContext,
		now: performance.now(), files: files.length, loaded: files.reduce((all, { transferSize }) => all + (transferSize || 0), 0),
	};
	gl?.getExtension('WEBGL_lose_context')?.loseContext();
	return about;
})())"
const SHADERS := "JSON.stringify({ ...window.pawfireShaders?.about(), made: window.pawfireShaders?.made() })"
# Phones would turn the screen off, as nobody touches it
const STAY_AWAKE := "navigator.wakeLock?.request('screen').then((lock) => { window.pawfireAwake = lock; }, () => {});"
const MAY_SLEEP := "window.pawfireAwake?.release(); delete window.pawfireAwake;"

# { program, is_page, card, api, threads, memory in GB or 0, screen, hertz or 0, ratio, touch, isSecure, build, loading }. `loading` has
# when there was an island, in ms since it was started, and in browsers when the engine began and how many files and MB came for that.
static func read() -> Dictionary:
	var made := FileAccess.get_file_as_string(BUILD) if FileAccess.file_exists(BUILD) else "not exported"
	var about := {
		program = "%s %s, Godot %s" % [OS.get_distribution_name(), OS.get_version(), Engine.get_version_info().string],
		is_page = OS.has_feature("web"), card = card_name(RenderingServer.get_video_adapter_vendor(), RenderingServer.get_video_adapter_name()),
		api = RenderingServer.get_video_adapter_api_version(), threads = OS.get_processor_count(), memory = Computer.built_in(OS.get_memory_info().physical / MEGABYTE),
		screen = [DisplayServer.screen_get_size().x, DisplayServer.screen_get_size().y], hertz = maxf(0, DisplayServer.screen_get_refresh_rate()), ratio = Ui.density, touch = Ui.is_coarse, isSecure = true,
		processor = OS.get_processor_name(), driver = " ".join(OS.get_video_adapter_driver_info()), loading = { engine = 0.0, island = FrameReport.arrived_after, files = 0, loaded = 0.0 },
	}
	if OS.has_feature("web"):
		var page: Dictionary = JSON.parse_string(JavaScriptBridge.eval(PAGE, true))
		# The engine's own clock begins later than the page's
		var engine: float = page.now - Time.get_ticks_msec()
		about.loading = { engine = engine, island = engine + FrameReport.arrived_after, files = int(page.files), loaded = page.loaded / MEGABYTE }
		about.merge(page, true)
		about.program += ", Godot %s" % Engine.get_version_info().string
		about.processor = ""
	about.build = made
	return about

# { count, took, longest, made }: see tools/shaders/page.ts
static func shaders() -> Dictionary: return JSON.parse_string(JavaScriptBridge.eval(SHADERS, true))

# How much memory the page has for the game in MB, which never gets less again, or 0 for a program
static func page_memory() -> float: return float(JavaScriptBridge.eval("HEAPU8.length")) / MEGABYTE if OS.has_feature("web") else 0.0

# Most cards have their maker in their name already
static func card_name(maker: String, name: String) -> String: return name if name.to_lower().begins_with(maker.to_lower()) else "%s %s" % [maker, name]

static func stay_awake(on: bool) -> void:
	if OS.has_feature("web"): JavaScriptBridge.eval(STAY_AWAKE if on else MAY_SLEEP, true)
	else: DisplayServer.screen_set_keep_on(on)

# How long the same bit of arithmetic takes, in ms: longer on a slow device, or once it gets hot. Some browsers only tell whole
# milliseconds, so it's done over and over until that hardly matters.
static func time_arithmetic() -> float:
	var from := Time.get_ticks_usec()
	var times := 0
	var value := 1.0
	while Time.get_ticks_usec() - from < LONG_ENOUGH:
		for step in STEPS: value = fmod(sqrt(value * 1.0001 + step), 1000.0)
		times += 1
	return (Time.get_ticks_usec() - from) / 1000.0 / times
