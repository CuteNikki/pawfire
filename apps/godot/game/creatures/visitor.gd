class_name Visitor
extends RefCounted
# Someone on the island, as the animals see them. Keep the same one for as long as they're around, and change it before each
# `Creatures.update`.

# Who they are, the same on every screen
var id := ""
# Where their feet are
var at := Vector3.ZERO
# How many seconds they've been standing or sitting still. Someone who is patted, or has a paw on their head, isn't.
var still := 0.0
# The top of their head, for a butterfly to sit on. It only has to be right for `Creatures.host`, about is enough for the others.
var head := Vector3.UP
# Whether there's something to see of them. Animals fly through those who aren't, but still get scared of them.
var is_shown := true

# How far their body and their head get from the line through their middle, in metres
const BODY := 0.2
const HEAD := 0.31

var _low := Vector3.ZERO
var _up := Vector3.UP
var _length_squared := 1.0
# The way out of them, from the last `away_from`. It has no length to rely on.
var way := Vector3.UP

# Has to be called after they moved, before the two below
func settle() -> void:
	_low = at + Vector3.UP * BODY
	_up = head - _low
	_up -= _up.normalized() * HEAD
	_length_squared = maxf(_up.length_squared(), 0.0001)

# How many metres a spot is from them, below 0 inside
func away_from(spot: Vector3) -> float:
	var from := spot - _low
	var share := clampf(from.dot(_up) / _length_squared, 0.0, 1.0)
	way = from - _up * share
	return way.length() - lerpf(BODY, HEAD, share)

# The same, but only along the ground, and from their middle
func beside(spot: Vector3) -> float: return Vector2(spot.x - at.x, spot.z - at.z).length()
