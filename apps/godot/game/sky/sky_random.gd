class_name SkyRandom
extends RefCounted
# Repeatable random numbers, the same ones as `createRandom` in Pawfire (mulberry32)

const MASK := 0xffffffff
var state := 0

func _init(seed_of_it: int) -> void: state = seed_of_it & MASK

# Only the lower 32 bits, as in `Math.imul`
static func times(a: int, b: int) -> int: return ((a & MASK) * (b & 0xffff) + ((((a & MASK) * (b >> 16 & 0xffff)) & 0xffff) << 16)) & MASK

func next() -> float:
	state = (state + 0x6d2b79f5) & MASK
	var t := times(state ^ (state >> 15), 1 | state)
	t = ((t + times(t ^ (t >> 7), 61 | t)) & MASK) ^ t
	return float((t ^ (t >> 14)) & MASK) / 4294967296.0

func between(low: float, high: float) -> float: return low + next() * (high - low)
