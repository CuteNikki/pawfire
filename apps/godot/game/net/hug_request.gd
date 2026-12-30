class_name HugRequest
extends RefCounted
# Whoever wants a hug opens their arms for someone and whispers "Hug?" right after that. This tells that the whisper belongs to the arms.

# How long after the arms it may come, in ms
const WITH_ARMS := 2000.0

var _with := ""
var _at := -INF

func opened(id: String) -> void:
	_with = id
	_at = ServerClock.here()

# Whether what comes now belongs to the arms for `id`, or by them. Only the first one does.
func has_words(id: String) -> bool:
	if _with != id or ServerClock.here() - _at > WITH_ARMS: return false
	_with = ""
	return true
