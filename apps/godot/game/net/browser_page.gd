class_name BrowserPage
extends RefCounted
# What the game needs from the browser it runs in, all through its own interfaces. In the program there's nothing of that.

# How often to look at the connection while nobody looks at the game, in ms
const BACKGROUND := 1000
# How long to wait for shaders at most, in ms
const SHADERS := 15_000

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

# Browsers stop all games in tabs that nobody looks at, but the camp goes on
func run_in_background(step: Callable) -> void:
	if not window: return
	var callback := JavaScriptBridge.create_callback(func(_arguments: Array) -> void: if window.document.hidden: step.call())
	callbacks.append(callback)
	window.setInterval(callback, BACKGROUND)

# Waits until the page has compiled what the first picture needs, which it only does the first time (tools/shaders/page.ts)
static func wait_for_shaders() -> void:
	if not OS.has_feature("web"): return
	var shaders: JavaScriptObject = JavaScriptBridge.get_interface("window").pawfireShaders
	while shaders and shaders.areComing and Time.get_ticks_msec() < SHADERS: await Engine.get_main_loop().process_frame

# After the first picture, those that are needed later
static func compile_other_shaders() -> void:
	if not OS.has_feature("web"): return
	var shaders: JavaScriptObject = JavaScriptBridge.get_interface("window").pawfireShaders
	if shaders: shaders.goOn()

func go_to(path: String) -> void: window.location.assign(path)

# What the page's address has for something, such as ?camp=BCDFGH, which isn't there anymore after that. The program is told
# with an argument, such as -- --camp=BCDFGH
func take_parameter(called: String) -> String:
	if not window:
		for argument in OS.get_cmdline_user_args(): if argument.begins_with("--%s=" % called): return argument.get_slice("=", 1)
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
