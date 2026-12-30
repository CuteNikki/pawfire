class_name CampStatus
extends RefCounted
# Which camp the player is at, how many are there and what they do, for their friends at Discord and Steam. Settings > Privacy says how much of
# that others see, and what's in here is no more than that.

const INVITE_ONLY := "An invite-only camp"
# Instead of what they do there
const AT_CAMP := "On the island"
# How long someone has to be at something else for it to count, as many only walk past, in ms
const SETTLES := 5_000

var session: Session
# What they do at the camp, and what they may only do for a moment, since when
var _does := ""
var _may_do := ""
var _may_since := 0

func _init(its_session: Session) -> void: session = its_session

# Looks what they do by now. Right away for whoever comes to a camp.
func follow(now: int) -> void:
	var does := ""
	if _shows_camp() and Settings.of(&"discord_doing") and session.last_pose:
		var at := Vector3(session.last_pose.x, session.last_pose.y, session.last_pose.z)
		does = DiscordWords.words(Here.land, at, session.myself(), session.play_of().get("game", ""))
	if does != _may_do:
		_may_do = does
		_may_since = now
	if not _does or not does or now - _may_since >= SETTLES: _does = does

# What others see: { name, does, here, size, may_join: whether they want others to come along, has_room }, or empty if nothing of it. The camp's
# code isn't in there, as others only get that with a way to come along: see `code`.
func seen() -> Dictionary:
	if not _shows_camp(): return {}
	var about: Dictionary = session.camp.about
	var is_mine: bool = session.players[session.you].isOwner and Settings.of(&"discord_own")
	var is_open: bool = Camps.is_hub(about) or about.isPublic or is_mine
	var here := session.players.size()
	return {
		name = about.name if is_open else INVITE_ONLY, does = _does if _does else AT_CAMP, here = here, size = maxi(here, int(about.size)),
		may_join = is_open and Settings.of(&"discord_join"), has_room = here < about.size,
	}

# Of the camp they are at, or "" for everyone's. Only for whoever may join.
func code() -> String: return session.camp.about.code if session.camp.about.code else ""

# Never of those who look after the game while they don't want to be seen, or of who doesn't even let their friends see it
func _shows_camp() -> bool:
	if not Settings.of(&"discord_camp") or session.stand_in or session.ghost.hidden: return false
	if session.is_in_menu() or not session.camp or not session.you in session.players: return false
	# Someone who is signed in may have chosen that, which only the server knows until it has answered. Guests have nothing to choose.
	return session.privacy.seen == "camp" if session.privacy else session.account != "signed-in"
