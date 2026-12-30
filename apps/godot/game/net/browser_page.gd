class_name BrowserPage
extends RefCounted
# What the game needs from the browser it runs in, all through its own interfaces. In the program there's nothing of that.

# How often to look at the connection while nobody looks at the game, in ms
const BACKGROUND := 1000
# How many colors each pixel has with every smoothing
const SAMPLES := { &"off": 0, &"2": 2, &"4": 4, &"8": 8 }
# How long to wait for shaders at most, in ms
const SHADERS := 15_000
# What the loading screen says by then
const MAKES := "Preparing shaders"

# Whether the game waits for what most come by already, which nobody who wants less may cut short
static var waits_for_usual := false
# How many wait for shaders right now
static var preparing := 0
# Whether the loading screen is still there, so all shaders may be made at once
static var is_covered := true
# Whether the benchmark is open, which draws what nobody comes by otherwise
static var is_benchmark := false
# Whether the browser asks before the page is left, such as with its back button
static var asks := false

var window: JavaScriptObject
# The browser forgets those that nobody holds on to
var callbacks: Array[JavaScriptObject] = []

func _init() -> void:
	if OS.has_feature("web"): window = JavaScriptBridge.get_interface("window")

func listen(event: String, heard: Callable) -> void:
	if not window: return
	var callback := JavaScriptBridge.create_callback(func(arguments: Array) -> void: heard.call(arguments[0] if arguments else null))
	callbacks.append(callback)
	window.addEventListener(event, callback)

# Whether the game is in a tab that nobody looks at
func is_hidden() -> bool: return window != null and window.document.hidden

# Browsers stop all games in tabs that nobody looks at, but the camp goes on
func run_in_background(step: Callable) -> void:
	if not window: return
	var callback := JavaScriptBridge.create_callback(func(_arguments: Array) -> void: if window.document.hidden: step.call())
	callbacks.append(callback)
	window.setInterval(callback, BACKGROUND)

# Which ones it really is. Whoever asks last takes over from everyone before, such as the season's things, which come whenever they do.
static func _how_many(wanted: StringName) -> StringName:
	if FrameReport.arrived_after: return &"all" if is_covered and wanted == &"gently" else wanted
	if wanted == &"usual": waits_for_usual = true
	return &"usual" if waits_for_usual else &"first"

# Has the page compile what it takes to draw an island in a season with these settings, and waits for it: without that, the
# game would stop for each of them at the moment it's first drawn (tools/shaders/page.ts). Until something is there to see, that's only
# what the menu shows, without what only fires and lamps in the dark take if `is_dark` isn't, or with "usual" what most come by, and with
# "all" even what's seldom needed. "gently" makes a few at a time, while someone plays.
static func prepare_shaders(season: String, how := &"gently", is_dark := true) -> void:
	if not OS.has_feature("web"): return
	var shaders: JavaScriptObject = JavaScriptBridge.get_interface("window").pawfireShaders
	if not shaders: return
	how = _how_many(how)
	var until := Time.get_ticks_msec() + SHADERS
	shaders.prepare(season, Settings.of(&"shadows") != &"off", Settings.picture_scale() != 1.0, Settings.is_phone(), is_dark, String(how), SAMPLES[Settings.of(&"smoothing")], is_benchmark)
	preparing += 1
	if not FrameReport.arrived_after: show_progress(MAKES)
	while shaders.areComing and Time.get_ticks_msec() < until: await Engine.get_main_loop().process_frame
	preparing -= 1

# Whether some are still being made, also once nobody waits for them anymore
static func makes_shaders() -> bool:
	if not OS.has_feature("web"): return false
	if not _shaders: _shaders = JavaScriptBridge.get_interface("window").pawfireShaders
	return _shaders != null and _shaders.areComing
static var _shaders: JavaScriptObject

# Whether the finished picture is only drawn into and then shown, so phones can draw it right onto the page (tools/shaders/repeats.ts)
static func show_only(is_true: bool) -> void:
	if not OS.has_feature("web"): return
	var shaders: JavaScriptObject = JavaScriptBridge.get_interface("window").pawfireShaders
	if shaders: shaders.onlyShows(is_true)

# What the game is doing and how much of the island is there, from 0 to 1, for the page's loading screen. How far the shaders are, the page
# knows by itself.
static func show_progress(doing: String, island := 0.0) -> void:
	if not OS.has_feature("web"): return
	var window: JavaScriptObject = JavaScriptBridge.get_interface("window")
	if window.pawfireProgress: window.pawfireProgress(doing, island)

# Where one of the files next to the page is, as they are named after what's in them: tools/publish.ts
static func address_of(file: String) -> String:
	var window: JavaScriptObject = JavaScriptBridge.get_interface("window")
	var named: Variant = window.pawfireFiles[file] if window.pawfireFiles else null
	return str(window.document.baseURI).get_slice("?", 0).get_slice("#", 0).get_base_dir().path_join(str(named) if named else file)

# For the page around the game, and for its loading screen the next time, which is there before the settings are
static func show_theme(chosen: StringName, is_dark: bool) -> void:
	if not OS.has_feature("web"): return
	var window: JavaScriptObject = JavaScriptBridge.get_interface("window")
	if window.pawfireTheme: window.pawfireTheme(String(chosen), is_dark)

# The first picture is there, and the page's loading screen says that it's up to the player now: see FirstPress
static func show_wait() -> void:
	if not OS.has_feature("web"): return
	var window: JavaScriptObject = JavaScriptBridge.get_interface("window")
	if window.pawfireWaits: window.pawfireWaits(Settings.of(&"less_motion"))

# Godot only turns the sound on for keys, the mouse and fingers. Returns whether a controller was enough for this browser.
static func wake_sounds() -> bool:
	if not OS.has_feature("web"): return true
	var window: JavaScriptObject = JavaScriptBridge.get_interface("window")
	return true if window.pawfireWakes and window.pawfireWakes() else false

# Takes away the page's loading screen
static func show_game() -> void:
	if not OS.has_feature("web"): return
	var window: JavaScriptObject = JavaScriptBridge.get_interface("window")
	if window.pawfireArrived: window.pawfireArrived()

static func ask_to_leave(is_at_camp: bool) -> void:
	asks = is_at_camp
	if not OS.has_feature("web"): return
	var window: JavaScriptObject = JavaScriptBridge.get_interface("window")
	if window.pawfireAsks: window.pawfireAsks(is_at_camp)

# Nobody has to be asked when it's what they pressed
func go_to(path: String) -> void:
	ask_to_leave(false)
	window.location.assign(path)

# What the page's address has for something, such as ?camp=BCDFGH, which isn't there anymore after that. The program is told
# with an argument, such as -- --camp=BCDFGH
func take_parameter(called: String) -> String:
	if not window:
		for argument in Arguments.given(): if argument.begins_with("--%s=" % called): return argument.get_slice("=", 1)
		return ""
	var location: JavaScriptObject = window.location
	var taken := ""
	var others: PackedStringArray = []
	for pair in str(location.search).trim_prefix("?").split("&", false):
		if pair.get_slice("=", 0) == called: taken = pair.get_slice("=", 1).uri_decode()
		else: others.append(pair)
	if taken: window.history.replaceState(null, "", "%s%s%s" % [location.pathname, "?" + "&".join(others) if others else "", location.hash])
	return taken

# Sends something that still arrives when the page is being closed
func send_last(path: String, body: String) -> void:
	if not window: return
	var options: JavaScriptObject = JavaScriptBridge.create_object("Object")
	options.method = "PUT"
	options.body = body
	options.keepalive = true
	window.fetch(path, options)
