class_name Spot
extends Point
## Places worth walking to, or swimming to. Every island has a few of them, and no two are the same.

const KINDS: Array[StringName] = [
	&'oldTree', &'stones', &'spring', &'flowers', &'birches', &'wreck', &'lighthouse',
]
## Around its middle the ground may go up and down by `uneven`, up to `room` metres away, and all of that is made `level`
## if it has to be. Nothing else grows closer than `keep`. The way there ends `way` metres from its middle, and nobody walks
## through there on the way to somewhere else. It's at least and at most so many metres `inland`.
const PLACES := {
	# Far bigger than all others, with lanterns in its branches and a bench around its trunk
	&'oldTree': { room = 3.4, uneven = 1.0, level = true, keep = 7.0, way = 2.6, inland = [12.0, INF] },
	# Tall stones in a circle, that nobody knows who put there
	&'stones': { room = 5.4, uneven = 1.2, level = true, keep = 6.6, way = 3.0, inland = [12.0, INF] },
	# Warm water to sit in
	&'spring': { room = 4.0, uneven = 0.9, level = true, keep = 5.2, way = 3.4, inland = [12.0, INF] },
	&'flowers': { room = 7.0, uneven = 3.0, level = false, keep = 10.0, way = 0.0, inland = [15.0, INF] },
	&'birches': { room = 7.0, uneven = 3.0, level = false, keep = 0.0, way = 0.0, inland = [15.0, INF] },
	# A boat that didn't make it past the beach
	&'wreck': { room = 2.6, uneven = 0.8, level = false, keep = 5.0, way = 3.4, inland = [4.0, 11.0] },
	&'lighthouse': { room = 2.6, uneven = 1.2, level = true, keep = 4.4, way = 2.4, inland = [7.0, 13.0] },
}
## What can be on an island of its own, where there isn't much room.
const APART: Array[StringName] = [&'oldTree', &'stones', &'spring', &'wreck', &'lighthouse']

## The stones of a circle: how many, how far from its middle, and how big they are, in metres.
const STONES := { count = 9, away = 4.1, radius = 0.42 }
## How far birches grow around the middle of their wood, and how far away other trees stay, in metres.
const BIRCHES := { reach = 15.0, apart = 13.0, per = 0.052 }
## Flowers grow this far around the middle of their field, in metres.
const FLOWERS := { reach = 10.5 }
## The water of a hot spring: how wide and deep it is, and how far below the ground around it, in metres, with rocks all
## around.
const SPRING := { radius = 2.5, deep = 0.36, below = 0.07, shore = 0.9 }
const SPRING_ROCKS := { count = 8, away = 3.5, sizes = [0.75, 0.5, 0.95, 0.55, 0.65] }
## What stands in the middle of a place, and how far people stay away from there, in metres.
const STANDS := {
	&'oldTree': { kind = &'oldTree', radius = 1.85 },
	&'wreck': { kind = &'wreck', radius = 3.2 },
	&'lighthouse': { kind = &'lighthouse', radius = 1.55 },
}

## The trunk of the old tree, and the bench around it: where that begins and ends, and how high it is, in metres.
const OLD_TREE := { trunk = 0.9, bench = { from = 1.15, to = 1.85, height = 0.42 } }
## The hull of the wreck: half as long and as wide as it is, how high its deck is in the middle, and how far it leans.
const WRECK := { half = 2.9, wide = 1.15, deck = 0.6, tilt = 0.2 }

## One of `KINDS`.
var kind: StringName
## Which way people come from, or for a wreck, which way its bow points.
var heading: float
## Whether it's on an island of its own, which nobody gets to without a floatie.
var is_apart: bool


static func make(its_kind: StringName, at: Point, its_heading: float, apart: bool) -> Spot:
	var spot := Spot.new(at.x, at.z)
	spot.kind = its_kind
	spot.heading = its_heading
	spot.is_apart = apart
	return spot


## Half the width of the wreck at `along`, from -1 at its stern to 1 at its bow.
static func wreck_width(along: float) -> float:
	if along < 0: return WRECK.wide * (1 - 0.34 * along * along)
	return WRECK.wide * pow(maxf(0, 1 - pow(along, 2.4)), 0.7)
