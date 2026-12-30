class_name SignInDoor
extends RefCounted
# Where the browser on this computer brings what lets the program into the player's account, see ProgramSignIn. It's a tiny web
# server that only this computer can reach, for as long as the program waits, and all it does is to send the browser on to a page
# that says how it went.

const HERE := "127.0.0.1"
# What the server has the browser ask for. Whoever else on this computer asks for something doesn't know what's in there.
const ASKED := "^GET /\\?grant=([\\w-]{43}) HTTP/1\\.[01]\r\n"
const END := "\r\n\r\n"
const LONGEST := 16_384
# How long someone can take to ask, in ms. Browsers also come without asking for anything, to be quicker once they do.
const PATIENCE := 10_000.0
const MOST := 16
const LEAD_ON := "HTTP/1.1 302 Found\r\nLocation: %s\r\nReferrer-Policy: no-referrer\r\nCache-Control: no-store\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"
const NOTHING := "HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"

class Caller:
	var line: StreamPeerTCP
	var came: PackedByteArray = []
	var until := 0.0

# Gets what the browser has brought, and says where it goes next. Can be awaited.
var take: Callable
var _server := TCPServer.new()
var _callers: Array[Caller] = []

func _init(its_take: Callable) -> void: take = its_take

# The port, which the system picks, or 0 if there's none to be had
func open() -> int: return _server.get_local_port() if _server.listen(0, HERE) == OK else 0

func close() -> void:
	stop_listening()
	_callers.clear()

# Whoever is there already still gets an answer
func stop_listening() -> void: _server.stop()

func step(now: float) -> void:
	while _server.is_listening() and _server.is_connection_available():
		var caller := Caller.new()
		caller.line = _server.take_connection()
		caller.until = now + PATIENCE
		if _callers.size() < MOST: _callers.append(caller)
	for caller: Caller in _callers.duplicate():
		if not _hear(caller) or now > caller.until: _callers.erase(caller)

# Whether there's still something to wait for
func _hear(caller: Caller) -> bool:
	caller.line.poll()
	if caller.line.get_status() != StreamPeerSocket.STATUS_CONNECTED: return false
	var length := caller.line.get_available_bytes()
	if length > 0: caller.came.append_array(caller.line.get_data(length)[1])
	var words := caller.came.get_string_from_ascii()
	if not words.contains(END): return caller.came.size() < LONGEST
	var asked := RegEx.create_from_string(ASKED).search(words)
	if asked: _lead_on(caller.line, asked.get_string(1))
	else: _say(caller.line, NOTHING)
	return false

func _lead_on(line: StreamPeerTCP, grant: String) -> void: _say(line, LEAD_ON % await take.call(grant))

# What was said still arrives after this
static func _say(line: StreamPeerTCP, words: String) -> void:
	line.poll()
	if line.get_status() == StreamPeerSocket.STATUS_CONNECTED: line.put_data(words.to_ascii_buffer())
	line.disconnect_from_host()
