class_name Hisses
# Rain and snow that falls into the campfires. Most flakes melt in the hot air before they are down, and most drops are too small to
# be seen, but now and then enough of it lands on the embers at once to hiss and to go up in steam. When that is goes by the
# server's clock and by which fire it is, for everyone around it to hear and see the same.

# There's one at most in so many seconds, at some moment in the first part of them
const EVERY := 6.0
const LATEST := 0.5
# How likely there is one in heavy rain and in heavy snow
const IN_RAIN := 0.6
const IN_SNOW := 0.6
# How strong the weakest is
const LEAST := 0.35

# Since when it has been hissing, in seconds on the clock of `SharedTime.exact`, how strong it is, or 0 for not at all, and on which
# side of the fire, as a turn. `take` says which recording of it is heard, and `higher` how much its pitch is off, from -1 to 1.
class Hiss:
	var from := 0.0
	var strength := 0.0
	var turn := 0.0
	var take := 0
	var higher := 0.0

static func round_of(time: float) -> int: return floori(time / EVERY)

# The one of the fire at such a spot in such a round
static func at(x: float, z: float, turn: int, rain: float, snow: float) -> Hiss:
	var hiss := Hiss.new()
	var chance := Rounds.Chance.new(Rounds.seed_of(["hiss", roundi(x), roundi(z), turn]))
	if chance.next() < maxf(rain * IN_RAIN, snow * IN_SNOW): hiss.strength = lerpf(LEAST, 1.0, chance.next())
	else: chance.next()
	hiss.from = (turn + chance.next() * LATEST) * EVERY
	hiss.turn = chance.next() * TAU
	# One after the other, for the same one never to come twice in a row
	hiss.take = turn
	hiss.higher = chance.next() * 2.0 - 1.0
	return hiss
