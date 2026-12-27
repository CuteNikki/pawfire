extends "res://tests/checks.gd"
# Where there are fish and snow, and what of it people feel below their feet

func run() -> void:
	for island: Dictionary in expected("spots"):
		var land := Land.new(StringName(island.size), int(island.seed))
		var counts := [0, 0]
		for spot: Array in island.spots:
			var at := Vector3(spot[0], spot[1], spot[2])
			is_equal([Fish.has_fish(land, spot[0], spot[2]), SnowballRules.has_snow(land, "christmas", at), SnowballRules.has_snow(land, "fall", at)], spot.slice(3), "at %s" % at)
			for i in 2: counts[i] += int(spot[3 + i])
		is_true(counts[0] > 50 and counts[1] > 50, "enough of both: %s" % str(counts))
	_shelters()

# There's snow on the roof of a shelter, but none on the floor, the steps and the benches below it
func _shelters() -> void:
	var roofs := 0
	var floors := 0
	var steps := 0
	for island: Array in [[&"huge", 153], [&"medium", 5], [&"large", 8]]:
		Here.move_to(island[0], island[1])
		var land := Here.land
		for prop in land.props:
			if prop.kind != &"shelter": continue
			for i in 60:
				var x := prop.x + sin(float(i)) * (i % 12) * 0.25
				var z := prop.z + cos(float(i)) * (i % 12) * 0.25
				var ground := land.terrain_height(x, z)
				var roof := Surfaces.top_of(prop, x, z)
				if roof > -INF:
					roofs += 1
					is_equal(Footing.felt_below(land, Vector3(x, roof, z), 1.0, null), &"snow", "snow on a roof")
				var below := Surfaces.surface_at(land, x, z, ground + 0.5, 0)
				if below.prop != prop: continue
				if below.height < ground + Footing.ABOVE:
					steps += 1
					is_true(not Footing.keeps_snow(land, x, z), "nobody takes snow out of a step")
				else: floors += 1
				is_equal(Footing.felt_below(land, Vector3(x, below.height, z), 1.0, null), &"wood", "none below it")
	is_true(roofs > 50 and floors > 50 and steps > 10, "enough of each: %d, %d, %d" % [roofs, floors, steps])
