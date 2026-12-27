class_name Connection
extends RefCounted
# apps/game/src/net/connection.ts: the line to the game server, which picks itself up when it breaks. Whoever has one calls
# `step` every frame, which is when everything below happens.

# The first message of every connection is what `hello` returns, a dictionary, given whether it's back at the same camp
var hello: Callable
# What the server said. `arrived` is when, on this device's clock.
signal heard(event: Dictionary, arrived: float)
# The connection was lost, and is being tried again
signal lost
# It's over: they can't come in, were sent out, or the server can't be reached. One of REASONS, "sent-out" or "unreachable".
signal failed(reason: String)

# Waits between tries to reconnect, in ms. After the last one it gives up.
const RETRIES: Array[float] = [500.0, 1000.0, 2000.0, 4000.0, 8000.0, 8000.0, 8000.0]
# Why the server doesn't want to go on
const REASONS := {
	Protocol.CLOSE_FULL: "full",
	Protocol.CLOSE_GONE: "gone",
	Protocol.CLOSE_BLOCKED: "blocked",
	Protocol.CLOSE_GUEST: "guest",
	Protocol.CLOSE_BANNED: "banned",
	Protocol.CLOSE_KICKED: "kicked",
	Protocol.CLOSE_ELSEWHERE: "elsewhere",
}
const UNREACHABLE := "unreachable"
# Who sent someone out is only in the server's words. Godot forgets the messages that come together with the end of a connection,
# so what the server says about it right before that is never heard.
const BY_MODERATOR := "They were sent out"
const SENT_OUT := "sent-out"
# How much can arrive between two frames: a few minutes of a full camp, for tabs in the background, which hardly get any
const HOLDS := 1 << 22
const HOLDS_PACKETS := 1 << 14

var address: String
# What goes along when the connection begins, which only the program has to say itself: who is signed in, and where from
var headers: PackedStringArray
var socket: WebSocketPeer
var tries := 0
# When to try again, or 0
var retry_at := 0.0
var was_welcomed := false
var has_greeted := false
# When the last question was asked that isn't answered yet, or 0
var pinged_at := 0.0
var last_delay := -1.0

func _init(says: Callable, its_address := ServerAddress.socket_of(), its_headers := PackedStringArray()) -> void:
	hello = says
	address = its_address
	headers = its_headers
	open()

func send(event: Dictionary) -> void:
	if is_open(): socket.send_text(JSON.stringify(event))

func is_open() -> bool: return socket != null and socket.get_ready_state() == WebSocketPeer.STATE_OPEN

# Asks the server for an answer, unless one is still on its way, for `delay` to say how long that takes
func ping() -> void:
	if pinged_at > 0 or not is_open(): return
	pinged_at = ServerClock.here()
	send({ type = "ping" })

# How long the last answer took, in ms, or how long the next one has been taking if that's more. -1 until that's known.
func delay() -> float:
	if last_delay < 0 or pinged_at == 0: return last_delay
	return maxf(last_delay, ServerClock.here() - pinged_at)

# Without `failed` or anything else after it
func close() -> void:
	retry_at = 0
	if socket: socket.close()
	socket = null

func open() -> void:
	retry_at = 0
	pinged_at = 0
	last_delay = -1
	has_greeted = false
	socket = WebSocketPeer.new()
	socket.inbound_buffer_size = HOLDS
	socket.max_queued_packets = HOLDS_PACKETS
	if not OS.has_feature("web"): socket.handshake_headers = headers
	if socket.connect_to_url(address) != OK: closed(-1)

func step() -> void:
	if retry_at > 0 and ServerClock.here() >= retry_at: open()
	if not socket: return
	# Whoever hears something may close this, or open it again
	var current := socket
	current.poll()
	var state := current.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN and not has_greeted:
		has_greeted = true
		send(hello.call(was_welcomed))
	var now := ServerClock.here()
	while socket == current and current.get_available_packet_count() > 0:
		var packet := current.get_packet()
		hear(Protocol.read(packet, current.was_string_packet()), now)
	if socket == current and state == WebSocketPeer.STATE_CLOSED: closed(current.get_close_code(), current.get_close_reason())

func hear(event: Dictionary, now: float) -> void:
	if event.is_empty(): return
	if event.type == "pong":
		if pinged_at > 0: last_delay = now - pinged_at
		pinged_at = 0
		return
	if event.type == "welcome":
		was_welcomed = true
		tries = 0
	heard.emit(event, now)

func closed(code: int, why := "") -> void:
	var reason: String = REASONS.get(code, UNREACHABLE)
	if reason == "kicked" and why == BY_MODERATOR: reason = SENT_OUT
	if reason != UNREACHABLE or not was_welcomed or tries >= RETRIES.size():
		close()
		failed.emit(reason)
		return
	socket = null
	retry_at = ServerClock.here() + RETRIES[tries]
	tries += 1
	if tries == 1: lost.emit()
