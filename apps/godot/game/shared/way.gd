class_name Way
extends RefCounted
## A way that people walk, from the camp to somewhere.

## What signs say.
const GOAL_NAMES := {
	&'dock': 'Dock',
	&'lookout': 'Lookout',
	&'beach': 'Beach',
	&'clearing': 'Clearing',
	&'grove': 'Grove',
	&'meadow': 'Meadow',
	&'cove': 'Cove',
	&'isle': 'Isle',
	&'oldTree': 'Old tree',
	&'stones': 'Stone circle',
	&'spring': 'Hot spring',
	&'flowers': 'Flower field',
	&'birches': 'Birch wood',
	&'wreck': 'Wreck',
	&'lighthouse': 'Lighthouse',
}

## Where it leads: one of `GOAL_NAMES`.
var to: StringName
var spots: Array[Point] = []
## Half its width.
var half: float


func _init(leads_to := &'', along: Array[Point] = [], its_half := 0.0) -> void:
	to = leads_to
	spots = along
	half = its_half
