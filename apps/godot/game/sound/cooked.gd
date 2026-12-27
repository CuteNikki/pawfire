class_name Cooked
extends Resource
# One sound with all its variants, as tools/bakery/sounds.gd saves it to made/sounds

# How many times a second it says how loud it is
const STEPS := 50.0
# What the quietest step stands for, in decibels. The loudest is 0.
const QUIETEST := -60.0

@export var variants: Array[AudioStream] = []
# The highest sample in every step of each variant, evenly in decibels: 0 for nothing at all, 255 for 1
@export var peaks: Array[PackedByteArray] = []
# Whether it's one for each ear, or the same for both
@export var is_wide := false

# How far it goes up at the most, from 0 to 1, between two moments of a variant in seconds
func loudest(variant: int, from: float, to: float) -> float:
	var steps := peaks[variant]
	var most := 0
	for i in range(maxi(0, int(from * STEPS)), mini(steps.size(), int(to * STEPS) + 1)): most = maxi(most, steps[i])
	return LEVELS[most]

static var LEVELS := levels()

static func levels() -> PackedFloat32Array:
	var all := PackedFloat32Array([0.0])
	for i in range(1, 256): all.append(db_to_linear(QUIETEST * (1.0 - i / 255.0)))
	return all
