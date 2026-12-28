class_name Outing
extends RefCounted
## One time someone sets off, until they stop for real, and in which way they walk, run or fly on it: another one than the last time, and the
## same one on every screen. Never changed once it's there, see `Outings`.

## How a walk goes on when someone starts to run: the first of these that their animal has and that they didn't do the last time.
const RUNS_LIKE: Dictionary[StringName, Array] = {
	&"stroll": [&"run"], &"skip": [&"skip"], &"bound": [&"bound"], &"_bounces": [&"bound", &"_cheers_along"], &"_balances": [&"_flies_curves", &"_sprints"],
	&"_swaggers": [&"_trails"], &"_marches": [&"_sprints", &"_gallops"], &"_waddles": [&"_flies_curves"], &"_wanders": [&"_trails", &"_flies_curves"],
	&"_tiptoes": [&"_sprints"], &"_shuffles": [&"run", &"_trails"], &"_struts": [&"_gallops", &"_cheers_along"], &"_swings_along": [&"_cheers_along"],
	&"_looks_about": [&"_flies_curves", &"run"], &"_hops": [&"_hops"], &"_prowls": [&"run", &"_sprints"], &"_lumbers": [&"_gallops"],
	&"_prances": [&"_prances"], &"_scurries": [&"_scurries"],
}
## Those whose steps come at another pace than everyone's. Nobody gets from these into another way without a stop, as feet would slide.
const OTHER_STEPS: Array[StringName] = [&"skip", &"bound", &"_hops", &"_gallops", &"_tiptoes", &"_prances", &"_scurries", &"_hurried"]

## What was up to chance about this one and those before it, the latest last. Below 0 for a change on the way.
var _chances: PackedInt64Array
var _found: Dictionary[StringName, int] = {}


func _init(chances: PackedInt64Array) -> void: _chances = chances


## Whether it's still the same walk as before, only in another way.
func goes_on() -> bool: return _chances.size() > 0 and _chances[-1] < 0


## Which of the ways that `Poses.ways_of` has for this it is.
func way(named: StringName) -> int:
	if named not in _found: _found[named] = _find(named)
	return _found[named]


func _find(named: StringName) -> int:
	var ways := _names(named)
	if ways.size() < 2: return 0
	var walk := StringName(String(named).replace("run", "walk"))
	var walks: Array[StringName] = []
	if walk != named: walks = _names(walk)
	var now := -1
	var walked := -1
	for one in _chances:
		if walks: walked = _next(walks, walked, one)
		var before := now
		now = _next(ways, now, one)
		if one < 0 or not walks: continue
		for like: StringName in RUNS_LIKE.get(walks[walked], []):
			var at := ways.find(like)
			if at < 0 or at == before: continue
			now = at
			break
	return maxi(now, 0)


## Which one comes after `last`, by a number up to chance. That number alone says it nearly always, so that those who missed what was before
## see the same soon.
static func _next(ways: Array[StringName], last: int, one: int) -> int:
	var chance := absi(one)
	if one < 0 and last >= 0 and ways[last] in OTHER_STEPS: return last
	var open: Array[int] = []
	for i in ways.size(): if one >= 0 or ways[i] not in OTHER_STEPS: open.append(i)
	if open.is_empty(): return last
	var many := open.size()
	var at := chance % many
	if open[at] != last or many == 1: return open[at]
	@warning_ignore("integer_division")
	return open[(at + 1 + chance / many % (many - 1)) % many]


static func _names(named: StringName) -> Array[StringName]:
	var found: Array[StringName] = []
	for take: Callable in Poses.ways_of(named): found.append(take.get_method())
	return found
