class_name PartyOffer
extends UiView
# Someone wants the player in their party, or a friend at the camp they are at: one press away for a while, as a hug is. After that
# it's still in the list of players, or under Friends.
# Props: is_quiet, while something else is in front of the world, and followed(), whenever it may be another one

# How long it's there, in seconds
const LASTS := 20.0

# Those that were there long enough, by their ids. Whoever comes back from the menu has seen them too.
static var _over := {}
var _timer := Timer.new()
var _timed := ""

func mounted() -> void:
	watch(&"party", &"party_invites", &"neighbor", &"friends", &"board", &"is_moving", &"phase")
	watch_screen()
	watch_settings(&"keys")
	_timer.one_shot = true
	_timer.timeout.connect(func() -> void:
		_over[_timed] = true
		_timed = ""
		rerender())
	add_child(_timer, false, INTERNAL_MODE_BACK)
	_follow_time()

# The friends who want the player at their camp, each as { id, name, camp }. It's another invitation once they are at another one.
static func _camp_invites() -> Array:
	return UiState.the.friends.get("friends", []).filter(func(one: Dictionary) -> bool: return one.get("invites", false) and one.camp).map(func(one: Dictionary) -> Dictionary:
		return { id = "%s at %s" % [one.id, one.camp.code], name = one.name, camp = one.camp, is_here = one.player != null })

# The one there is to answer now, or empty. A hug or food from someone close by goes first, as those are the same key, and nobody
# is taken away from a table.
func _asked() -> Dictionary:
	var state := UiState.the
	if props.get("is_quiet", false) or NeighborButton.treat() or NeighborButton.waits(): return {}
	if not state.party: for one: Dictionary in state.party_invites: if not _over.has(one.id): return one
	if not state.board and not state.is_busy(): for one: Dictionary in _camp_invites(): if not _over.has(one.id): return one
	return {}

# Whose it is, or ""
func asks() -> String:
	var one := _asked()
	return ("camp " if one.has("camp") else "party ") + one.id if one else ""

# Returns whether there was one, also if it had only just come: then nothing happens, as the key may have been meant for a hug
func accept() -> bool:
	var one := _asked()
	if not one: return false
	# It may have taken over since the last frame
	props.followed.call()
	if not KeyTurns.accept.counts(KeyTurns.SEEN): return true
	_over[one.id] = true
	if one.has("camp"): Ui.root.menu.join(CampList.target_of(one.camp))
	else: Ui.game.join_party(one.id, one.name, one.get("look", {}))
	rerender()
	return true

func _follow_time() -> void:
	# Whoever takes it back and asks again later is there for as long again
	var all := UiState.the.party_invites + _camp_invites()
	for id: String in _over.keys(): if not all.any(func(one: Dictionary) -> bool: return one.id == id): _over.erase(id)
	# Whoever has been there and left again knows the way
	for one: Dictionary in all: if one.get("is_here"): _over[one.id] = true
	var id: String = _asked().get("id", "")
	if id == _timed or not _timer.is_inside_tree(): return
	_timed = id
	if id: _timer.start(LASTS)
	else: _timer.stop()

func render() -> Variant:
	_follow_time()
	props.followed.call()
	var one := _asked()
	if not one: return null
	var is_camp := one.has("camp")
	return Above.pill(KeyCap.action(&"accept", &"east", &"KeyCapRound"), "Join %s" % one.name if is_camp else "Join %s's party" % one.name, accept, &"tent" if is_camp else &"headset", &"PillOn")
