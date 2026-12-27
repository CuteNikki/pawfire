class_name LandRandom
extends RefCounted
## A repeatable random number generator (mulberry32): the same seed gives everyone the same island.

const BITS := 0xffffffff

var state: int


func _init(seed: int) -> void:
	state = seed & BITS


## From 0 up to 1.
func next() -> float:
	state = (state + 0x6d2b79f5) & BITS
	var t := ((state ^ (state >> 15)) * (1 | state)) & BITS
	t = ((t + (((t ^ (t >> 7)) * (61 | t)) & BITS)) ^ t) & BITS
	return (t ^ (t >> 14)) / 4294967296.0


## A number between `least` and `most`.
func between(least: float, most: float) -> float:
	return least + next() * (most - least)


## One of so many.
func one_of(count: int) -> int:
	return int(next() * count)


## Every part of an island has its own numbers, so that a change to one doesn't turn all the others upside down.
static func for_part(seed: int, part: int) -> LandRandom:
	return LandRandom.new((((seed & BITS) ^ ((part * 0x9e3779b9) & BITS)) * 0x85ebca6b) & BITS)
