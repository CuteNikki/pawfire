class_name ServerClock
extends RefCounted
# apps/game/src/game/remote-motion.ts: translates between the server's clock and this device's, both in ms

# How far behind the server other players are shown, in ms, so the next position is usually there already
const PLAYBACK_DELAY := 150.0
# Giving a little every time follows clocks that drift apart, in ms
const GIVES := 0.05

var offset := 0.0
var is_set := false
# What the clock below says while tools/film films the game, as it waits for every picture then
static var film := NAN

# This device's clock: ms since the game began
static func here() -> float: return Time.get_ticks_usec() / 1000.0 if is_nan(film) else film

# When a message sent at `server_time` arrives
func sync(server_time: float, now: float) -> void:
	# The fastest message is the most accurate
	offset = maxf(server_time - now, offset - GIVES) if is_set else server_time - now
	is_set = true

# What the server's clock says
func time(now := here()) -> float: return now + offset

# The moment to show others in, on the server's clock
func playback_time(now := here()) -> float: return time(now) - PLAYBACK_DELAY
