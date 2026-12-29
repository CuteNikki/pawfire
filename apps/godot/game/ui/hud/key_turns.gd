class_name KeyTurns
extends RefCounted
# Offers share a key: the same one takes food, hugs, and joins a party. Whoever presses it twice means the one that was there, so an
# offer that takes over from another only counts after a pause. That's the same for a tap, as it may be in the same place.
#
#   KeyTurns.accept.follow("hug p2")     # whenever something else may be offered, or "" for nothing
#   if KeyTurns.accept.counts(): ...     # when it's pressed

# In ms
const PAUSE := 500

static var accept := KeyTurns.new()
static var offer := KeyTurns.new()

var _now := ""
# The last one there was, which can come back at once, and when it was there
var _last := ""
var _seen := -PAUSE
var _counts_from := 0

func follow(what: String) -> void:
	if what == _now: return
	var time := Time.get_ticks_msec()
	if _now:
		_last = _now
		_seen = time
	_now = what
	if what: _counts_from = _seen + PAUSE if what != _last else time

# Whoever presses it again and again hasn't seen yet that it's something else, so the pause begins anew with every press
func counts() -> bool:
	var time := Time.get_ticks_msec()
	if time >= _counts_from: return true
	_counts_from = time + PAUSE
	return false
