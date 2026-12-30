class_name SessionSounds
extends RefCounted
# When there is something to hear about what others do: a message, or someone who comes, goes or asks for something. What the game says
# itself sounds the same as that: `asked` when it wants something from the player, `friendly` for good news, `left` when something is over.
# What didn't work is `wrong`, as with every line that says so.

const FRIEND_SOUNDS := { asked = &"asked", invited = &"asked", accepted = &"friendly", online = &"friendly" }
const PARTY_SOUNDS := { invited = &"asked", called = &"asked", joined = &"friendly", promoted = &"friendly", left = &"left", declined = &"left", removed = &"left", ended = &"left" }
# Someone who came this long ago, in ms, just did: who of them is a friend is only known a moment later
const JUST_CAME := 5000.0

var session: Session
# Someone asks the player for one
var _hug := HugRequest.new()

func _init(its_session: Session) -> void: session = its_session

# What someone wrote, who came and went, and what friends and the party want, before that has changed anything
func play_for(event: Dictionary) -> void:
	var sound: Variant = null
	var pitch := 1.0
	match event.type:
		"chat", "roll", "party-chat", "friend-chat":
			var is_mine: bool = event.sent if event.type == "friend-chat" else event.id == (session.party.get("you", "") if event.type == "party-chat" else session.you)
			if is_mine: sound = &"sent"
			else:
				# The open arms were heard already
				if event.has("to") and _hug.has_words(event.id): return
				sound = &"party_message" if event.type == "party-chat" else (&"message" if event.type in ["chat", "roll"] and not event.has("to") else &"whisper")
				pitch = voice_of(event.name)
		"joined", "left":
			# There it's only about friends and the party, and nobody else is told apart
			if not session.is_at_hub() or (event.type == "left" and session.close_here.has(event.id)): sound = StringName(event.type)
		# Also without a whisper, as not everyone takes them
		"emote": if event.get("to") == session.you and event.emote == "openArms" and session.friend_calls.relation_to(event.id) != "blocked":
			_hug.opened(event.id)
			sound = &"whisper"
			pitch = voice_of(session.players.get(event.id, {}).get("name", ""))
		# As when they ask for a hug
		"offer": if event.to == session.you:
			sound = &"whisper"
			pitch = voice_of(session.players.get(event.id, {}).get("name", ""))
		"table":
			var asks := _asks_to_play(int(event.table), event.state)
			if asks:
				sound = &"whisper"
				pitch = voice_of(session.players.get(asks, {}).get("name", ""))
		"friends": if event.news: sound = FRIEND_SOUNDS.get(event.news.kind)
		"party": if event.news: sound = PARTY_SOUNDS.get(event.news.kind)
		# Only who it is about hears what the camp is called
		"camp-moderator": if event.has("camp"): sound = &"friendly" if event.on else &"left"
		"role": if event.get("isNew"): sound = &"friendly" if event.role else &"left"
		"game-moderator": sound = &"friendly" if event.on else &"left"
		"reports": if event.news: sound = &"asked"
		"announcement": sound = &"wrong" if event.get("failed") else &"asked"
		"measure": if event.lifted: sound = &"friendly"
	if sound != null: session.sound_wanted.emit(sound, pitch)

# Everyone's notes are a little higher or lower than those of others, and always the same
static func voice_of(called: String) -> float:
	var sum := 7
	for i in called.length(): sum = (sum * 31 + called.unicode_at(i)) % 997
	return pow(2, (sum / 997.0 - 0.5) * 0.6)

# Whoever sits across the table from the player and wants to play something next, which they didn't before, or ""
func _asks_to_play(table: int, state: Dictionary) -> String:
	var seat: int = state.seats.find(session.you)
	if seat < 0 or table >= session.tables.size(): return ""
	var other := TableRules.other_seat(seat)
	var game: Variant = state.wants[other]
	return state.seats[other] if game != null and game != session.tables[table].state.wants[other] else ""

# Finds out who at the camp is a friend or in the party, and those who just came are heard at everyone's camp as well
func greet() -> void:
	for id: String in session.friend_calls.close_ones():
		if id == session.you or not session.players.has(id) or session.close_here.has(id): continue
		session.close_here[id] = true
		if session.is_at_hub() and session.arrivals.has(id) and ServerClock.here() - session.arrivals[id] < JUST_CAME: session.sound_wanted.emit(&"joined", 1.0)
