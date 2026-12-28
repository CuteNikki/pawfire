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
# How much is taken over in one frame, in bytes: with Godot's usual 64 KB, that would take seconds
const PIECE := 1 << 22

static var _coming: Dictionary[String, bool] = {}
static var _there: Dictionary[String, bool] = {}

static func files(pack: String) -> PackedStringArray:
	var all := PackedStringArray()
	for path: String in PACKS[pack]:
		if not path.ends_with("/"): all.append(path)
		else: for file in DirAccess.get_files_at(path): all.append(path + file)
	return all

static func is_there(pack: String) -> bool:
	if not _there.get(pack, false): _there[pack] = not OS.has_feature("web") or _has_first(pack)
	return _there[pack]

static func _has_first(pack: String) -> bool:
	var first: String = PACKS[pack][0]
	return DirAccess.dir_exists_absolute(first) if first.ends_with("/") else ResourceLoader.exists(first)

# Waits until everything in a pack is there, and asks for it if nobody has yet
static func arrives(pack: String) -> void:
	var tree: SceneTree = Engine.get_main_loop()
	if not is_there(pack) and not _coming.has(pack):
		_coming[pack] = true
		var waits := AGAIN
		while not await _fetch(pack, tree):
			push_warning("%s didn't come. Trying again in %d s" % [pack, waits])
			await tree.create_timer(waits).timeout
			waits = minf(waits * 2.0, AGAIN_MOST)
		_there[pack] = true
	while not is_there(pack): await tree.process_frame

static func _fetch(pack: String, tree: SceneTree) -> bool:
	var request := HTTPRequest.new()
	# The browser has unpacked what comes already
	request.accept_gzip = false
	request.download_chunk_size = PIECE
	tree.root.add_child(request)
	request.download_file = OS.get_temp_dir().path_join(pack)
	var problem := request.request(BrowserPage.address_of(pack))
	var done: Array = await request.request_completed if problem == OK else [HTTPRequest.RESULT_CANT_CONNECT, 0]
	request.queue_free()
	return done[0] == HTTPRequest.RESULT_SUCCESS and done[1] == HTTPClient.RESPONSE_OK and ProjectSettings.load_resource_pack(request.download_file)
