extends RefCounted
# Newer versions of the program: what there is, what's here already, and getting one. A version is everything but the engine and the
# plugin, as one file that Godot reads after it has started. tools/release.ts makes and signs them.
#
# Nothing in this folder may use anything of the game: what's loaded before a newer version comes stays the old one until the next start.

# Which build this program came with, as in game/build.gd, and what a newer one has to fit: tools/needs.ts
const BUILD := "res://build.txt"
const NEEDS := "res://needs.txt"
# The newest release at GitHub that isn't only a try, and the list that each of them has
const RELEASES := "https://github.com/CuteNikki/pawfire/releases/latest/download/"
const LIST := "update.txt"
const FOLDER := "user://updates"
# What's next to each version there, named after it: its list, when it was last started, how many starts with it in a row went wrong, and
# what has come so far. The number is in the name, as a file can be renamed on a full disk too, while one that's written to loses what it had.
const SIGNED := ".txt"
const TRIED := ".tried"
const STARTS := ".starts-"
const PART := ".part"
# How long to wait for the list and for more of a version, in seconds, and how much of it is loaded and checked in a frame, in
# bytes
const PATIENCE := 2.5
const STALLS := 10.0
const PIECE := 4 << 20
const CHUNK := 8 << 20
# A list is much shorter than this, in bytes
const LIST_MOST := 1 << 16
# Another program may still run with a version that was started so lately, or fetch one, in seconds: they read from it all the time
const LATELY := 86400
# A version that never got to the menu this many times in a row is left out
const TRIES := 3
# Whoever has the other half of this key makes the versions
const KEY := "-----BEGIN PUBLIC KEY-----
MIIBojANBgkqhkiG9w0BAQEFAAOCAY8AMIIBigKCAYEAz9TQ2aIKUN2ZsyN7HHxh
93I61uVSqZ3Q9cKzOdGBSJDWr+GVm0IVKNhvw56SIAO2wzrFvyJU/bjCSVeqxBIX
8P04VrNMVudJfHADIKSJjxv+6+ZrSuAHu6FHeTjxM7i+Mv90R3FD8EOGcs5dwZV0
knB2Ezn4ajjbl7QOH5WvRRhDat5Z97+/tNjBkO/Ku3WfbTwjqPg1HOdPQxAvdflZ
6EILTAhEIIUvLLcfebIwaSawvB4kRnmZn7or+fstMfW+nXjKrWfqxGf1YVGZj+P7
2TAzICIHzp3RU/zasd9RbnoZxNKJJYMac084T7uSaEt+UDig8D3xbMrsWye3T/wO
cDGQf2A5hD/tW7aVrUAeOvYAK60Fyato3t2tMkkqD5JvU0qai70eIGMgVz6d6RrY
ccxF5KNGzowsaTx4IetaFr4gyqzg6+vYa2vFJJYD52A/3w5BuXSIia+NnSMg9LYe
XPP/o3dNBIGxOZxLD7Ua3af50HP7YFmCP2xvSbG0oSOVAgMBAAE=
-----END PUBLIC KEY-----
"

# A version for this system
class Version:
	var build := 0
	var needs := ""
	var file := ""
	var size := 0
	var hash := ""
	# The list it's from, to keep with it
	var list: PackedByteArray

var from := RELEASES
var folder := FOLDER
var system := OS.get_name().to_lower()
var own_build := _own_build()
var needs := FileAccess.get_file_as_string(NEEDS).strip_edges() if FileAccess.file_exists(NEEDS) else ""
# How much of the one that's coming is there, in bytes, and whether to stop that
var loaded := 0
var is_stopped := false
var _key := CryptoKey.new()

func _init(key := KEY) -> void: _key.load_from_string(key, true)

static func _own_build() -> int:
	return FileAccess.get_file_as_string(BUILD).get_slice(" ", 0).to_int() if FileAccess.file_exists(BUILD) else 0

# The signature in base64 on the first line, and then what it's for: { build, needs, files: { linux: { file, size, hash } } }.
# Null if that's from someone else, or nothing for this system.
func read(list: PackedByteArray) -> Version:
	var end := list.find("\n".unicode_at(0))
	if end < 0: return null
	var signature := Marshalls.base64_to_raw(list.slice(0, end).get_string_from_ascii())
	var signed := list.slice(end + 1)
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(signed)
	if not signature or not Crypto.new().verify(HashingContext.HASH_SHA256, context.finish(), signature, _key): return null
	var said: Variant = JSON.parse_string(signed.get_string_from_utf8())
	if not said is Dictionary or not said.get("files") is Dictionary or not said.files.get(system) is Dictionary: return null
	var its: Dictionary = said.files[system]
	var version := Version.new()
	version.build = int(said.get("build", 0))
	version.needs = str(said.get("needs", ""))
	version.file = str(its.get("file", "")).get_file()
	version.size = int(its.get("size", 0))
	version.hash = str(its.get("hash", ""))
	version.list = list
	return version if version.build > 0 and version.file and version.size > 0 else null

func fits(version: Version) -> bool: return version.needs == needs

func path_of(version: Version) -> String: return folder.path_join("%d-%s" % [version.build, version.file])

# The newest one that's here from an earlier start, if it's newer than the program itself and works. With `below`, only what's older.
func kept(below := 0) -> Version:
	var best: Version = null
	for name in _files():
		if not name.ends_with(SIGNED): continue
		var version := read(FileAccess.get_file_as_bytes(folder.path_join(name)))
		if not version or path_of(version).get_file() + SIGNED != name or version.build <= maxi(own_build, best.build if best else 0): continue
		if fits(version) and tries_of(version) < TRIES and _is_all_of(version) and (not below or version.build < below): best = version
	return best

func _files() -> PackedStringArray: return DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray()

func _is_all_of(version: Version) -> bool: return FileAccess.file_exists(path_of(version)) and FileAccess.get_size(path_of(version)) == version.size

# The newest there is, or null if nobody says so in time
func newest(host: Node) -> Version:
	var asks := HTTPRequest.new()
	asks.timeout = PATIENCE
	asks.body_size_limit = LIST_MOST
	host.add_child(asks)
	var version: Version = null
	if asks.request(from + LIST) == OK:
		var answer: Array = await asks.request_completed
		if answer[0] == HTTPRequest.RESULT_SUCCESS and answer[1] == HTTPClient.RESPONSE_OK: version = read(answer[3])
	asks.queue_free()
	return version

# Whether it's here now, as it was meant to be
func fetch(host: Node, version: Version) -> bool:
	loaded = 0
	is_stopped = false
	if DirAccess.make_dir_recursive_absolute(folder) != OK: return false
	# Another program may be at it too
	var part := path_of(version) + ".%d%s" % [OS.get_process_id(), PART]
	var asks := HTTPRequest.new()
	asks.download_file = part
	# Not in a thread: that one can't be stopped while nothing arrives. So there's one piece a frame, which has to be large.
	asks.download_chunk_size = PIECE
	host.add_child(asks)
	var done := []
	asks.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void: done.assign([result, code]))
	var since := 0.0
	var is_there := asks.request(from + version.file) == OK
	while is_there and not done:
		await host.get_tree().process_frame
		since += host.get_process_delta_time()
		if asks.get_downloaded_bytes() > loaded: since = 0.0
		loaded = asks.get_downloaded_bytes()
		if is_stopped or since > STALLS or loaded > version.size:
			asks.cancel_request()
			break
	# At once, as it has the file open for so long, and on Windows nobody else can do anything with that one
	asks.free()
	is_there = is_there and done == [HTTPRequest.RESULT_SUCCESS, HTTPClient.RESPONSE_OK] and await _is_right(host, part, version)
	# If another one has just brought the same and reads from it, that's as good
	if is_there: is_there = DirAccess.rename_absolute(part, path_of(version)) == OK or await _is_right(host, path_of(version), version)
	if is_there: is_there = _starts_of(version) != "" or _note(path_of(version) + STARTS + "0", "")
	if is_there:
		var list := FileAccess.open(path_of(version) + SIGNED, FileAccess.WRITE)
		is_there = list != null and list.store_buffer(version.list)
		if list: list.close()
	if FileAccess.file_exists(part): DirAccess.remove_absolute(part)
	return is_there

func _is_right(host: Node, path: String, version: Version) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() != version.size: return false
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	while file.get_position() < version.size:
		var piece := file.get_buffer(CHUNK)
		if not piece: return false
		context.update(piece)
		await host.get_tree().process_frame
	# For the same reason
	file.close()
	return context.finish().hex_encode() == version.hash

# How many starts with it in a row haven't been to the menu, which sets that back to none: `ProgramStart`
func tries_of(version: Version) -> int:
	var starts := _starts_of(version)
	if starts: return starts.get_slice(STARTS, 1).to_int()
	# From before there were such names
	var note := path_of(version) + TRIED
	return FileAccess.get_file_as_string(note).to_int() if FileAccess.file_exists(note) else 0

func _starts_of(version: Version) -> String:
	for name in _files(): if name.begins_with(path_of(version).get_file() + STARTS): return name
	return ""

# Whether the next start will know of this one
func _count(version: Version, tries: int) -> bool:
	var starts := _starts_of(version)
	var counted := path_of(version) + STARTS + str(tries + 1)
	if not starts: return _note(counted, "")
	# Another program may have been quicker
	return DirAccess.rename_absolute(folder.path_join(starts), counted) == OK or tries_of(version) > tries

static func _note(path: String, what: String) -> bool:
	var note := FileAccess.open(path, FileAccess.WRITE)
	if note: note.store_string(what)
	return note != null

# From now on everything of the game comes out of that one
func use(host: Node, version: Version) -> bool:
	var tries := tries_of(version)
	# Something may have happened to it since it came. Without it and its note, the next start gets it again.
	if tries > 0 and not await _is_right(host, path_of(version), version):
		for name in _files(): if name.begins_with(path_of(version).get_file()): DirAccess.remove_absolute(folder.path_join(name))
		return false
	# A version that doesn't work would be started for ever if nobody could count that. The note doesn't matter as much: if it can't be
	# written, a version that works has to start all the same, as its starts would count as failed ones otherwise.
	if not _count(version, tries): return false
	_note(path_of(version) + TRIED, str(tries + 1))
	return ProjectSettings.load_resource_pack(path_of(version))

# All but that one go, and the one before it, for when that doesn't work. What another program may be using stays for now, and what's
# known of newer ones that don't work.
func tidy(version: Version) -> void:
	var before := kept(version.build) if version else null
	var newest_used := maxi(own_build, version.build if version else 0)
	for name in _files():
		if name.ends_with(PART):
			if not _is_late(name): DirAccess.remove_absolute(folder.path_join(name))
			continue
		var of := name.trim_suffix(SIGNED).trim_suffix(TRIED).get_slice(STARTS, 0)
		var stays := [version, before].any(func(one: Version) -> bool: return one != null and path_of(one).get_file() == of)
		if stays or _is_late(of + TRIED) or (name.ends_with(TRIED) or STARTS in name) and name.get_slice("-", 0).to_int() > newest_used: continue
		DirAccess.remove_absolute(folder.path_join(name))

func _is_late(name: String) -> bool:
	var path := folder.path_join(name)
	return FileAccess.file_exists(path) and Time.get_unix_time_from_system() - FileAccess.get_modified_time(path) < LATELY
