class_name Lots
extends RefCounted
# The random numbers of packages/shared/src/math/random.ts: the same seed always gives the same ones, one after the other

const WHOLE := 0xffffffff
const STEP := 0x6d2b79f5
var state: int

func _init(seed: int) -> void: state = seed & WHOLE

# From 0 to 1
func next() -> float:
	state = (state + STEP) & WHOLE
	var t := ((state ^ (state >> 15)) * (1 | state)) & WHOLE
	t = ((t + (((t ^ (t >> 7)) * (61 | t)) & WHOLE)) & WHOLE) ^ t
	return (t ^ (t >> 14)) / 4294967296.0

func between(least: float, most: float) -> float: return least + next() * (most - least)

# As if this many of them had been asked for
func skip(count: int) -> void: state = (state + STEP * count) & WHOLE
