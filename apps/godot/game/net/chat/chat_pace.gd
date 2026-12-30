class_name ChatPace
extends RefCounted
# How much the player can still write. The server leaves out what's more than `Protocol.CHATS` without a word, so the game doesn't send it.

# Messages may get there closer together than they were sent, so it takes this much longer to earn them back here
const SLOWER := 1.2

var _left: float = Protocol.CHATS.most
var _last := -INF

func has_room(now: float) -> bool: return _left_at(now) >= 1

# One was sent
func count(now: float) -> void:
	_left = maxf(0, _left_at(now) - 1)
	_last = now

func _left_at(now: float) -> float: return minf(Protocol.CHATS.most, _left + (now - _last) / (Protocol.CHATS.window * SLOWER) * Protocol.CHATS.most)
