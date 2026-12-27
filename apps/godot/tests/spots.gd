extends "res://tests/checks.gd"
# Where there are fish and snow

func run() -> void:
	for island: Dictionary in expected("spots"):
		var land := Land.new(StringName(island.size), int(island.seed))
		var counts := [0, 0]
		for spot: Array in island.spots:
			var at := Vector3(spot[0], spot[1], spot[2])
			is_equal([Fish.has_fish(land, spot[0], spot[2]), SnowballRules.has_snow(land, "christmas", at), SnowballRules.has_snow(land, "fall", at)], spot.slice(3), "at %s" % at)
			for i in 2: counts[i] += int(spot[3 + i])
		is_true(counts[0] > 50 and counts[1] > 50, "enough of both: %s" % str(counts))
