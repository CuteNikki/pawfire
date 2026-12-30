class_name Comings
extends RefCounted
# Tells who comes to the camp and who leaves it, in the chat and with a sound. Whoever is back within some seconds, such as after a lost
# connection, was never away: so that someone left is only told once they don't come back.

# In ms
const BACK_WITHIN := 5000.0

var session: Session
# Those who left just now: { who, look, at, is_heard, is_told }
var _gone: Array[Dictionary] = []

func _init(its_session: Session) -> void: session = its_session

# Returns whether they weren't here just before that. They go by another id then, so it's told by their name and look.
func came(player: Dictionary) -> bool:
	for one in _gone: if one.who.name == player.name and one.look == player.look:
		_gone.erase(one)
		return false
	# At everyone's camp it's only about friends and the party, and nobody else is told apart: see `SessionSounds.greet`
	if session.is_at_hub(): return true
	session.sound_wanted.emit(&"joined", 1.0)
	session.chat.add_about(session.chat.who_is(player.id, player.name, player.look), "{name} joined", "joined")
	return true

# While they are still in `players`, as nobody knows what they look like after that
func left(one: Dictionary) -> void:
	var is_told := not session.is_at_hub()
	_gone.append({ who = session.chat.who_is(one.id, one.name), look = one.look, at = ServerClock.here(), is_heard = is_told or session.close_here.has(one.id), is_told = is_told })

func step(now: float) -> void:
	while _gone and now - _gone[0].at >= BACK_WITHIN:
		var one: Dictionary = _gone.pop_front()
		if one.is_heard: session.sound_wanted.emit(&"left", 1.0)
		if one.is_told: session.chat.add_about(one.who, "{name} left", "left")

# The player is somewhere else now
func forget() -> void: _gone.clear()
