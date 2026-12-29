extends "res://tests/checks.gd"
# godot --headless --audio-driver Dummy --path . --script tests/footing.gd: whether everyone's feet know what they are on, all over an
# island. Only tents, ashes and a huge mushroom are soft, and nobody hears that at the water's edge, on a slope or next to a tree.

const EVERY := 1.7
# How far from the middle of someone their feet come down, in metres
const FOOT := 0.3
const SOFT: Array[StringName] = [&"tent", &"campfire"]

func run() -> void:
	for island: Array in [[&"huge", 153], [&"medium", 5]]:
		Here.move_to(island[0], island[1])
		_walk(Here.land)
	_tops()
	_edges()

func _walk(land: Land) -> void:
	var edges := 0
	var spots := 0
	for i in int(land.half * 2 / EVERY): for k in int(land.half * 2 / EVERY):
		var x := -land.half + i * EVERY
		var z := -land.half + k * EVERY
		var stands := Surfaces.surface_at(land, x, z, land.terrain_height(x, z) + 0.3, 0.3)
		if stands.height < -0.3: continue
		for turn: float in [0.0, PI / 2, PI, -PI / 2]:
			var at := Vector3(x + sin(turn) * FOOT, stands.height, z + cos(turn) * FOOT)
			var ground := Footing.felt_below(land, at, 0.0, null)
			var is_soft := Surfaces.is_under_tent(land, at.x, at.z) or land.near(at.x, at.z).any(func(prop: Prop) -> bool: return prop.kind in SOFT or (prop.kind == &"shelter" and Shelters.NAMES[prop.shape] == &"mushroom"))
			spots += 1
			if not is_soft: is_true(Noises._of(ground, 3.6) != &"tent_floor", "cloth at %s" % at)
			if at.y > -Footing.AWASH and land.terrain_height(at.x, at.z) > -Footing.AWASH and land.in_spring(at.x, land.terrain_height(at.x, at.z), at.z) == 0.0:
				is_true(ground != &"", "nothing to stand on at %s" % at)
			if land.terrain_height(at.x, at.z) < 0.0 and at.y > -Footing.AWASH and at.y <= 0.0:
				edges += 1
				is_equal(Noises._of(ground, 3.6), &"wet_sand", "the edge of the water at %s" % at)
	is_true(edges > 10 and spots > 1000, "enough of both: %d, %d" % [edges, spots])

# Who dances on a log, a bench or a rock hears that with each paw, also with those that are next to it
func _edges() -> void:
	Here.move_to(&"huge", 153)
	var land := Here.land
	var tried := {}
	for prop in land.props:
		var spots: Array[Vector3] = []
		if prop.kind == &"table": for seat in TableRules.SEATS: spots.append(TableRules.seat_at(Vector3(prop.x, prop.y, prop.z), prop.rotation, seat).place)
		elif prop.kind == &"log": spots.append(Vector3(prop.x, Surfaces.top_of(prop, prop.x, prop.z), prop.z))
		for spot in spots:
			tried[prop.kind] = tried.get(prop.kind, 0) + 1
			for turn in 8:
				var paw := spot + Vector3(sin(turn * TAU / 8), 0, cos(turn * TAU / 8)) * Footing.PAW
				is_equal(Footing.felt_below(land, Footing.paw_on(land, paw, spot), 0.0, null), &"wood", "a paw on a %s" % prop.kind)
	is_true(tried.get(&"table", 0) == 8 and tried.get(&"log", 0) > 5, "tables and logs: %s" % tried)
	# But next to them, and in the air above, it's the ground
	var table: Prop = land.props.filter(func(prop: Prop) -> bool: return prop.kind == &"table")[0]
	for next_to: Vector3 in [Vector3(1.3, 0, 0), Vector3(0, 0, 1.3)]:
		var at := Vector3(table.x, 0, table.z) + next_to
		at.y = land.terrain_height(at.x, at.z)
		is_true(Footing.felt_below(land, at, 0.0, null) != &"wood", "the ground next to a table")

# What's underfoot on top of each thing
func _tops() -> void:
	const FEELS := { &"mushroom": &"mushroom", &"boat": &"hull" }
	var seen := {}
	for island: Array in [[&"huge", 153], [&"medium", 5], [&"large", 8]]:
		Here.move_to(island[0], island[1])
		for prop in Here.land.props:
			if prop.kind != &"shelter": continue
			var kind := Shelters.NAMES[prop.shape]
			var top := Surfaces.top_of(prop, prop.x + 0.5, prop.z)
			seen[kind] = true
			is_equal(Footing.felt_below(Here.land, Vector3(prop.x + 0.5, top, prop.z), 0.0, null), FEELS.get(kind, &"wood"), "on top of the %s" % kind)
	is_true(seen.has(&"mushroom") and seen.has(&"boat"), "both are there: %s" % [seen.keys()])
	is_equal(Noises._of(&"cloth", 1.0), &"tent_floor", "cloth sounds like cloth")
