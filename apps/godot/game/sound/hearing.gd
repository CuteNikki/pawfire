class_name Hearing
extends RefCounted
# Who hears whom, and how loud a voice is (hearing.ts, sound.ts). The same numbers as in Pawfire, whose players are at the same camps.

# Up to where a voice is as loud as it gets, in metres
const LOUD_UNTIL := 1.5
# From where the player gets voices, a bit before they can hear them, and until where those stay, further out than they hear
const GETS_FROM := 3.0
const GETS_UNTIL := 6.0
# The same for who gets theirs. Nobody does any earlier than they want.
const SENDS_FROM := 0.0
const SENDS_UNTIL := 1.0
# From the quietest to the loudest a voice usually is, in decibels below the most there can be
const QUIET := -45.0
const LOUD := -14.0
# How loud it has to be to count as talking, from 0 to 1, and how long someone still talks after that, in ms, as there are gaps
# between words
const TALKING := 0.012
const GAP := 250

# What there is to see of a voice while its microphone is on
class Heard extends RefCounted:
	# Whether something is being said, and how loud it is, from 0 to 1
	var talks := false
	var level := 0.0
	# Whether the player doesn't want to hear it
	var is_silenced := false

# Who is closer than `distance`, and a margin. Those who were `before` get a little further away before they aren't. Both have
# ids, and `places` has a Vector3 for each.
static func who_is_near(ears: Vector3, places: Dictionary, before: Dictionary, distance: float, from: float, until: float) -> Dictionary:
	var near := {}
	for id: String in places:
		if ears.distance_to(places[id]) < distance + (until if before.has(id) else from): near[id] = true
	return near

# How loud a voice is from so far away, from 0 to 1
static func fading(away: float, silent_at: float) -> float: return 1.0 - clampf((away - LOUD_UNTIL) / (silent_at - LOUD_UNTIL), 0.0, 1.0)

# How far a loudness fills up a meter, from 0 to 1, evenly for how loud it seems
static func fill_for(loudness: float) -> float: return clampf((linear_to_db(loudness) - QUIET) / (LOUD - QUIET), 0.0, 1.0)
