class_name Outing
extends RefCounted
## One time someone sets off, until they stop for real, and in which way they walk, run or fly on it: another one than the last time, and the
## same one on every screen. All of that is in one small number that goes along with where they are, see `Outings` and `Pose.gait`. Never changed.

## How a walk goes on when someone starts to run: one of these that their animal has.
const RUNS_LIKE: Dictionary[StringName, Array] = {
	&"stroll": [&"run"], &"skip": [&"skip"], &"bound": [&"bound"], &"_bounces": [&"bound", &"_cheers_along"], &"_balances": [&"_flies_curves", &"_sprints"],
	&"_swaggers": [&"_trails"], &"_marches": [&"_sprints", &"_gallops"], &"_waddles": [&"_flies_curves"], &"_wanders": [&"_trails", &"_flies_curves"],
	&"_tiptoes": [&"_sprints"], &"_shuffles": [&"run", &"_trails"], &"_struts": [&"_gallops", &"_cheers_along"], &"_swings_along": [&"_cheers_along"],
	&"_looks_about": [&"_flies_curves", &"run"], &"_hops": [&"_hops"], &"_prowls": [&"run", &"_sprints"], &"_lumbers": [&"_gallops"],
	&"_prances": [&"_prances"], &"_scurries": [&"_scurries"],
}
## Those whose steps come at another pace than everyone's. Nobody gets from these into another way without a stop, as feet would slide.
const OTHER_STEPS: Array[StringName] = [&"skip", &"bound", &"_hops", &"_gallops", &"_tiptoes", &"_prances", &"_scurries", &"_hurried"]
## How many numbers there are, from 1 on, as in packages/shared/src/protocol.ts.
const GAITS := 15

## Which one it is, or 0 for someone who never went anywhere.
var number: int
## Whether it's still the same walk as before, only in another way.
var goes_on: bool

static var _found: Dictionary[StringName, PackedInt32Array] = {}


func _init(number_ := 0, goes_on_ := false) -> void:
	number = number_
	goes_on = goes_on_


## Which of the ways that `Poses.ways_of` has for this it is.
func way(named: StringName) -> int: return way_of(named, number)


## The same for any number.
static func way_of(named: StringName, one: int) -> int:
	if named not in _found: _found[named] = _find(named)
	return _found[named][one]


## What it's called.
static func name_of(named: StringName, one: int) -> StringName: return (Poses.ways_of(named)[way_of(named, one)] as Callable).get_method()


static func _find(named: StringName) -> PackedInt32Array:
	var ways: Array[StringName] = []
	for take: Callable in Poses.ways_of(named): ways.append(take.get_method())
	var walk := StringName(String(named).replace("run", "walk"))
	var found := PackedInt32Array([0])
	for one in range(1, GAITS + 1):
		var at := (one - 1) % ways.size()
		if walk != named:
			var alike := (RUNS_LIKE.get(name_of(walk, one), []) as Array).filter(func(like: StringName) -> bool: return like in ways)
			# In threes, or the numbers of the same walk would all have the same run
			@warning_ignore("integer_division")
			if alike: at = ways.find(alike[one / 3 % alike.size()])
		found.append(at)
	return found
