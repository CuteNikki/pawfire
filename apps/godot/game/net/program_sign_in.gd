class_name ProgramSignIn
extends RefCounted
# Signing in with the program, which never sees the cookies of a browser: it opens the website, where the player signs in with
# Discord, or only says yes if they already are. The browser then brings something to the program that lets it in: see SignInDoor.
# On another device, the player types a code there instead, and the program asks the server meanwhile whether they have. Only
# this program can get in either way, as nobody else knows its secret: the server got to know what it hashes to. It's never shown,
# saved or put into an address. The session comes as a cookie, which `Api` keeps. See apps/server/src/program in Pawfire.
#
# What's shown is `session.signing_in`: empty, or { state, code, address, is_easy }. The state is one of
#   starting, waiting: with the code and where to type it in on another device, and whether the browser here can do without
#   over: nobody said yes in time, or they said no
#   failed, often: too many tries, too_old: the server can't do that yet

const START := "/api/program-sign-in"
const FETCH := "/api/program-sign-in/session"
const CANCEL := "/api/program-sign-in/cancel"
const PAGE := "/link"
const DONE := "/link/done"
const CODE := "^[A-Z]{4}-[A-Z]{4}$"
const SECRET_BYTES := 32
# What the page calls this device. Consoles are another one.
const DEVICES := { "Windows": "windows", "Linux": "linux", "macOS": "mac" }
# How often to ask, in seconds, if the server says something strange
const LEAST_ASKED := 1.0
const MOST_ASKED := 30.0
const MOST_LASTS := 3600.0

var session: Session
var secret := ""
# Counts up with each try, to know when an answer is for an earlier one
var number := 0
# When it's over, how long to wait in between, and when to ask again, all in ms
var ends_at := 0.0
var ask_every := 0.0
var ask_at := 0.0
var is_asking := false
# While they are signing in
var door := SignInDoor.new(_take)
# Tests don't want a browser
var opens := true

func _init(its_session: Session) -> void: session = its_session

func state() -> String: return session.signing_in.get("state", "")
func is_waiting() -> bool: return state() == "waiting"

func show(next: String) -> void:
	if next != "waiting":
		secret = ""
		if next != "starting": door.close()
	session.update({ signing_in = { state = next } })

static func new_secret() -> String:
	return Marshalls.raw_to_base64(Crypto.new().generate_random_bytes(SECRET_BYTES)).replace("+", "-").replace("/", "_").trim_suffix("=")

func start() -> void:
	if state() == "starting" or is_waiting(): return
	number += 1
	var mine := number
	show("starting")
	secret = new_secret()
	door.close()
	var port := door.open()
	var about := { secretHash = secret.sha256_text(), device = DEVICES.get(OS.get_name(), "other") }
	if port: about.port = port
	var answer := await session.api.ask("POST", START, about)
	if mine != number: return
	var body: Dictionary = answer.body if answer.body is Dictionary else {}
	var code: Variant = body.get("code")
	if answer.status == HTTPClient.RESPONSE_NOT_FOUND: show("too_old")
	elif answer.status == HTTPClient.RESPONSE_TOO_MANY_REQUESTS: show("often")
	# It goes into an address that the computer opens, so it has to be nothing but a code
	elif not Api.is_fine(answer) or not code is String or not RegEx.create_from_string(CODE).search(code) or not Checked.is_number(body.get("seconds")) or not Checked.is_number(body.get("askEvery")): show("failed")
	else:
		var now := ServerClock.here()
		ends_at = now + clampf(body.seconds, 0, MOST_LASTS) * 1000
		ask_every = clampf(body.askEvery, LEAST_ASKED, MOST_ASKED) * 1000
		ask_at = now + ask_every
		session.update({ signing_in = { state = "waiting", code = code, address = session.api.origin.get_slice("://", 1) + PAGE, is_easy = body.get("handsOver") == true } })
		open()

# Also when the player has closed the page. Always our own server's, whatever that has said.
func open() -> void: if is_waiting() and opens: OS.shell_open("%s%s?code=%s" % [session.api.origin, PAGE, session.signing_in.code])

# The page that may still be open doesn't work anymore either
func cancel() -> void:
	number += 1
	door.close()
	if secret: session.api.ask("POST", CANCEL, { secret = secret })
	secret = ""
	session.update({ signing_in = {} })

# The player comes back to the game, mostly from saying yes
func ask_now() -> void: ask_at = 0

func step(now: float) -> void:
	door.step(now)
	if is_waiting() and not is_asking and now >= ask_at: ask()

# A browser on this computer has something that lets the program in. Says where it goes on.
func _take(grant: String) -> String:
	while is_asking: await session.get_tree().process_frame
	if is_waiting(): await ask(grant)
	var is_in := session.account == "signed-in"
	if is_in and DisplayServer.get_name() != "headless": DisplayServer.window_move_to_foreground()
	return session.api.origin + (DONE if is_in else PAGE)

func ask(grant := "") -> void:
	is_asking = true
	var mine := number
	var answer := await session.api.ask("POST", FETCH, { secret = secret, grant = grant } if grant else { secret = secret })
	is_asking = false
	ask_at = ServerClock.here() + ask_every
	var said: Variant = answer.body.get("status") if Api.is_fine(answer) and answer.body is Dictionary else null
	if mine != number:
		# They didn't want to anymore right when it worked
		if said == "accepted": await session.api.change("POST", Accounts.SIGN_OUT)
		return
	if said == "accepted": await finish()
	elif said == "over" or ServerClock.here() >= ends_at: show("over")

func finish() -> void:
	secret = ""
	door.close()
	await session.accounts.check()
	if session.account == "signed-in": session.update({ signing_in = {} })
	else: show("failed")
	# At the camp they are still a guest, as the line to it is from before
	if session.account == "signed-in" and not session.phase == "menu": session.come_again()
