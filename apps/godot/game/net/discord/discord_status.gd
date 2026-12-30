class_name DiscordStatus
extends Node
# Has the player's own Discord app show that they play Pawfire, at which camp, how many are there, and a button to come along.
# Settings > Privacy says how much of that. A page can't talk to other programs, so it's only for the program.

# The app at Discord that Pawfire has for signing in, whose name and picture are shown. It belongs to the server at ServerAddress.LIVE.
const APP := "1585812159827415154"
# Another Discord than the player's own is for tests: -- --discord=/a/socket, or the name of a pipe with Windows
const ARGUMENT := "--discord="
const PICTURES := "https://pawfire.xyz/pictures/status/%s.png"
const INVITE_ONLY := "An invite-only camp"
# Instead of what they do there
const AT_CAMP := "On the island"
const JOIN := "Join the camp"
# Discord doesn't take anything shorter
const SHORTEST := 2

# All in ms. Discord takes five changes in 20 seconds.
const LOOKS_EVERY := 250
const TELLS_EVERY := 4_500
# How long someone has to be at something else for it to count, as many only walk past
const SETTLES := 5_000
# How often to look for Discord, and whether it's still there
const TRIES_EVERY := 15_000
# How long an answer may take
const PATIENCE := 5_000

var session: Session
var line := DiscordLine.new()
var began_at := int(Time.get_unix_time_from_system() - Time.get_ticks_msec() / 1000.0)
# What Discord shows by now, or null for nothing yet
var told: Variant = null
# What parties are called for Discord, by the codes of their camps
var _parties := {}
# What they do at the camp, and what they may only do for a moment, since when
var _does := ""
var _may_do := ""
var _may_since := 0
var _is_ready := false
var _looks_at := 0
var _tries_at := 0
var _tells_at := 0
var _sent_at := 0
var _heard_at := 0

func _init(its_session: Session) -> void:
	session = its_session
	process_mode = PROCESS_MODE_ALWAYS
	line.only = _argument()

static func _argument() -> String:
	for argument in OS.get_cmdline_user_args(): if argument.begins_with(ARGUMENT): return argument.trim_prefix(ARGUMENT)
	return ""

# Only in the finished game, so that nobody's friends see someone trying something
static func is_possible() -> bool:
	if OS.has_feature("web") or OS.has_feature("mobile"): return false
	return _argument() != "" or ServerAddress.origin == ServerAddress.LIVE

func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if now < _looks_at: return
	_looks_at = now + LOOKS_EVERY
	step(now)

# Discord forgets the status as soon as the connection is gone
func _exit_tree() -> void: line.close()

func step(now: int) -> void:
	if not Settings.of(&"discord"):
		line.close()
		_tries_at = 0
		return
	if not line.is_open():
		if now >= _tries_at: _begin(now)
		return
	for frame in line.read(): _hear(frame[0], frame[1], now)
	if not line.is_open(): return
	if _heard_at < _sent_at and now - _sent_at > PATIENCE:
		line.close()
		return
	if not _is_ready: return
	_follow(now)
	if now >= _tells_at and not _is_told(): _tell(now)
	elif now - _sent_at > TRIES_EVERY: _send(DiscordLine.PING, {}, now)

func _begin(now: int) -> void:
	_tries_at = now + TRIES_EVERY
	_is_ready = false
	told = null
	if line.open(): _send(DiscordLine.HELLO, { v = 1, client_id = APP }, now)

func _send(kind: int, about: Dictionary, now: int) -> void:
	_sent_at = now
	line.send(kind, about)

func _hear(kind: int, about: Dictionary, now: int) -> void:
	_heard_at = now
	match kind:
		DiscordLine.PING: line.send(DiscordLine.PONG, about)
		DiscordLine.CLOSE: line.close()
		DiscordLine.FRAME: if about.get("evt") == "READY": _is_ready = true

# Right away for whoever comes to a camp
func _follow(now: int) -> void:
	var does := ""
	if _shows_camp() and Settings.of(&"discord_doing") and session.last_pose:
		var at := Vector3(session.last_pose.x, session.last_pose.y, session.last_pose.z)
		does = DiscordWords.words(Here.land, at, session.myself(), session.play_of().get("game", ""))
	if does != _may_do:
		_may_do = does
		_may_since = now
	if not _does or not does or now - _may_since >= SETTLES: _does = does

func _is_told() -> bool: return told != null and Checked.is_same_all(told, activity())

func _tell(now: int) -> void:
	told = activity()
	_tells_at = now + TELLS_EVERY
	_send(DiscordLine.FRAME, { cmd = "SET_ACTIVITY", nonce = str(now), args = { pid = OS.get_process_id(), activity = told } }, now)

# --- What others see

func activity() -> Dictionary:
	var shown := { timestamps = { start = began_at }, assets = { large_image = PICTURES % "pawfire" } }
	if Settings.of(&"discord_animal"):
		shown.assets.small_image = PICTURES % session.look.species
		shown.assets.small_text = LookNames.SPECIES[StringName(session.look.species)]
	if not _shows_camp(): return shown
	var about: Dictionary = session.camp.about
	var is_mine: bool = session.players[session.you].isOwner and Settings.of(&"discord_own")
	var is_open: bool = Camps.is_hub(about) or about.isPublic or is_mine
	var here := session.players.size()
	shown.details = _name_of(about) if is_open else INVITE_ONLY
	shown.state = _does if _does else AT_CAMP
	shown.party = { id = _party(about.code), size = [here, maxi(here, int(about.size))] }
	if is_open and Settings.of(&"discord_join") and here < about.size: shown.buttons = [{ label = JOIN, url = _address_of(about) }]
	return shown

# Never of those who look after the game while they don't want to be seen, or of who doesn't even let their friends see it
func _shows_camp() -> bool:
	if not Settings.of(&"discord_camp") or session.stand_in or session.ghost.hidden: return false
	if session.is_in_menu() or not session.camp or not session.you in session.players: return false
	return not session.privacy or session.privacy.seen == "camp"

static func _name_of(about: Dictionary) -> String: return about.name if about.name.length() >= SHORTEST else "Camp " + about.name

# Discord wants to tell parties apart. It's made up, as nobody may find out from it how to get to a camp.
func _party(code: Variant) -> String:
	if not _parties.has(code): _parties[code] = Crypto.new().generate_random_bytes(16).hex_encode()
	return _parties[code]

func _address_of(about: Dictionary) -> String: return session.camp_calls.invite_to(about.code) if about.code else session.api.origin
