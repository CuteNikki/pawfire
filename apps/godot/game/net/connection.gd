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

var address: String
# What goes along when the connection begins, which only the program has to say itself: who is signed in, and where from
var headers: PackedStringArray
var line: Line
var tries := 0
# When to try again, or 0
var retry_at := 0.0
var was_welcomed := false
var has_greeted := false

func _init(says: Callable, its_address := ServerAddress.socket_of(), its_headers := PackedStringArray()) -> void:
	hello = says
	address = its_address
	headers = its_headers
	open()

func send(event: Dictionary) -> void:
	if is_open(): line.send(JSON.stringify(event))

func is_open() -> bool: return line != null and line.state() == WebSocketPeer.STATE_OPEN

# Asks the server for an answer, for `delay` to say how long that takes, in ms. That's -1 until it's known.
func ping() -> void: if is_open(): line.ask()
func delay() -> float: return line.delay() if line else -1.0

# Without `failed` or anything else after it
func close() -> void:
	retry_at = 0
	if line: line.close()
	line = null

func open() -> void:
	retry_at = 0
	has_greeted = false
	line = Line.new()
	if not line.open(address, headers): closed(-1)

func step() -> void:
	if retry_at > 0 and ServerClock.here() >= retry_at: open()
	if not line: return
	# Whoever hears something may close this, or open it again
	var current := line
	var state := current.state()
	if state == WebSocketPeer.STATE_OPEN and not has_greeted:
		has_greeted = true
		send(hello.call(was_welcomed))
	for packet: Array in current.take():
		if line != current: return
		hear(Protocol.read(packet[0], packet[1]), packet[2])
	if line == current and state == WebSocketPeer.STATE_CLOSED:
		var ending := current.ending()
		closed(ending[0], ending[1])

func hear(event: Dictionary, now: float) -> void:
	if event.is_empty(): return
	if event.type == "welcome":
		was_welcomed = true
		tries = 0
	# These come all the time, and have none
	if event.type != "moves": Looks.read_looks(event)
	heard.emit(event, now)

func closed(code: int, why := "") -> void:
	var reason: String = REASONS.get(code, UNREACHABLE)
	if reason == "kicked" and why == BY_MODERATOR: reason = SENT_OUT
	if reason != UNREACHABLE or not was_welcomed or tries >= RETRIES.size():
		close()
		failed.emit(reason)
		return
	line = null
	retry_at = ServerClock.here() + RETRIES[tries]
	tries += 1
	if tries == 1: lost.emit()
