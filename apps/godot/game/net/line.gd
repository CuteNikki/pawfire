class_name Line
extends RefCounted
# A socket that is listened to all the time, by a thread of its own: what arrives gets the time it really arrived at, however long
# the game takes for a picture. Browsers have no threads for this, so there it's only as often as `take` is called.

# How long the thread rests between two looks, in microseconds
const RESTS := 500
# How long it waits for the other side when it's closed, in ms
const LINGERS := 500
# How much can arrive between two looks: a few minutes of a full camp, for tabs in the background, which hardly get any
const HOLDS := 1 << 22
const HOLDS_PACKETS := 1 << 14
const ASKS := "{\"type\":\"ping\"}"
const ANSWERS := "{\"type\":\"pong\"}"

# Those with a thread, which has to be waited for once it's done, and can't do that itself
static var _open: Array[Line] = []

var _thread: Thread
var _socket := WebSocketPeer.new()
var _lock := Mutex.new()
var _state := WebSocketPeer.STATE_CONNECTING
# [bytes, whether that's text, when it arrived]
var _arrived: Array[Array] = []
var _leaving: PackedStringArray = []
var _closes := false
var _is_threaded := not OS.has_feature("web")
# When the question went out that has no answer yet, or 0, and how long the last answer took, in ms
var _asked_at := 0.0
var _delay := -1.0
# How often something has arrived, answers included
var _signs := 0
# How many questions there were, and how many answers. They come in the same order.
var _questions := 0
var _answers := 0

# Returns whether there's a chance that it works
func open(address: String, headers: PackedStringArray) -> bool:
	_socket.inbound_buffer_size = HOLDS
	_socket.max_queued_packets = HOLDS_PACKETS
	if _is_threaded: _socket.handshake_headers = headers
	if _socket.connect_to_url(address) != OK: return false
	if _is_threaded:
		_forget(func(old: Line) -> bool: return not old._thread.is_alive())
		_open.append(self)
		_thread = Thread.new()
		_thread.start(_listen)
	return true

static func _forget(which: Callable) -> void:
	for old: Line in _open.filter(which):
		old._thread.wait_to_finish()
		_open.erase(old)

# Before the program ends: until all that were closed really are
static func wait_for_closed() -> void: _forget(func(old: Line) -> bool: return old._closes or not old._thread.is_alive())

func _listen() -> void:
	var until := INF
	while true:
		_look()
		_lock.lock()
		# What they said right before that goes out first
		if _closes and until == INF and not (_leaving and _state == WebSocketPeer.STATE_OPEN):
			_socket.close()
			until = ServerClock.here() + LINGERS
		var is_over := _state == WebSocketPeer.STATE_CLOSED or ServerClock.here() > until
		_lock.unlock()
		if is_over: return
		OS.delay_usec(RESTS)

func _look() -> void:
	_socket.poll()
	var now := ServerClock.here()
	var state := _socket.get_ready_state()
	var news: Array[Array] = []
	var signs := 0
	while _socket.get_available_packet_count() > 0:
		signs += 1
		var packet := _socket.get_packet()
		var is_text := _socket.was_string_packet()
		if is_text and packet.size() == ANSWERS.length() and packet.get_string_from_utf8() == ANSWERS: _answer(now)
		else: news.append([packet, is_text, now])
	_lock.lock()
	_arrived.append_array(news)
	_signs += signs
	_state = state
	var leaving := _leaving
	if state == WebSocketPeer.STATE_OPEN: _leaving = []
	else: leaving = []
	_lock.unlock()
	for text in leaving:
		# The one before may have shown that nobody is there anymore
		if _socket.get_ready_state() != WebSocketPeer.STATE_OPEN: return
		if text == ASKS: _ask(ServerClock.here())
		_socket.send_text(text)

func _ask(now: float) -> void:
	_lock.lock()
	if _asked_at == 0: _asked_at = now
	_lock.unlock()

func _answer(now: float) -> void:
	_lock.lock()
	if _asked_at > 0: _delay = now - _asked_at
	_asked_at = 0
	_answers += 1
	_lock.unlock()

# --- For the game

func send(text: String) -> void:
	_lock.lock()
	_leaving.append(text)
	_lock.unlock()
	if not _is_threaded: _look()

func state() -> WebSocketPeer.State:
	if not _is_threaded: _look()
	_lock.lock()
	var now := _state
	_lock.unlock()
	return now

# Everything that has arrived since the last time
func take() -> Array[Array]:
	_lock.lock()
	var all := _arrived
	_arrived = []
	_lock.unlock()
	return all

# Another number each time the other side has given a sign of life
func signs() -> int:
	_lock.lock()
	var now := _signs
	_lock.unlock()
	return now

# Asks for an answer, unless one is still on its way
func ask() -> void:
	_lock.lock()
	var is_asking := _asked_at > 0 or ASKS in _leaving
	_lock.unlock()
	if not is_asking: ask_after()

# Asks in any case. Returns which answer it is that says that everything until now has arrived, for `answers` to get there.
func ask_after() -> int:
	_questions += 1
	send(ASKS)
	return _questions

func answers() -> int:
	_lock.lock()
	var now := _answers
	_lock.unlock()
	return now

# How long the last answer took, in ms, or how long the next one has been taking if that's more. -1 until that's known.
func delay() -> float:
	_lock.lock()
	var now := _delay if _delay < 0 or _asked_at == 0 else maxf(_delay, ServerClock.here() - _asked_at)
	_lock.unlock()
	return now

func close() -> void:
	_lock.lock()
	_closes = true
	_lock.unlock()
	if not _is_threaded: _socket.close()

# Once it's closed: [code, reason]
func ending() -> Array: return [_socket.get_close_code(), _socket.get_close_reason()]
