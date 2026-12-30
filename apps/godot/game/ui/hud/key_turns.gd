class_name KeyTurns
extends RefCounted
# Offers share a key: the same one takes food, hugs, and joins a party. Whoever presses it twice means the one that was there both
# times, so what follows right after such a press isn't for an offer that took over from it. Without one, the key does what's said
# next to it right away. That's the same for a tap, as it may be in the same place.
# What can't be taken back as easily, such as leaving for another camp, only counts once it was there for long enough to be seen, as
# whoever presses the key may have meant what was there right before.
#
#   KeyTurns.accept.follow("hug p2")     # whenever something else may be offered, or "" for nothing
#   if KeyTurns.accept.counts(): ...     # when it's pressed, or counts(KeyTurns.SEEN)

# How long after a press the next one belongs to it, in ms. After so long with the new offer they've seen it, however fast they press.
const PAUSE := 500
const MOST := 1000
# How long it takes to see what an offer says and to decide on it, in ms
const SEEN := 500

static var accept := KeyTurns.new()
static var offer := KeyTurns.new()

var _now := ""
var _since := 0
# What the last press was for that did something, and when there was one, whether it did something or not
var _for := ""
var _pressed := -PAUSE

func follow(what: String) -> void:
	if what == _now: return
	_now = what
	_since = Time.get_ticks_msec()

# `least` is how long the offer has to have been there, in ms
func counts(least := 0) -> bool:
	var time := Time.get_ticks_msec()
	var is_more := _for != "" and _for != _now and time - _pressed < PAUSE and time - _since < MOST
	_pressed = time
	if is_more or time - _since < least: return false
	_for = _now
	return true

# Whether it's there for too short a time to be what a button was pressed for that does something else without it
func is_new() -> bool: return _now != "" and Time.get_ticks_msec() - _since < SEEN
