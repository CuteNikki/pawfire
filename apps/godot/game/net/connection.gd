class_name Connection
extends RefCounted
# The line to the game server, which picks itself up when it breaks. Whoever has one calls
# `step` every frame, which is when everything below happens.

# The first message of every connection is what `hello` returns, a dictionary, given whether it's back at the same camp
var hello: Callable
# What the server said. `arrived` is when, on this device's clock.
signal heard(event: Dictionary, arrived: float)
# The connection was lost while they were in, and is being tried again
signal lost
# The server has them come once more, as something about who they are has changed
signal sent_back
# It's over: they can't come in, were sent out, or the server can't be reached. One of REASONS, "sent-out" or "unreachable".
signal failed(reason: String)
# It ended, and nobody knows whether the server ever got that message
signal unheard(event: Dictionary)

# Waits between tries to reconnect, in ms. After the last one it gives up.
const RETRIES: Array[float] = [500.0, 1000.0, 2000.0, 4000.0, 8000.0, 8000.0, 8000.0]
# How much sooner or later than that, as a part of it, so that not everyone knocks at once after the server was gone
const SPREAD := 0.5
# How long a server can take to let someone in, and to answer at all, in ms. One that doesn't understand them never does, and some
# connections just go silent, such as when the Wi-Fi changes, which nothing else would tell for minutes. A server that's only busy
# for a while has time to catch up.
const ANSWERS_WITHIN := 15000.0
# How long it can be quiet until the server is asked whether it's still there, in ms
const ASKS_AFTER := 4000.0
# From one step to the next, no more than this counts as waiting, in ms: a tab that slept, a computer that did and a game that
# stood still while loading heard nothing, whatever the server said
const LONGEST_STEP := 250.0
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
# What is done about someone that sends them out. The server says so and closes a moment later, and doesn't listen until then.
const ENDS := { game = Protocol.CLOSE_BANNED, kick = Protocol.CLOSE_KICKED }
# Who sent someone out is only in the server's words. Godot forgets the messages that come together with the end of a connection,
# so what older servers say about it right before that is never heard.
const BY_MODERATOR := "They were sent out"
const SENT_OUT := "sent-out"
# What is written, which nobody wants to see vanish without a word
const WRITTEN: Array[String] = ["chat", "friend-chat", "party-chat"]

var address: String
# The camp it leads to, { code, name }, or empty for everyone's
var to := {}
# What goes along when the connection begins, which only the program has to say itself: who is signed in, and where from
var headers: PackedStringArray
var line: Line
var tries := 0
# Whether it has ended, and isn't tried again
var is_over := false
# When to try again, or 0
var retry_at := 0.0
var was_welcomed := false
var has_greeted := false
# When to give up on a server that hasn't let the player in, or 0
var patience_ends_at := 0.0
# Since when nothing has arrived, and what the line's `signs` were then
var quiet_since := 0.0
# When the server was asked whether it's still there, or 0 if something has arrived since
var asked_at := 0.0
var signs := 0
var stepped_at := ServerClock.here()
# What was written and may not have arrived yet: [message, which of the line's answers says that it did]
var unsure: Array[Array] = []
# Whether the server is from before there was something that they can wear
var is_older := false

func _init(says: Callable, its_address := ServerAddress.socket_of(), its_headers := PackedStringArray()) -> void:
	hello = says
	address = its_address
	headers = its_headers
	open()

func send(event: Dictionary) -> void:
	if not is_open():
		if event.type in WRITTEN: unheard.emit(event)
		return
	if is_older and event.type == "look": event = event.merged({ look = Looks.older_look(event.look) }, true)
	line.send(JSON.stringify(event))
	if event.type in WRITTEN: unsure.append([event, line.ask_after()])

# Says who comes. An older server doesn't answer if they wear something that it doesn't know, so it hears about them without that,
# too: servers go by the first one who joins on a connection, and by the last one in the menu.
func greet() -> void:
	var event: Dictionary = hello.call(was_welcomed)
	var both: Array[Dictionary] = [event]
	var older := event.merged({ look = Looks.older_look(event.look) }, true)
	if older.look != event.look: both.insert(1 if event.type == "join" else 0, older)
	for one in both: send(one)
	if event.type == "join": patience_ends_at = ServerClock.here() + ANSWERS_WITHIN
	else: ping()

# Whether the server listens to what the player does. It doesn't until it was told who they are, and has let them in again.
func is_heard() -> bool: return is_open() and has_greeted and tries == 0

func is_open() -> bool: return line != null and line.state() == WebSocketPeer.STATE_OPEN

# Asks the server for an answer, for `delay` to say how long that takes, in ms. That's -1 until it's known.
func ping() -> void: if is_open(): line.ask()
func delay() -> float: return line.delay() if line else -1.0

# Without `failed` or anything else after it
func close() -> void:
	retry_at = 0
	patience_ends_at = 0
	is_over = true
	if line: line.close()
	line = null
	_tell_unheard()

# It isn't sent again: the server may have got it and only been too slow to say so, and whoever a whisper was for, or whoever wrote
# it, may be someone else by then
func _tell_unheard() -> void:
	var all := unsure
	unsure = []
	for one in all: unheard.emit(one[0])

func open() -> void:
	retry_at = 0
	is_over = false
	has_greeted = false
	line = Line.new()
	signs = 0
	quiet_since = ServerClock.here()
	asked_at = 0
	if not line.open(address, headers): closed(-1)

func step() -> void:
	var now := ServerClock.here()
	var paused := maxf(now - stepped_at - LONGEST_STEP, 0)
	stepped_at = now
	quiet_since += paused
	if asked_at > 0: asked_at += paused
	if patience_ends_at > 0: patience_ends_at += paused
	if retry_at > 0 and now >= retry_at: open()
	if not line: return
	# Whoever hears something may close this, or open it again
	var current := line
	var state := current.state()
	if state == WebSocketPeer.STATE_OPEN and not has_greeted:
		has_greeted = true
		greet()
	if current.signs() != signs:
		signs = current.signs()
		quiet_since = now
		asked_at = 0
		# Servers from before there were answers never say so
		var answers := current.answers()
		unsure = unsure.filter(func(one: Array) -> bool: return delay() >= 0 and one[1] > answers)
	for packet: Array in current.take():
		if line != current: return
		hear(Protocol.read(packet[0], packet[1]), packet[2])
	if line == current and state == WebSocketPeer.STATE_CLOSED:
		var ending := current.ending()
		closed(ending[0], ending[1])
	elif line == current and (patience_ends_at > 0 and now > patience_ends_at or _is_silent(now)):
		current.close()
		closed(-1)
	elif line == current and asked_at == 0 and is_open() and now - quiet_since > ASKS_AFTER:
		asked_at = now
		ping()

# Whether nobody is there anymore. Servers from before there were answers never give any.
func _is_silent(now: float) -> bool:
	if not is_open(): return now - quiet_since > ANSWERS_WITHIN
	return asked_at > 0 and now - asked_at > ANSWERS_WITHIN and delay() >= 0

func hear(event: Dictionary, now: float) -> void:
	if event.is_empty(): return
	if event.type == "welcome":
		patience_ends_at = 0
		# One that knows glasses says of everyone whether they wear any
		is_older = event.players.any(func(player: Dictionary) -> bool: return not player.look.has("glasses"))
		was_welcomed = true
		tries = 0
		ping()
	# These come all the time, and have none
	if event.type != "moves": Looks.read_looks(event)
	heard.emit(event, now)
	if event.type == "measure" and not event.lifted and ENDS.has(event.measure) and line: closed(ENDS[event.measure], BY_MODERATOR)

func closed(code: int, why := "") -> void:
	patience_ends_at = 0
	if code == Protocol.CLOSE_AGAIN: sent_back.emit()
	var reason: String = REASONS.get(code, UNREACHABLE)
	if reason == "kicked" and why == BY_MODERATOR: reason = SENT_OUT
	# Whoever is sent back comes again also if they weren't let in yet
	if reason != UNREACHABLE or not was_welcomed and code != Protocol.CLOSE_AGAIN or tries >= RETRIES.size():
		close()
		failed.emit(reason)
		return
	line = null
	retry_at = ServerClock.here() + RETRIES[tries] * randf_range(1 - SPREAD, 1 + SPREAD)
	tries += 1
	if tries == 1 and was_welcomed: lost.emit()
	_tell_unheard()
