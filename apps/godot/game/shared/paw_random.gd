class_name PawRandom
extends RefCounted
# packages/shared/src/math/random.ts: a repeatable random number generator (mulberry32). The same seed gives everyone the same.

const BITS := 0xffffffff

var state: int

func _init(its_seed: int) -> void: state = its_seed & BITS

# From 0 up to 1
func next() -> float:
	state = (state + 0x6d2b79f5) & BITS
	# Multiplying goes around at 64 bits, of which the lower 32 are the same as in JavaScript
	var t := ((state ^ (state >> 15)) * (1 | state)) & BITS
	t = ((t + (((t ^ (t >> 7)) * (61 | t)) & BITS)) ^ t) & BITS
	return (t ^ (t >> 14)) / 4294967296.0

func between(least: float, most: float) -> float: return least + next() * (most - least)
