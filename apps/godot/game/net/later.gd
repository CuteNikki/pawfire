class_name Later
extends RefCounted
# What the browser gets only once there's something to see: packs next to its page, for the first one to be small. `tools/pack.gd`
# makes them, and what's in them is left out by `export_presets.cfg`. Programs have all of it from the beginning.

# What only camps need, and the seasons' decorations
const THINGS := "things.pck"
const SOUNDS := "sounds.pck"
const PACKS: Dictionary[String, Array] = {
	THINGS: [
		"res://made/doing/blahaj.res", "res://made/doing/boots.res", "res://made/doing/fish.res", "res://made/doing/foods.res",
		"res://made/things/christmas.res", "res://made/things/easter.res", "res://made/things/halloween.res",
		"res://made/things/pride.res", "res://made/things/valentines.res",
	],
	# Folders, with everything in them
	SOUNDS: ["res://made/sounds/later/", "res://made/music/"],
}
# After how long to try again, in seconds: a little longer each time
const AGAIN := 1.0
const AGAIN_MOST := 10.0
# A try of which nothing has come for so long is given up, in seconds. However slow a line is, something always does.
const STALLS := 12.0
# What a frame counts for at most then, as there are none while nobody looks at the game
const FRAME_MOST := 0.25
# How much is taken over in one frame, in bytes: with Godot's usual 64 KB, that would take seconds
const PIECE := 1 << 22

# Whether the game has a pack already, where it is otherwise, and where it goes. Tests change them.
static var has: Callable = _has_first if OS.has_feature("web") else func(_pack: String) -> bool: return true
static var address_of: Callable = BrowserPage.address_of
static var folder := OS.get_temp_dir()
static var _coming: Dictionary[String, bool] = {}
static var _there: Dictionary[String, bool] = {}
# Those that someone has waited for in vain already
static var _late: Dictionary[String, bool] = {}

static func files(pack: String) -> PackedStringArray:
	var all := PackedStringArray()
	for path: String in PACKS[pack]:
		if not path.ends_with("/"): all.append(path)
		else: for file in DirAccess.get_files_at(path): all.append(path + file)
	return all

static func is_there(pack: String) -> bool:
	if not _there.get(pack, false): _there[pack] = has.call(pack)
	return _there[pack]

static func _has_first(pack: String) -> bool:
	var first: String = PACKS[pack][0]
	return DirAccess.dir_exists_absolute(first) if first.ends_with("/") else ResourceLoader.exists(first)

# Waits until everything in a pack is there, and asks for it if nobody has yet. With `most`, it's no longer than so many seconds, and
# only once, as whoever waited in vain has seen that it takes a while. Returns whether it's there.
static func arrives(pack: String, most := INF) -> bool:
	if is_there(pack): return true
	if not _coming.has(pack): _bring(pack)
	if most < INF and _late.has(pack): return false
	var tree: SceneTree = Engine.get_main_loop()
	var waited := 0.0
	while not is_there(pack):
		if waited >= most:
			_late[pack] = true
			return false
		await tree.process_frame
		waited += tree.root.get_process_delta_time()
	return true

# Calls `then` once a pack is there, right away if it is, and not at all if whoever wanted that is gone
static func when_there(pack: String, then: Callable) -> void:
	await arrives(pack)
	if then.is_valid(): then.call()

static func _bring(pack: String) -> void:
	_coming[pack] = true
	var tree: SceneTree = Engine.get_main_loop()
	var waits := AGAIN
	while not await _fetch(pack, tree):
		push_warning("%s didn't come. Trying again in %d s" % [pack, waits])
		await tree.create_timer(waits).timeout
		waits = minf(waits * 2.0, AGAIN_MOST)
	_there[pack] = true

static func _fetch(pack: String, tree: SceneTree) -> bool:
	var request := HTTPRequest.new()
	# The browser has unpacked what comes already
	request.accept_gzip = false
	request.download_chunk_size = PIECE
	tree.root.add_child(request)
	request.download_file = folder.path_join(pack)
	var ending: Array[int] = []
	request.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void: ending.assign([result, code]))
	if request.request(address_of.call(pack)) != OK: ending.assign([HTTPRequest.RESULT_CANT_CONNECT, 0])
	var got := 0
	var still := 0.0
	while not ending and still < STALLS:
		await tree.process_frame
		still += minf(tree.root.get_process_delta_time(), FRAME_MOST)
		if request.get_downloaded_bytes() == got: continue
		got = request.get_downloaded_bytes()
		still = 0.0
	if not ending: request.cancel_request()
	request.queue_free()
	return ending == [HTTPRequest.RESULT_SUCCESS, HTTPClient.RESPONSE_OK] and ProjectSettings.load_resource_pack(request.download_file)
