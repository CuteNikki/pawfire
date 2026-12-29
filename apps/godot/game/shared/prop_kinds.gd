class_name PropKinds
extends RefCounted
## Everything there is to know about each kind of thing on an island. A new one has to answer all of it.
##
## `floor`: what's underfoot on top of it ('wood', 'stone' or 'cloth'), or '' if nobody gets up there. Those that have one need
## a shape in `Surfaces`.
##
## `snowballs`: what stops one. A trunk or a post up to `high`, as thick as players can't walk through unless it says how
## `wide` it is, or a box with `half` its width and its `depth`, or all of it `up_to` its 'top' at each spot, or only its
## 'roof', from either side. Nothing if it's empty.
##
## `branches`: where they begin and end, and how wide they are at the bottom, for snowballs to get stuck in them.
##
## `flying`: what it's in the way of. Bats and ghosts go around what `stands`, and over a tree, which has a `high`. What's `low`
## is only in the way of what comes out of the ground. `reach` is how far it gets from its middle: `AS_RADIUS` is as far as
## players can't walk, and `AS_ROOF` as far as its roof.
##
## `sheds`: what falls off it in fall, and lies around it: 'leaves' or 'needles'.
##
## All sizes are in metres, for one that isn't scaled.

const AS_RADIUS := -1.0
const AS_ROOF := -2.0

const STANDS := { as_a = &'stands', reach = AS_RADIUS }

const KINDS := {
	&'pine': {
		floor = &'', snowballs = { high = 1.4 }, branches = { from = 0.8, to = 4.3, wide = 1.25 },
		flying = { as_a = &'tree', reach = 2.0, high = 6.4 }, sheds = &'needles',
	},
	&'oak': {
		floor = &'', snowballs = { high = 3.0 }, branches = {},
		flying = { as_a = &'tree', reach = 1.9, high = 4.8 }, sheds = &'leaves',
	},
	&'birch': {
		floor = &'', snowballs = { high = 3.6 }, branches = {},
		flying = { as_a = &'tree', reach = 1.1, high = 5.4 }, sheds = &'leaves',
	},
	# The bench around it
	&'oldTree': {
		floor = &'wood', snowballs = { high = 5.0, wide = 0.9 }, branches = {},
		flying = { as_a = &'tree', reach = 4.8, high = 9.3 }, sheds = &'leaves',
	},
	&'rock': { floor = &'stone', snowballs = { up_to = &'top' }, branches = {}, flying = STANDS, sheds = &'' },
	&'stone': { floor = &'', snowballs = { high = 1.6 }, branches = {}, flying = STANDS, sheds = &'' },
	&'log': {
		floor = &'wood', snowballs = { up_to = &'top' }, branches = {}, flying = { as_a = &'low', reach = 1.0 }, sheds = &'',
	},
	# Its ash is soft
	&'campfire': {
		floor = &'cloth', snowballs = { up_to = &'top' }, branches = {}, flying = { as_a = &'low', reach = 1.0 }, sheds = &'',
	},
	&'tent': {
		floor = &'cloth', snowballs = { up_to = &'roof' }, branches = {},
		flying = { as_a = &'stands', reach = 2.4397745797511705 }, sheds = &'',
	},
	&'shelter': {
		floor = &'wood', snowballs = { up_to = &'roof' }, branches = {},
		flying = { as_a = &'stands', reach = AS_ROOF }, sheds = &'',
	},
	# Nobody gets on top, but it needs its shape for keeping players out
	&'table': {
		floor = &'wood', snowballs = { high = 0.5, half = 0.46, depth = 0.42 }, branches = {},
		flying = { as_a = &'stands', reach = 0.9 }, sheds = &'',
	},
	# To the ends of its boards
	&'sign': {
		floor = &'', snowballs = { high = 1.7 }, branches = {}, flying = { as_a = &'stands', reach = 0.8 }, sheds = &'',
	},
	&'rack': { floor = &'', snowballs = { high = 1.5 }, branches = {}, flying = STANDS, sheds = &'' },
	&'post': { floor = &'', snowballs = { high = 1.2 }, branches = {}, flying = STANDS, sheds = &'' },
	# So low and thin that everything flies over or through it
	&'rail': { floor = &'wood', snowballs = {}, branches = {}, flying = {}, sheds = &'' },
	&'wreck': { floor = &'wood', snowballs = { up_to = &'top' }, branches = {}, flying = STANDS, sheds = &'' },
	&'lighthouse': { floor = &'', snowballs = { high = 9.0 }, branches = {}, flying = STANDS, sheds = &'' },
	&'snowman': {
		floor = &'', snowballs = { high = 1.35 }, branches = {}, flying = { as_a = &'stands', reach = 0.7 }, sheds = &'',
	},
	&'christmasTree': {
		floor = &'', snowballs = {}, branches = { from = 0.4, to = 3.6, wide = 1.3 },
		flying = { as_a = &'tree', reach = 1.4, high = 4.1 }, sheds = &'',
	},
	&'cane': {
		floor = &'', snowballs = { high = 4.1 }, branches = {}, flying = { as_a = &'stands', reach = 0.6 }, sheds = &'',
	},
	&'heart': {
		floor = &'', snowballs = { high = 4.4 }, branches = {}, flying = { as_a = &'stands', reach = 1.5 }, sheds = &'',
	},
	&'heartPole': {
		floor = &'', snowballs = { high = 4.4 }, branches = {}, flying = { as_a = &'stands', reach = 0.5 }, sheds = &'',
	},
	# Only what they're tied to is hard
	&'balloons': {
		floor = &'', snowballs = { high = 0.3 }, branches = {}, flying = { as_a = &'stands', reach = 0.7 }, sheds = &'',
	},
	&'eggTree': {
		floor = &'', snowballs = { high = 2.4 }, branches = {},
		flying = { as_a = &'tree', reach = 3.2, high = 7.2 }, sheds = &'',
	},
	&'eggBasket': {
		floor = &'', snowballs = { high = 0.6 }, branches = {}, flying = { as_a = &'stands', reach = 0.6 }, sheds = &'',
	},
	&'ribbonPole': {
		floor = &'', snowballs = { high = 4.4 }, branches = {}, flying = { as_a = &'stands', reach = 0.5 }, sheds = &'',
	},
	# Each of its feet, with half of the way to the other one
	&'arch': {
		floor = &'', snowballs = { high = 1.5 }, branches = {}, flying = { as_a = &'stands', reach = 1.4 }, sheds = &'',
	},
	&'flagPole': {
		floor = &'', snowballs = { high = 6.1 }, branches = {}, flying = { as_a = &'stands', reach = 1.3 }, sheds = &'',
	},
	&'grinningTree': {
		floor = &'', snowballs = { high = 2.2 }, branches = {},
		flying = { as_a = &'tree', reach = 1.75, high = 4.1 }, sheds = &'',
	},
	&'pumpkins': {
		floor = &'', snowballs = { high = 0.8 }, branches = {}, flying = { as_a = &'stands', reach = 0.85 }, sheds = &'',
	},
	# With the lantern on its arm
	&'lanternPole': {
		floor = &'', snowballs = { high = 4.4 }, branches = {}, flying = { as_a = &'stands', reach = 0.9 }, sheds = &'',
	},
}


## What falls off one: 'leaves', 'needles' or ''.
static func sheds(kind: StringName) -> StringName:
	return KINDS[kind].sheds


static func is_leafy(kind: StringName) -> bool:
	return KINDS[kind].sheds == &'leaves'
