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
const TRIED := "tried.txt"
# How long to wait for the list and for more of a version, in seconds, and how much of it is loaded and checked in a frame, in
# bytes
const PATIENCE := 2.5
const STALLS := 15.0
const PIECE := 4 << 20
const CHUNK := 8 << 20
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

# The one that's here from an earlier start, if it's newer than the program itself and works
func kept() -> Version:
	var list := folder.path_join(LIST)
	var version := read(FileAccess.get_file_as_bytes(list)) if FileAccess.file_exists(list) else null
	if not version or version.build <= own_build or not fits(version) or tries_of(version) >= TRIES: return null
	var file := FileAccess.open(path_of(version), FileAccess.READ)
	return version if file and file.get_length() == version.size else null

# The newest there is, or null if nobody says so in time
func newest(host: Node) -> Version:
	var asks := HTTPRequest.new()
	asks.timeout = PATIENCE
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
	var part := path_of(version) + ".part"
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
	asks.queue_free()
	is_there = is_there and done == [HTTPRequest.RESULT_SUCCESS, HTTPClient.RESPONSE_OK] and await _is_right(host, part, version)
	if is_there: is_there = DirAccess.rename_absolute(part, path_of(version)) == OK
	if is_there:
		var list := FileAccess.open(folder.path_join(LIST), FileAccess.WRITE)
		is_there = list != null and list.store_buffer(version.list)
		if list: list.close()
	if not is_there: DirAccess.remove_absolute(part)
	return is_there

func _is_right(host: Node, path: String, version: Version) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() != version.size: return false
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	while file.get_position() < version.size:
		context.update(file.get_buffer(CHUNK))
		await host.get_tree().process_frame
	return context.finish().hex_encode() == version.hash

# How many starts with it in a row haven't been to the menu, which takes that note away again: `Main`
func tries_of(version: Version) -> int:
	var path := folder.path_join(TRIED)
	var said := FileAccess.get_file_as_string(path).split(" ") if FileAccess.file_exists(path) else PackedStringArray()
	return said[1].to_int() if said.size() == 2 and said[0].to_int() == version.build else 0

# From now on everything of the game comes out of that one
func use(version: Version) -> bool:
	var tries := tries_of(version) + 1
	var note := FileAccess.open(folder.path_join(TRIED), FileAccess.WRITE)
	if not note: return false
	note.store_string("%d %d" % [version.build, tries])
	note.close()
	return ProjectSettings.load_resource_pack(path_of(version))

# All but that one go, and what's left of any that stopped halfway
func tidy(version: Version) -> void:
	var keeps: Array[String] = [LIST, TRIED]
	if version: keeps.append(path_of(version).get_file())
	for file in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray():
		if file not in keeps: DirAccess.remove_absolute(folder.path_join(file))
