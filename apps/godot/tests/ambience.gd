extends "res://tests/checks.gd"
# godot --headless --audio-driver Dummy --path . --script tests/ambience.gd: what places, weather and animals sound like around the player

const BEGINS := 1790000000.0
const FRAME := 0.05

# What was played, as [name, volume, pitch, place, when]
var heard: Array[Array] = []

func run() -> void:
	root.add_child(Camera3D.new())
	Sounds.the().played.connect(func(name: StringName, volume: float, pitch: float, place: Variant) -> void: heard.append([name, volume, pitch, place, SharedTime.exact]))
	Here.move_to(&"huge", 153)
	await process_frame
	grasshoppers()
	over_water()
	thunder()
	roofs()

# What someone hears at a spot for so many seconds
func listen(at: Vector3, seconds: float, changes := {}, from := BEGINS) -> Ambience:
	var ambience := Ambience.new()
	for name: String in changes: ambience.set(name, changes[name])
	Sounds.listen(at, 0.0)
	heard.clear()
	SharedTime.exact = from
	while SharedTime.exact < from + seconds:
		SharedTime.exact += FRAME
		# Much quicker than sounds may come after each other
		Sounds.the()._playing = 0
		Sounds.the()._others_at.clear()
		Sounds.the()._own_at.clear()
		Sounds.the()._often.clear()
		ambience.update(FRAME)
	return ambience

func above(x: float, z: float, up := 1.0) -> Vector3: return Vector3(x, maxf(0.0, Here.land.terrain_height(x, z)) + up, z)

func calls_of(kind: StringName, least := 0.0) -> Array: return heard.filter(func(one: Array) -> bool: return one[0] == kind and one[1] >= least)

# --- Animals

func grasshoppers() -> void:
	# The middle of the camp with its tents, the edge of the woods and the beach
	for spot: Vector2 in [Vector2(0, 5), Vector2(11.4, 10), Vector2(30, -40), Vector2(18, 63)]:
		listen(above(spot.x, spot.y), 600.0)
		var all := calls_of(&"grasshopper")
		if spot.x == 30: is_true(all.size() > 20, "%d grasshoppers in the grass" % all.size())
		for one: Array in all:
			var at: Vector3 = one[3] if one[3] != null else above(spot.x, spot.y)
			is_equal(no_meadow(at), "", "a grasshopper at %s" % at)
	for weather: Dictionary in [{ rain = 0.6 }, { snow = 1.0 }, { dark = 1.0 }]:
		listen(above(30, -40), 300.0, weather)
		is_equal(calls_of(&"grasshopper").size(), 0, "no grasshoppers with %s" % weather)

	# Those who look at the ground there see this
	for spot: Array in [
		[0, 5, false, "the middle of the camp"], [11.4, 10, false, "in a tent"], [-16.2, 0, false, "in a shelter"], [40.4, -77.8, false, "on a way"], [78, 30, false, "at the lookout"],
		[18, 63, false, "on the beach"], [45, 54, false, "in a bay"], [-31, -14, false, "in the river"], [-47, -43, false, "in a hot spring"], [30, -40, true, "in the woods"], [42.3, -80.5, true, "next to a way"],
	]:
		is_equal(Ambience._is_meadow(above(spot[0], spot[1])), spot[2], "grass %s" % spot[3])

# Why there can't be any grass at a spot, only from where things are, or nothing
func no_meadow(at: Vector3) -> String:
	const LOW := 0.2
	const BEACH := 0.6
	const INLAND := 15.0
	const IN_TENT := 1.2
	const ASHES := 2.0
	if at.y < LOW or at.y < BEACH and Here.land.coast_distance(at.x, at.z) > -INLAND: return "sand or water"
	for prop in Here.land.props: if prop.kind in [&"tent", &"shelter"] and Vector2(at.x - prop.x, at.z - prop.z).length() < IN_TENT: return "below a roof"
	for one: Variant in Here.land.fires: if Vector2(at.x - one.x, at.z - one.z).length() < ASHES: return "at a fire"
	for spring in Here.land.springs: if Vector2(at.x - spring.x, at.z - spring.z).length() < ASHES: return "in a spring"
	return ""

# --- Places

func over_water() -> void:
	# At the end of a dock, in a bay where `Land.woods` says that it's all trees
	var dock := above(45, 54, 5.0)
	is_true(Here.land.woods(dock.x, dock.z) > 0.9, "there could be woods at the dock")
	var night := { dark = 1.0 }
	var there := listen(dock, 1.0, night)
	var beach := listen(above(18, 63), 1.0, night)
	var woods := listen(above(11.4, 6), 1.0, night)
	is_true(there._leaves._wanted < beach._leaves._wanted and beach._leaves._wanted < woods._leaves._wanted * 0.6, "leaves over the water %.2f, at the beach %.2f, in the woods %.2f" % [there._leaves._wanted, beach._leaves._wanted, woods._leaves._wanted])
	is_true(there._crickets._wanted < beach._crickets._wanted * 0.6, "crickets over the water %.2f, at the beach %.2f" % [there._crickets._wanted, beach._crickets._wanted])

# --- Lightning

func thunder() -> void:
	var bolt := LightningBolt.new()
	for spot: Vector2 in [Vector2(0, 5), Vector2(78, 30), Vector2(-103, 35)]:
		var ears := above(spot.x, spot.y)
		for far: float in [0.1, 0.6]:
			for i in 8:
				var turn := i * TAU / 8
				bolt.strike(turn, far, i + int(far * 100), 1.0, 0.0, ears, Here.land)
				listen(ears, 5.0, { rain = 1.0, wind = 1.0, lightning = { ago = 0.0, turn = turn, far = far, shape = 1 } })
				var place: Vector3 = calls_of(&"strike" if far < Weather.STRIKES.close else &"thunder")[0][3]
				var off := ((place - ears) * Vector3(1, 0, 1)).angle_to((bolt.position - ears) * Vector3(1, 0, 1))
				is_true(rad_to_deg(off) < 1.0, "lightning at %.0f, %.0f degrees, is heard %.0f degrees from where it's seen" % [far * 100, rad_to_deg(turn), rad_to_deg(off)])
	bolt.free()

# --- Roofs

# How loud all of what goes on is, as power, where each file is about as loud as the others
func power(one: Ambience, all: Array) -> float: return all.reduce(func(sum: float, loop: StringName) -> float: return sum + (one.get("_" + loop)._wanted * SoundRecipes.ALL[loop].level) ** 2, 0.0)

func roofs() -> void:
	var kinds := {}
	for prop in Here.land.props:
		if prop.kind != &"tent" and prop.kind != &"shelter": continue
		var below := above(prop.x + 0.6, prop.z + 0.6, 0.15)
		is_equal(Surfaces.roof_above(Here.land, below), prop.kind, "what's above someone in a %s" % prop.kind)
		is_equal(Surfaces.roof_above(Here.land, below + Vector3(0, 9, 0)), &"", "and nothing on top of it")
		kinds[prop.kind] = true
	is_equal(kinds.size(), 2, "both are on the island")
	var at := above(11.4, 10)
	for weather: Dictionary in [{ rain = 0.6, wind = 0.4 }, { rain = 1.0, wind = 1.0 }, { snow = 1.0, wind = 1.0 }]:
		var all: Array[StringName] = [&"wind", &"gale", &"blizzard", &"leaves", &"rain", &"rain_on_tent", &"waves", &"surf", &"river", &"crickets"]
		var outside := power(listen(at, 3.0, weather), all)
		var tent := listen(at, 3.0, weather.merged({ roof = &"tent" }))
		var quieter := 10.0 * log(power(tent, all) / outside) / log(10.0)
		is_true(quieter < -4.0 and quieter > -7.0, "%s is %.1f dB in a tent" % [weather, quieter])
		var shelter := listen(at, 3.0, weather.merged({ roof = &"shelter" }))
		is_true(shelter._rain_on_tent._wanted < 0.001, "there's no cloth above someone in a shelter")
		quieter = 10.0 * log(power(shelter, all) / outside) / log(10.0)
		is_true(quieter <= 0.0 and quieter > -3.0, "%s is %.1f dB in a shelter" % [weather, quieter])
	for kind: Dictionary in [{ far = 0.1, name = &"strike" }, { far = 0.6, name = &"thunder" }]:
		var loud: Array[float] = []
		for roof: StringName in [&"", &"tent"]:
			var ambience := listen(at, 3.0, { roof = roof })
			ambience.lightning = { ago = 0.0, turn = 1.0, far = kind.far, shape = 1 }
			heard.clear()
			for i in 100: ambience.update(FRAME)
			loud.append(calls_of(kind.name)[0][1])
		is_true(loud[1] < loud[0] * 0.7, "%s in a tent" % kind.name)
