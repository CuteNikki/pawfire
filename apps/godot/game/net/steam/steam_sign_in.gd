extends RefCounted
# Signing in with Steam, which gives the game something that proves to the server who plays: apps/server/src/accounts/steam.ts. Nothing has to
# be typed, and only the ID at Steam gets there. It also connects the other one of Steam and Discord to the player's account.
#
# How signing in goes is shown as for Discord, see ProgramSignIn, with two more ways for it to fail:
#   no_steam: Steam doesn't say who plays, no_steam_here: the server doesn't ask it
# How connecting goes is `session.connecting`: empty, or { state, to: "steam" or "discord" }, where the state is one of
#   starting, waiting: for the browser, taken: that one has an account already, other: this one has another already,
#   canceled: they said no at Discord, over: nobody came back in time, no_steam, failed, often

const SteamLine := preload("res://game/net/steam/steam_line.gd")
const SIGN_IN := "/api/steam-sign-in"
const STEAM := "/api/account/steam"
const DISCORD := "/api/account/discord"
const CONNECTED := "/link/connected"
const NOT_CONNECTED := "/link/not-connected"
# What the server says of a page to open, which has to be one of its own
const PAGE := "^/api/auth/discord/connect\\?link=[\\w-]{43}$"
const RESULTS: Array[String] = ["done", "taken", "other", "canceled"]
# The longest to wait for the browser, in seconds, if the server says something strange
const MOST_LASTS := 3600.0
# Anything on this computer can bring something to the door that the server doesn't know, and so often that it won't look at more. It says
# nothing about the browser, which may still come.
const STILL_WAITS: Array[int] = [HTTPClient.RESPONSE_BAD_REQUEST, HTTPClient.RESPONSE_TOO_MANY_REQUESTS]

var line: SteamLine
var session: Session
# Where the browser brings what it got at Discord, while they connect that
var door := SignInDoor.new(_take)
# What was opened last, for when they have closed it
var page := ""
# When the server doesn't know that page anymore, in ms
var ends_at := 0.0
# How many that came to the door the server is asked about right now
var asks := 0
# Counts up with each try, to know when an answer is for an earlier one
var number := 0
# Opens a page: tests don't want a browser
var opens: Callable = _open

func _init(its_line: SteamLine, its_session: Session) -> void:
	line = its_line
	session = its_session

func step(now: float) -> void:
	door.step(now)
	if session.connecting.get("state") != "waiting" or now < ends_at or asks: return
	number += 1
	door.close()
	_show("over", "discord")

func start() -> void:
	var program := session.accounts.program
	if program.state() == "starting": return
	if program.is_waiting(): program.cancel()
	program.show("starting")
	var answer := await _bring("POST", SIGN_IN)
	# They have picked Discord meanwhile, or closed the game's own page about it
	if program.state() != "starting" or program.secret: return
	match _problem(answer):
		"": await program.finish()
		"off": program.show("no_steam_here")
		var problem: program.show(problem)

func connect_steam() -> void:
	var mine := _begin("steam")
	var answer := await _bring("PUT", STEAM)
	if mine == number: await _end("steam", answer)

func connect_discord() -> void:
	var mine := _begin("discord")
	var answer := await session.api.ask("POST", DISCORD, { port = door.open() })
	if mine != number: return
	var its: Variant = answer.body.get("page") if Api.is_fine(answer) and answer.body is Dictionary else null
	if not its is String or not RegEx.create_from_string(PAGE).search(its) or not Checked.is_number(answer.body.get("seconds")):
		door.close()
		_show("often" if _problem(answer) == "often" else "failed", "discord")
		return
	page = session.api.origin + its
	ends_at = ServerClock.here() + clampf(answer.body.seconds, 0, MOST_LASTS) * 1000
	_show("waiting", "discord")
	open()

func open() -> void: if session.connecting.get("state") == "waiting": opens.call(page)

# Also to have read what went wrong
func cancel() -> void:
	number += 1
	door.close()
	session.update({ connecting = {} })

func _open(address: String) -> void: if not line.show_page(address): OS.shell_open(address)

func _show(state: String, to: String) -> void: session.update({ connecting = { state = state, to = to } })

func _begin(to: String) -> int:
	number += 1
	door.close()
	_show("starting", to)
	return number

# The browser is back from Discord, maybe only to say that nobody wants to. Says where it goes on.
func _take(grant: String) -> String:
	var mine := number
	asks += 1
	var answer := await session.api.ask("PUT", DISCORD, { grant = grant })
	asks -= 1
	if mine != number and _result(answer) == "done":
		# They didn't want to anymore right when it worked
		await session.accounts.check()
		return session.api.origin + CONNECTED
	if mine != number or answer.status in STILL_WAITS: return session.api.origin + NOT_CONNECTED
	var worked := await _end("discord", answer)
	if DisplayServer.get_name() != "headless": DisplayServer.window_move_to_foreground()
	return session.api.origin + (CONNECTED if worked else NOT_CONNECTED)

# Whether it worked
func _end(to: String, answer: Dictionary) -> bool:
	# Whatever else is still on its way is too late
	number += 1
	var mine := number
	# The browser still has to hear where it goes on, on the line that it came on
	door.stop_listening()
	var result := _result(answer)
	if not result: _show(_problem(answer) if _problem(answer) in ["often", "no_steam"] else "failed", to)
	elif result != "done": _show(result, to)
	else:
		await session.accounts.check()
		if mine == number: session.update({ connecting = {} })
	return result == "done"

# Shows the server a ticket. Steam forgets it after that.
func _bring(method: String, path: String) -> Dictionary:
	var ticket: Dictionary = await line.ticket()
	if not ticket: return { status = Api.UNREACHED, body = null, has_no_ticket = true }
	var answer := await session.api.ask(method, path, { ticket = ticket.words })
	line.cancel_ticket(ticket.number)
	return answer

# One of RESULTS, or "" if the server says anything else
static func _result(answer: Dictionary) -> String:
	var said: Variant = answer.body.get("result") if Api.is_fine(answer) and answer.body is Dictionary else null
	return said if said is String and said in RESULTS else ""

static func _problem(answer: Dictionary) -> String:
	if answer.has("has_no_ticket"): return "no_steam"
	if Api.is_fine(answer): return ""
	match answer.status:
		HTTPClient.RESPONSE_NOT_FOUND: return "off"
		HTTPClient.RESPONSE_TOO_MANY_REQUESTS: return "often"
	return "failed"
