class_name Typing
# Tells the camp that the player writes something, for others to see it above their head, and that they stopped (typing.ts).

# Whoever hasn't changed anything for this long only left it there, in ms
const PAUSES := 5000.0

var is_on := false
# The id of whom a whisper is for, or "" for everyone
var to := ""
# `tell(on: bool, to: String)`, called when it begins, for someone else or ends
var _tell: Callable
var _until := 0.0

func _init(tell: Callable) -> void: _tell = tell

# They wrote something, or there's nothing anymore that others could get. `now` is in ms, on any clock that `step` has too.
func write(on: bool, its_reader: String, now: float) -> void:
	_until = now + PAUSES
	if not on: its_reader = ""
	if on == is_on and its_reader == to: return
	is_on = on
	to = its_reader
	_tell.call(is_on, to)

func step(now: float) -> void: if is_on and now >= _until: write(false, "", now)
