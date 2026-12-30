class_name SessionBridge
extends RefCounted
# Shows the interface what the session knows: copies it into `UiState` at the start and whenever something changes. What the
# player picks in the interface goes back the same way: whom they write to, what they are asked, and that they read what went wrong.
#
# The main scene has to hold on to it, as nothing else does.
#
# What only the world knows is up to that: `neighbor`, `offer`, `snowball`, `board` and `channels`. PawfireGame reads `camps`.

# Called the same in both, and never changed in place
const SAME: Array[StringName] = [
	&"error", &"is_moving", &"my_name", &"bad_name", &"look", &"kept", &"catches", &"person", &"connected", &"takes_steam", &"connecting", &"account_role", &"privacy", &"friends", &"has_sign_in_failed", &"signing_in", &"pings",
	&"target", &"you", &"light", &"bars", &"ghost", &"reports", &"asking", &"party", &"party_invites", &"muted", &"volumes",
	&"whisper_to", &"to_party", &"chat_opened", &"last_whisper",
]
const NAMES: Array[StringName] = [&"phase", &"account"]
# These come in bursts, so they are copied once a frame, or before whatever comes after them
const OFTEN: Array[StringName] = [&"players", &"chat"]
# What the interface changes by itself
const PICKED: Array[StringName] = [&"error", &"bad_name", &"asking", &"whisper_to", &"to_party", &"chat_opened"]
# What there is to know about someone in the interface
const SHOWN: Array[String] = ["name", "look", "isOwner", "isCampModerator", "role", "afk"]

var session: Session
# Which of OFTEN are still to be copied
var _waiting: Array[StringName] = []

func _init(its_session: Session) -> void:
	session = its_session
	session.changed.connect(_hear)
	session.settings_wanted.connect(_set_settings)
	copy(SAME + NAMES + OFTEN + [&"camp"])
	UiState.the.changed.connect(_hear_interface)

func copy(parts: Array) -> void:
	var changes := {}
	for part: StringName in parts:
		if part in SAME: changes[part] = session.get(part)
		elif part in NAMES: changes[part] = StringName(session.get(part))
		elif part == &"players": changes.players = _people()
		elif part == &"chat": changes.chat = session.chat.lines.duplicate()
		elif part == &"camp": changes.camp = _camp()
	if changes: UiState.the.change(changes)

func _hear(what: StringName) -> void:
	if what in OFTEN:
		if not _waiting: flush.call_deferred()
		if not what in _waiting: _waiting.append(what)
		return
	flush()
	if what in [&"whisper_to", &"to_party"]: _keep_reader()
	copy([what])
	if what != &"account" or not UiState.the.is_guest(): return
	# Somebody else may sit here by now, who has nothing to do with those that the account wrote to, nor with its camp
	UiState.the.change({ &"whisper_to": {}, &"to_party": false })
	if UiState.the.camps.get("mine"): UiState.the.change({ &"camps": UiState.the.camps.merged({ mine = null }, true) })

func flush() -> void:
	var parts := _waiting
	_waiting = []
	copy(parts)

# Only the player decides that everyone reads what they write. Whoever was picked stays that, also when they left, the party ended or
# it's another camp by now: ChatTalk says then that they can't be written to.
func _keep_reader() -> void:
	if session.whisper_to or session.to_party: return
	session.whisper_to = UiState.the.whisper_to
	session.to_party = UiState.the.to_party

func _hear_interface(what: StringName) -> void: if what in PICKED: session.update({ what: UiState.the.get(what) })

# The session's own entries change in place, and have more that nobody has to draw the interface again for
func _people() -> Dictionary:
	var people := {}
	for id: String in session.players:
		var shown := {}
		for part in SHOWN: shown[part] = session.players[id].get(part)
		people[id] = shown
	return people

func _camp() -> Dictionary:
	var camp := session.camp
	return { about = camp.about, mayChange = camp.mayChange, sky = { time = camp.time, weather = camp.weather, season = camp.season } } if camp else {}

func _set_settings(change: Dictionary) -> void:
	var changes := {}
	for part: String in change: changes[StringName(part)] = StringName(change[part])
	Settings.change(changes)
