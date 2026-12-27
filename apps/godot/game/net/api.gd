class_name Api
extends Node
# What isn't sent through the game's connection: accounts, friends, parties, camps and moderation. `await api.ask(...)` always
# answers, at the latest after TIMEOUT, also if the server can't be reached.

# The server has never answered
const UNREACHED := 0
const TIMEOUT := 20.0
const METHODS := { GET = HTTPClient.METHOD_GET, POST = HTTPClient.METHOD_POST, PUT = HTTPClient.METHOD_PUT, DELETE = HTTPClient.METHOD_DELETE }

var origin: String
var storage: Storage
# The program has to keep them itself, by their names
var cookies := {}
# Those that aren't asking anything right now
var free_ones: Array[HTTPRequest] = []

func _init(its_storage: Storage, its_origin := ServerAddress.origin) -> void:
	storage = its_storage
	origin = its_origin
	process_mode = PROCESS_MODE_ALWAYS
	if not OS.has_feature("web"): cookies = saved_cookies().get(origin, {})

# Each server only gets those that it gave out itself, also if the program is started with another one
func saved_cookies() -> Dictionary: return storage.read_part(Storage.COOKIES)

# What a request from the program says that a browser says by itself: which game it comes from, and who is signed in
func headers() -> PackedStringArray:
	if OS.has_feature("web"): return []
	var said: PackedStringArray = ["Origin: " + origin]
	if cookies: said.append("Cookie: " + "; ".join(cookies.keys().map(func(key: String) -> String: return "%s=%s" % [key, cookies[key]])))
	return said

# { status: such as 200, or UNREACHED, bytes, body: what's in it if it's JSON, or null }
func ask(method: String, path: String, body: Variant = null, more: Dictionary = {}) -> Dictionary:
	var request: HTTPRequest = free_ones.pop_back()
	if not request:
		request = HTTPRequest.new()
		# The browser has unpacked what comes already
		request.accept_gzip = not OS.has_feature("web")
		request.timeout = TIMEOUT
		# Godot would take the cookies along to wherever an answer leads. Nothing here ever leads anywhere.
		if not OS.has_feature("web"): request.max_redirects = 0
		add_child(request)
	var said := headers()
	for header: String in more: said.append("%s: %s" % [header, more[header]])
	var text := "" if body == null else JSON.stringify(body)
	if request.request(origin + path, said, METHODS[method], text) != OK:
		free_ones.append(request)
		# As all others, it answers later and not right away
		await get_tree().process_frame
		return { status = UNREACHED, bytes = PackedByteArray(), body = null }
	var answer: Array = await request.request_completed
	free_ones.append(request)
	var status: int = answer[1] if answer[0] == HTTPRequest.RESULT_SUCCESS else UNREACHED
	keep_cookies(answer[2])
	var json := JSON.new()
	var is_json: bool = status != UNREACHED and json.parse(answer[3].get_string_from_utf8()) == OK
	return { status = status, bytes = answer[3], body = json.data if is_json else null }

static func is_fine(answer: Dictionary) -> bool: return answer.status >= 200 and answer.status < 300

# What was in the answer, or an empty one if that didn't work
func send(method: String, path: String, body: Variant = null, more: Dictionary = {}) -> Dictionary:
	var answer := await ask(method, path, body, more)
	if not is_fine(answer) or not answer.body is Dictionary: return {}
	Looks.read_looks(answer.body)
	return answer.body

# Whether it worked
func change(method: String, path: String, body: Variant = null, more: Dictionary = {}) -> bool: return is_fine(await ask(method, path, body, more))

# Says who a guest is, too
func as_guest() -> Dictionary: return { Protocol.BROWSER_HEADER: storage.read_browser() }

func keep_cookies(answered: PackedStringArray) -> void:
	if OS.has_feature("web"): return
	var before := cookies.duplicate()
	for header in answered:
		if not header.to_lower().begins_with("set-cookie:"): continue
		var parts := header.substr(header.find(":") + 1).split(";")
		var pair := parts[0].strip_edges()
		var key := pair.get_slice("=", 0)
		var value := pair.substr(key.length() + 1)
		var is_over := value == ""
		for part in parts: if part.strip_edges().to_lower() == "max-age=0": is_over = true
		if is_over: cookies.erase(key)
		else: cookies[key] = value
	if cookies != before: storage.write(Storage.COOKIES, saved_cookies().merged({ origin: cookies }, true))
