extends "res://tests/checks.gd"
# Whether nobody does the same thing twice in a row, and nothing is done too often, wherever they are

const PEOPLE := 6
# For how long they are watched, and how often, in seconds
const LONG := 3600.0
const STEP := 0.5
# No more than this share of the time goes to one thing in the rain, and everywhere else with enough to do
const MOST := 0.2
const ENOUGH := 8

func run() -> void:
	for action in Takes.LENGTHS:
		var ways := Poses.ways_of(action)
		var names: Dictionary[StringName, bool] = {}
		for way: Callable in ways: names[way.get_method()] = true
		is_equal(names.size(), ways.size(), "%s has all of its ways once" % action)
	for place in Fidgets.PLACES:
		for action: StringName in [Fidgets.standing(place), Fidgets.sitting(place)]:
			var ways := Poses.ways_of(action)
			var done: Dictionary[StringName, float] = {}
			var again := 0
			for who in PEOPLE:
				var takes := Takes.new()
				var last := &""
				var since := INF
				for i in int(LONG / STEP):
					takes.update(action, Rounds.seed_of(["person", who]), i * STEP, 0)
					var now: StringName = ways[takes.style].get_method()
					done[now] = done.get(now, 0.0) + STEP
					if takes.since < since and last == now: again += 1
					last = now
					since = takes.since
			is_equal(again, 0, "%s: the same twice in a row" % action)
			if ways.size() < ENOUGH: continue
			for what in done: is_true(done[what] / LONG / PEOPLE < MOST, "%s: %s for %.0f%% of the time" % [action, what, done[what] / LONG / PEOPLE * 100.0])
