class_name PartyOffer
extends UiView
# Someone wants the player in their party: one press away for a while, as a hug is. After that it's still in the list of players.
# Props: is_quiet, while something else is in front of the world, and followed(), whenever it may be another one

# How long it's there, in seconds
const LASTS := 20.0

# Those that were there long enough, by their ids
var _over := {}
var _timer := Timer.new()
var _timed := ""

func mounted() -> void:
	watch(&"party", &"party_invites", &"neighbor")
	watch_screen()
	watch_settings(&"keys")
	_timer.one_shot = true
	_timer.timeout.connect(func() -> void:
		_over[_timed] = true
		_timed = ""
		rerender())
	add_child(_timer, false, INTERNAL_MODE_BACK)
	_follow_time()

# The one there is to answer now, or empty. A hug or food from someone close by goes first, as those are the same key.
func _asked() -> Dictionary:
	if UiState.the.party or props.get("is_quiet", false) or NeighborButton.treat() or NeighborButton.waits(): return {}
	for one: Dictionary in UiState.the.party_invites: if not _over.has(one.id): return one
	return {}

# Whose it is, or ""
func asks() -> String: return "party " + _asked().id if _asked() else ""

# Returns whether there was one
func accept() -> bool:
	var one := _asked()
	if not one: return false
	if not KeyTurns.accept.counts(): return true
	_over[one.id] = true
	Ui.game.join_party(one.id, one.name, one.get("look", {}))
	rerender()
	return true

func _follow_time() -> void:
	# Whoever takes it back and asks again later is there for as long again
	for id: String in _over.keys(): if not UiState.the.party_invites.any(func(one: Dictionary) -> bool: return one.id == id): _over.erase(id)
	var id: String = _asked().get("id", "")
	if id == _timed or not _timer.is_inside_tree(): return
	_timed = id
	if id: _timer.start(LASTS)
	else: _timer.stop()

func render() -> Variant:
	_follow_time()
	props.followed.call()
	var one := _asked()
	return Above.pill(KeyCap.action(&"accept", &"east", &"KeyCapRound"), "Join %s's party" % one.name, accept, &"headset", &"PillOn") if one else null
