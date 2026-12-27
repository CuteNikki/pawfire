class_name Hangout
extends Point
## Smaller places with a fire: those on big islands, away from the middle, and one on an `isle` that people swim to.

const QUARTER := PI / 2

## How far the bare ground reaches, and what stands around the fire, with the open side ahead, which is +z. Those with
## `around` have logs so many metres from the fire, turned this far from the open side.
const KINDS := {
	# Tents in the woods
	&'grove': {
		clearing = 4.6,
		furniture = [
			{ kind = &'tent', x = -4.9, z = -4.0, rotation = 0.9, scale = 1.0 },
			{ kind = &'tent', x = 4.8, z = -4.2, rotation = -0.85, scale = 1.0 },
			{ kind = &'log', x = -3.0, z = 0.6, rotation = QUARTER + 0.2, scale = 1.0 },
			{ kind = &'log', x = 2.9, z = 0.9, rotation = QUARTER - 0.25, scale = 0.92 },
			{ kind = &'log', x = 0.1, z = -3.1, rotation = 0.06, scale = 1.05 },
		],
	},
	# Room for many, out in the open
	&'meadow': { clearing = 5.4, around = 4.0, turns = [0.95, 1.85, 2.72, 3.6, 4.45, 5.35] },
	# On the beach, for looking over the fire at the sea
	&'cove': { clearing = 4.2, around = 3.2, turns = [0.72, 1.7, 4.6, 5.5] },
	# For whoever made it there, with room for something else beside it
	&'isle': {
		clearing = 2.5,
		furniture = [
			{ kind = &'log', x = -2.6, z = 0.2, rotation = QUARTER + 0.2, scale = 0.95 },
			{ kind = &'log', x = 2.6, z = 0.4, rotation = QUARTER - 0.25, scale = 0.95 },
		],
	},
	&'lookout': {
		clearing = 2.7,
		furniture = [
			{ kind = &'log', x = -2.8, z = -0.5, rotation = QUARTER + 0.3, scale = 0.95 },
			{ kind = &'log', x = 2.8, z = -0.5, rotation = QUARTER - 0.3, scale = 0.95 },
		],
	},
}

## 'grove', 'meadow', 'cove', 'lookout' or 'isle'
var kind: StringName
## Which way it's open: to where people come from, or on top of a hill, to where there's the most to see.
var heading: float
## How far the bare ground around its fire reaches, in metres.
var clearing: float


static func make(its_kind: StringName, at: Point, its_heading: float) -> Hangout:
	var hangout := Hangout.new(at.x, at.z)
	hangout.kind = its_kind
	hangout.heading = its_heading
	hangout.clearing = KINDS[its_kind].clearing
	return hangout


## What stands around the fire of one, as dictionaries with `kind`, `x`, `z`, `rotation` and `scale`.
static func furniture_of(its_kind: StringName) -> Array:
	var info: Dictionary = KINDS[its_kind]
	if info.has('furniture'): return info.furniture
	var found := []
	for i: int in info.turns.size():
		var turn: float = info.turns[i]
		found.append({
			kind = &'log',
			x = Exact.sin(turn) * info.around,
			z = Exact.cos(turn) * info.around,
			rotation = turn,
			scale = 0.96 if i % 2 else 1.06,
		})
	return found
