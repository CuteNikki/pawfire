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
	_ground_below()
	_ground_pieces()
	_patches()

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

# None on the ground below a roof without a floor and around a hot spring either, but right next to those there is
func _ground_below() -> void:
	const BESIDE := 1.0
	const AROUND := 12
	var below := 0
	var next_to := 0
	for island: Array in [[&"huge", 153], [&"small", 8], [&"large", 8]]:
		Here.move_to(island[0], island[1])
		var land := Here.land
		var bare := Roofs.bare_below(land)
		for one in bare:
			is_true(Roofs.is_under(land, one.x, one.y), "the roof is above it")
			for i in AROUND:
				var way := Vector2(sin(i * TAU / AROUND), cos(i * TAU / AROUND))
				var at := Vector2(one.x, one.y) + way * one.z * 0.8
				var ground := Vector3(at.x, land.terrain_height(at.x, at.y), at.y)
				is_true(Roofs.is_under(land, at.x, at.y), "only below the roof")
				is_true(not Footing.keeps_snow(land, at.x, at.y), "nobody takes snow from below a roof")
				if Surfaces.surface_at(land, at.x, at.y, ground.y, Footing.ABOVE).height > ground.y + Footing.ABOVE: continue
				below += 1
				is_true(Footing.felt_below(land, ground, 1.0, null) != &"snow", "nor walks on any at %s" % ground)
				at = Vector2(one.x, one.y) + way * (one.z + BESIDE)
				ground = Vector3(at.x, land.terrain_height(at.x, at.y), at.y)
				if Roofs.is_under(land, at.x, at.y) or Surfaces.surface_at(land, at.x, at.y, ground.y, Footing.ABOVE).prop: continue
				if not Footing.ground_at(land, at.x, at.y) in [&"grass", &"sand"] or Footing._is_by_fire(at.x, at.y): continue
				next_to += 1
				is_equal(Footing.felt_below(land, ground, 1.0, null), &"snow", "but next to it")
		for spring in land.springs:
			for i in AROUND:
				var far := Spot.SPRING.radius + Terrain.SPRING_MELTS - 0.4
				var at := Vector2(spring.x + sin(i * TAU / AROUND) * far, spring.z + cos(i * TAU / AROUND) * far)
				is_true(not Footing.keeps_snow(land, at.x, at.y), "a hot spring melts it")
	is_true(below > 30 and next_to > 20, "enough of both: %d, %d" % [below, next_to])

# The ground's shader hears of every place without snow in all pieces it reaches, and of fires that burn down there
func _ground_pieces() -> void:
	for shape in Shelters.KINDS.size(): is_equal(Shelters.KINDS[shape].floor.is_empty(), Roofs.BARE.has(Shelters.NAMES[shape]), "the ground of a %s is known" % Shelters.NAMES[shape])
	for island: Array in [[&"huge", 153], [&"small", 8], [&"small", 10], [&"medium", 10], [&"large", 11]]:
		var land := Land.new(island[0], island[1])
		var terrain := Terrain.new()
		terrain.warm.resize(Terrain.WARM)
		terrain.warm.fill(Terrain.NOWHERE)
		for i in land.fires.size(): terrain.melt(i, land.fires[i].x, land.fires[i].z, 1.0)
		var roofed := Roofs.bare_below(land)
		var wide := Terrain.CELLS * Land.CELL
		var places := []
		for row in int(land.half * 2 / wide): for column in int(land.half * 2 / wide):
			var area := Rect2(column * wide - land.half, row * wide - land.half, wide, wide)
			var material := terrain._material_at(area, land, roofed)
			if material == terrain.material: continue
			var known: PackedVector3Array = material.get_shader_parameter("fires")
			is_equal(known.size(), Terrain.WARM, "no more than there's room for on %s" % [island])
			for one in roofed:
				if not Terrain._reaches(Vector2(one.x, one.y), one.z, area): continue
				is_true(known.has(one), "a roof is known in its piece")
				if not places.has(one): places.append(one)
			for i in land.fires.size():
				if Terrain._reaches(Vector2(land.fires[i].x, land.fires[i].z), Terrain.MELTED, area): is_true(known.has(terrain.warm[i]), "so is a fire")
		is_equal(places.size(), roofed.size(), "all roofs are known on %s" % [island])
		for i in land.fires.size(): terrain.melt(i, land.fires[i].x, land.fires[i].z, 0.0)
		for one in terrain.sheltered: for i: int in one.near:
			if i < land.fires.size(): is_true(one.material.get_shader_parameter("fires").has(terrain.warm[i]), "and that it went out")
		terrain.free()

# On the ways and around the fires people get snow where they see a patch of it, and nowhere else
func _patches() -> void:
	Here.move_to(Land.HUB_SIZE, Land.HUB_SEED)
	var land := Here.land
	# As it's seen in the picture from above: next to a patch
	is_equal(Footing.ground_at(land, -8.7, -6.8), &"dirt", "someone stands on bare ground")
	is_true(not Footing.keeps_snow(land, -8.7, -6.8), "with none below their feet")
	is_true(Footing.keeps_snow(land, -9.13, -7.6), "there's a patch right in front of them")
	is_true(not is_nan(Footing.way_to_snow(land, -8.7, -6.8, 0.0)), "which is within reach")
	var spots := [0, 0, 0]
	for x in range(-60, 60):
		for z in range(-60, 60):
			var at := Vector2(x, z) * 0.2
			if Footing.ground_at(land, at.x, at.y) != &"dirt": continue
			spots[0] += 1
			spots[1] += int(Footing.keeps_snow(land, at.x, at.y))
			spots[2] += int(Footing.keeps_snow(land, at.x, at.y, 1.0))
	is_true(spots[1] > 0 and spots[1] < spots[0] * 0.1, "only patches are left where everyone walks: %d of %d" % [spots[1], spots[0]])
	is_true(spots[2] > spots[0] * 0.3, "after a blizzard there's a lot more: %d" % spots[2])
	var shader := FileAccess.get_file_as_string("res://game/island/terrain.gdshader")
	for part: String in [
		"const float TRODDEN = %s;" % Footing.TRODDEN, "const float BLOWN_OVER = %s;" % Footing.BLOWN_OVER,
		"smoothstep(%s, %s, edge" % [Footing.TRODDEN_ALL, Footing.TRODDEN_FROM], "snow_cover * 1.12 - 0.06 -",
	]: is_true(part in shader, "the ground is painted with the same numbers: %s" % part)
	is_near(Footing.LIES, 1.12 - 0.06, "and there's as much snow", 1e-6)
