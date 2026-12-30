class_name DiscordLine
extends RefCounted
# The connection to the Discord app on the same computer, which shows others what its user plays. Discord listens on a socket, or
# on a pipe with Windows. Both sides send frames there: what kind it is and how long, with 32 bits each, and then JSON.

enum { HELLO, FRAME, CLOSE, PING, PONG }

# There's one for each Discord that runs, by its number
const NAME := "discord-ipc-%d"
const MOST := 10
const HEAD := 8
# More than Discord ever says at once, so it must be something else
const LONGEST := 1 << 20
# Where the socket is, by where Discord was installed from
const FOLDERS: Array[String] = [
	"", "app/com.discordapp.Discord", "app/com.discordapp.DiscordCanary", "app/com.discordapp.DiscordPTB", "app/dev.vencord.Vesktop", "snap.discord",
]
# Godot looks for pipes in a folder of its own, and one further up are all the others
const PIPE := "pipe://..\\%s"
# As a file, it only opens if there is one, while Godot would make one of its own up there. Reading from that would wait for Discord, though.
const PIPE_FILE := "\\\\?\\pipe\\%s"

# Where to look instead, for tests
var only := ""
var _socket: StreamPeerUDS
var _pipe: FileAccess
var _came: PackedByteArray = []
# How many answers are still to come. Looking into a pipe that Discord has closed is an error, so that's only done for these.
var _awaited := 0

func is_open() -> bool: return _socket != null or _pipe != null

# Whether there's a Discord to talk to
func open() -> bool:
	close()
	if OS.has_feature("windows"): return _names().any(_open_pipe)
	return _paths().any(_open_socket)

func close() -> void:
	if _socket: _socket.disconnect_from_host()
	if _pipe: _pipe.close()
	_socket = null
	_pipe = null
	_came.clear()
	_awaited = 0

func _names() -> Array: return [only] if only else range(MOST).map(func(i: int) -> String: return NAME % i)

# Only those that are there, as Godot calls it an error to look for the others
func _paths() -> Array:
	if only: return [only] if _has(only) else []
	var folder := "/tmp"
	for name: String in ["XDG_RUNTIME_DIR", "TMPDIR", "TMP", "TEMP"]:
		if not OS.get_environment(name): continue
		folder = OS.get_environment(name)
		break
	var paths := []
	for inside in FOLDERS:
		var there := folder.path_join(inside)
		if not DirAccess.dir_exists_absolute(there): continue
		var files := DirAccess.get_files_at(there)
		for i in MOST: if NAME % i in files: paths.append(there.path_join(NAME % i))
	return paths

static func _has(path: String) -> bool:
	return DirAccess.dir_exists_absolute(path.get_base_dir()) and path.get_file() in DirAccess.get_files_at(path.get_base_dir())

func _open_pipe(name: String) -> bool:
	var there := FileAccess.open(PIPE_FILE % name, FileAccess.READ_WRITE)
	if not there: return false
	there.close()
	_pipe = FileAccess.open(PIPE % name, FileAccess.READ_WRITE)
	return _pipe != null

# One that a crashed Discord left behind takes nobody
func _open_socket(path: String) -> bool:
	var socket := StreamPeerUDS.new()
	if socket.connect_to_host(path) != OK: return false
	socket.poll()
	if socket.get_status() != StreamPeerSocket.STATUS_CONNECTED: return false
	_socket = socket
	return true

# Whether it could be sent. If not, Discord is gone.
func send(kind: int, about: Dictionary) -> bool:
	if not is_open(): return false
	var words := JSON.stringify(about).to_utf8_buffer()
	var bytes := PackedByteArray()
	bytes.resize(HEAD)
	bytes.encode_u32(0, kind)
	bytes.encode_u32(4, words.size())
	bytes.append_array(words)
	if _pipe.store_buffer(bytes) if _pipe else _socket.put_data(bytes) == OK:
		if kind != PONG: _awaited += 1
		return true
	close()
	return false

# What came since the last time, as [kind, about]
func read() -> Array[Array]:
	if not is_open(): return []
	if _pipe:
		var length := _pipe.get_length() if _awaited else 0
		if length: _came.append_array(_pipe.get_buffer(length))
	else:
		_socket.poll()
		if _socket.get_status() != StreamPeerSocket.STATUS_CONNECTED:
			close()
			return []
		if _socket.get_available_bytes(): _came.append_array(_socket.get_data(_socket.get_available_bytes())[1])
	var frames: Array[Array] = []
	while _came.size() >= HEAD:
		var length := _came.decode_u32(4)
		if length > LONGEST:
			close()
			return []
		if _came.size() < HEAD + length: break
		var about: Variant = JSON.parse_string(_came.slice(HEAD, HEAD + length).get_string_from_utf8())
		frames.append([_came.decode_u32(0), about if about is Dictionary else {}])
		_came = _came.slice(HEAD + length)
		_awaited = maxi(0, _awaited - 1)
	return frames
