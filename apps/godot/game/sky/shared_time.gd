class_name SharedTime
extends RefCounted
# The server's clock for everything that moves by itself, so that it looks the same on every screen (shared-time.ts).

# How quickly it comes closer to the server's clock, by the second
const FOLLOWS := 1.5
# Further off than this, in seconds, it's set to it at once, as when someone arrives
const FAR_OFF := 1.0
# Shaders only count exactly up to a point, so it starts over there: after so many seconds, and for what is slow
const STARTS_OVER := 2 * 60 * 60.0
const SLOW_STARTS_OVER := 24 * 60 * 60.0

# In seconds, which are more and more until the server starts again
static var exact := 0.0

# `now` is what the server's clock says, in ms
static func follow(now: float, seconds: float) -> void:
	exact += seconds
	var off := now / 1000.0 - exact
	exact += off if absf(off) > FAR_OFF else off * (1.0 - exp(-FOLLOWS * seconds))

# For shaders and waves
static func short() -> float: return fposmod(exact, STARTS_OVER)

# The same for what is so slow that nobody can tell a few hundredths of a second apart, and which shouldn't jump
static func slow() -> float: return fposmod(exact, SLOW_STARTS_OVER)
