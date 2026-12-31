class_name ChatLines
extends RefCounted
# What's in the chat, from store.ts. A line is
#   key: another number for each
#   from: who wrote it, or empty for what the game itself says. As they were then, as they may be gone by the time it's read:
#       { name, player: their id at the camp, or "", look: may be empty }
#   who: whom it's about, for the game to say so next to their face. The same, or empty.
#   title: what goes above what the game says, or next to the name of whoever wrote it, such as "whispers to you"
#   parts: see Mentions
#   goes_along: whether it stays when the player goes somewhere else, for some
#   at: when it was said, in what Time.get_ticks_msec() counts
#   tone: "whisper", "party", "error", "news", "joined", "left", "dice", "coin", "action" for what
#       someone does, where the parts begin with their name, "list" for one of several that the player asked for, or "" for everything else

# How many lines the chat keeps
const MOST := 60
# What can come up twice in a row, and is news both times
const CHANCE: Array[String] = ["dice", "coin"]

var session: Session
var lines: Array[Dictionary] = []
var next_key := 0

func _init(its_session: Session) -> void: session = its_session

# Something that the game says, with a title above it or without one
func add_line(title: String, text: String, tone := "") -> void: add({}, title, tone, text)

func fail(text: String) -> void: add_line("", text, "error")

# A warning or a ban, or that one is over. It's about the player and not the camp, so it can still be read once they are somewhere else.
func add_measure(event: Dictionary) -> void:
	add_line("", ModerationCalls.describe_event(event), "news" if event.lifted else "error")
	lines[-1].goes_along = true

# Something that the game says about someone, next to their face. Their name goes where the text has `{name}`. Without that, it
# isn't about them after all, and there's no face.
func add_about(who: Dictionary, text: String, tone := "") -> void:
	if Mentions.NAME in text: add_parts({}, who, "", tone, Mentions.with_name(text, who.name))
	else: add_line("", text, tone)

# Something that someone at the camp does, who may just have left
func add_done(id: String, what: String, tone := "") -> void:
	if session.players.has(id): add_about(who_is(id, session.players[id].name), "{name} " + what, tone)
	else: add_line("", "Someone " + what, tone)

# A whisper that didn't get to someone at the camp
func add_missed(event: Dictionary) -> void:
	if event.type == "whisper-gone": fail("They aren't there anymore, so they didn't get that")
	else: add_done(event.to, "doesn't take whispers right now, so they didn't get that", "error")

# What someone does, in their own words
func add_action(from: Dictionary, text: String) -> void:
	add_parts(from, {}, "", "action", Mentions.action(from.name, text, session.players.values()))

# Names are found now, as they may be gone later
func add(from: Dictionary, title: String, tone: String, text: String) -> void:
	add_parts(from, {}, title, tone, Mentions.split(text, session.players.values()))

func add_parts(from: Dictionary, who: Dictionary, title: String, tone: String, parts: Array[Dictionary]) -> void:
	# The game says the same thing only once, however often it's asked for
	if not from and not title and not tone in CHANCE and lines and not lines[-1].from and not lines[-1].title and lines[-1].parts == parts: lines.pop_back()
	lines.append({ key = next_key, from = from, who = who, title = title, parts = parts, tone = tone, at = Time.get_ticks_msec() })
	next_key += 1
	if lines.size() > MOST: lines.pop_front()
	session.changed.emit(&"chat")
	if tone == "error": session.sound_wanted.emit(&"wrong", 1.0)

func clear() -> void:
	lines = []
	session.changed.emit(&"chat")

# Only what a party and friends wrote goes along to somewhere else, as they do, and what was done about the player
func go_along() -> void:
	lines = lines.filter(func(line: Dictionary) -> bool: return line.tone in ["party", "whisper"] or line.get("goes_along", false))
	session.changed.emit(&"chat")

# Someone the player hears from or about, by their id at the camp, in the party, or that of a friendship or an invite. They may
# be somewhere else, and be gone by the time it's said, so ask for them before doing something about it.
func who_is(id: String, called: String, look: Variant = null) -> Dictionary:
	var found := {}
	var known: Array = session.party.get("members", []).duplicate()
	for kind: String in ["friends", "asking", "asked", "blocked"]: known.append_array(session.friends.get(kind, []))
	if id: for one: Dictionary in known: if not found and (one.id == id or one.get("player") == id): found = one
	var player := id if session.players.has(id) else ""
	if not player and found.get("player") is String: player = found.player
	if not look and session.players.has(player): look = session.players[player].look
	if not look: look = found.get("look")
	if not look and id: for invite: Dictionary in session.party_invites: if invite.id == id: look = invite.look
	return { name = called, player = player, look = look if look else {} }

# The player, who sees what they whisper too
func yourself() -> Dictionary:
	return who_is(session.you, session.players[session.you].name if session.players.has(session.you) else session.my_name, session.look)
