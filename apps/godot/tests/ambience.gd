extends "res://tests/checks.gd"
# godot --headless --audio-driver Dummy --path . --script tests/ambience.gd: what places, weather and animals sound like around the player

const BEGINS := 1790000000.0
const FRAME := 0.05
# What's quieter than this next to how loud it gets isn't heard over the wind
const HEARD := 0.1

# What was played, as [name, volume, pitch, place, when, which one of its kind]
var heard: Array[Array] = []

func run() -> void:
	root.add_child(Camera3D.new())
	Sounds.the().played.connect(func(name: StringName, volume: float, pitch: float, place: Variant) -> void: heard.append([name, volume, pitch, place, SharedTime.exact, Sounds.the()._last[name]]))
	Here.move_to(&"huge", 153)
	await process_frame
	birds()
	grasshoppers()
	over_water()
	fire()
	hot_spring()
	winter()
	calm_days()
	slides()
	gusts()
	air()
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

func birds() -> void:
	var here := above(30, -40)
	# A few in each part of the island
	var all := PackedVector3Array()
	for x in range(-99, 100, 18): for z in range(-99, 100, 18): all.append(Vector3(x + fposmod(z * 7.0, 11.0), 6.0, z + fposmod(x * 5.0, 13.0)))
	var often := func(changes: Dictionary, at := here) -> float:
		listen(at, 600.0, { birds = all }.merged(changes))
		return calls_of(&"bird", HEARD).size() / 10.0
	var day: float = often.call({ nature = "summer" })
	is_true(day > 2.5 and day < 6.0, "%.1f birds are heard in a minute in summer" % day)
	for spot: Vector2 in [Vector2(-30, 40), Vector2(0, 5), Vector2(64, -6)]:
		var there: float = often.call({ nature = "summer" }, above(spot.x, spot.y))
		is_true(there > 2.0 and there < 7.0, "and %.1f at %s" % [there, spot])
	var spring: float = often.call({ nature = "spring", hour = 11.0 })
	var dawn: float = often.call({ nature = "spring", hour = 5.5 })
	is_true(dawn > 7.0 and dawn < 12.0 and dawn > spring * 1.5 and dawn < spring * 2.2, "%.1f at dawn, and %.1f later" % [dawn, spring])
	var fall: float = often.call({ nature = "fall" })
	is_true(fall > day * 0.4 and fall < day * 0.8, "%.1f in fall" % fall)
	is_equal(often.call({ animals = false }), 0.0, "none for those who want no animals")

	# There are only a few kinds of songs: never the same twice in a row from one square of the island, and seldom from two of them. None is loud.
	for hour: float in [5.5, 11.0]:
		listen(here + Vector3(1, 0, 0), 1800.0, { nature = "spring", hour = hour, birds = all })
		var sung := calls_of(&"bird", HEARD)
		var again := 0
		var in_square := 0
		var last := {}
		for i in range(1, sung.size()): again += int(sung[i][5] % Ambience.KINDS == sung[i - 1][5] % Ambience.KINDS)
		for one: Array in calls_of(&"bird"):
			var square := Vector2i(floori(one[3].x / Ambience.PARTS), floori(one[3].z / Ambience.PARTS))
			# Not those of which some are too far away
			if ((Vector2(square) + Vector2(0.5, 0.5)) * Ambience.PARTS).distance_to(Vector2(here.x, here.z)) > Ambience.PARTS: continue
			in_square += int(last.get(square, -1) == one[5] % Ambience.KINDS)
			last[square] = one[5] % Ambience.KINDS
		is_true(sung.size() > 40 and again <= sung.size() * 0.2, "%d of %d songs are like the one before" % [again, sung.size()])
		is_equal(in_square, 0, "none of them from the same square")
		is_true(sung.all(func(call: Array) -> bool: return call[1] <= Ambience.LOUDEST_BIRD + 0.001), "none is loud, however close")

	# One that is alone sings now and then, but never answers itself, and gets a little louder for those who come closer
	var alone := here + Vector3(-9, 5, -4)
	for spot: Vector3 in [here, here + Vector3(-18, 0, 5), here + Vector3(-9, 0, -10)]:
		listen(spot, 1800.0, { nature = "spring", hour = 5.5, birds = PackedVector3Array([alone]) })
		var sung := calls_of(&"bird").map(func(call: Array) -> float: return call[4])
		var least := INF
		for i in range(1, sung.size()): least = minf(least, sung[i] - sung[i - 1])
		is_true(sung.size() > 40 and least >= 20.0, "a single bird sings %d times in half an hour, %.1f s apart or more" % [sung.size(), least])
	var loud: Array = [3.0, 8.0, 17.0, 30.0].map(func(away: float) -> float:
		listen(alone + Vector3(away, 0, 0), 300.0, { nature = "spring", hour = 5.5, birds = PackedVector3Array([alone]) })
		return calls_of(&"bird")[0][1] if calls_of(&"bird") else 0.0)
	is_true(loud[0] > loud[1] * 1.03 and loud[1] > loud[2] * 1.1 and loud[2] > loud[3] * 1.5, "from 3, 8, 17 and 30 m away it's %s" % [loud])
	# Nor do two on the same branch, but others do
	for apart: float in [1.0, 6.0]:
		listen(here, 1800.0, { nature = "spring", hour = 5.5, birds = PackedVector3Array([alone, alone - Vector3(0, 0, apart)]) })
		var answers := 0
		var sung := calls_of(&"bird")
		for i in range(1, sung.size()): answers += int(sung[i][4] - sung[i - 1][4] < 5.0)
		is_true(answers == 0 if apart < 3.0 else answers > 10, "%d answers from one %.0f m next to it" % [answers, apart])

	# Two friends some steps apart hear the same ones, with the same song, at the same moment
	var told: Array[Array] = []
	for at: Vector3 in [here, here + Vector3(5, 0, 3)]:
		listen(at, 300.0, { birds = all })
		told.append(calls_of(&"bird", 0.2 if told else 0.3).map(func(one: Array) -> Array: return [snappedf(one[4], 0.01), one[3], snappedf(one[2], 0.001)]))
	var same := told[0].filter(func(one: Array) -> bool: return one in told[1])
	is_true(told[0].size() > 5 and same.size() >= told[0].size() * 0.8, "%d of %d are heard by both" % [same.size(), told[0].size()])

	# Gulls all circle at one end of the island, and nobody at the other end waits for their turn in vain
	var gulls := PackedVector3Array()
	for i in 9: gulls.append(Vector3(80 + i, 14, 30 - i * 2))
	listen(above(78, 30), 600.0, { gulls = gulls })
	var close := calls_of(&"gull", HEARD).size() / 10.0
	is_true(close > 0.6 and close < 3.0, "%.1f gulls in a minute" % close)
	listen(above(-60, -40), 600.0, { gulls = gulls })
	is_equal(calls_of(&"gull").size(), 0, "and none where there are none")

	# In bad weather nobody is in the mood to sing, in any season and at any time of day
	for weather: String in WeatherNow.CONDITIONS:
		var like: Array = WeatherNow.CONDITIONS[weather]
		var most := 0
		for nature: String in ["spring", "winter"]:
			for hour: float in [5.5, 11.0]:
				listen(here, 1200.0, { nature = nature, hour = hour, birds = all, gulls = PackedVector3Array([here + Vector3(9, 14, 0)]), rain = like[WeatherNow.RAIN], snow = like[WeatherNow.SNOW], wind = like[WeatherNow.WIND] })
				most += calls_of(&"bird").size() + calls_of(&"gull").size()
		is_true(most == 0 if weather in ["storm", "blizzard"] else most > 0, "%d calls in 80 minutes of %s" % [most, weather])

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

	# Water around the swimmer, however far the beach is, but not on land, by the river or high up in the air
	var far := listen(above(57, 106), 5.0)
	is_true(far._lapping._wanted > 0.4 and far._lapping._wanted > far._waves._wanted, "water around someone far out: %.2f, and %.2f of the beach" % [far._lapping._wanted, far._waves._wanted])
	for spot: Vector3 in [above(18, 63), above(30, -40), above(-31, -14), above(57, 106, 30.0)]:
		is_true(listen(spot, 5.0)._lapping._wanted < 0.02, "but not at %s: %.2f" % [spot, listen(spot, 5.0)._lapping._wanted])

# A camp is heard before anyone gets to it, and from its tents. Close to the fire it's as loud as it was, and the home screen has as much.
func fire() -> void:
	var at := func(away: float, changes := {}) -> float:
		var ears := above(0, away, 0.0)
		ears.y = Here.land.terrain_height(0, 0)
		return listen(ears, 3.0, changes)._fire._wanted
	is_near(at.call(2.0), 1.0, "all of the fire next to it", 0.001)
	var tent := Here.land.props.filter(func(prop: Prop) -> bool: return prop.kind == &"tent")[0] as Prop
	is_true(listen(above(tent.x, tent.z), 3.0, { roof = &"tent" })._fire._wanted > 0.1, "it's heard in a tent")
	is_true(at.call(16.0) > 0.12 and at.call(27.0) == 0.0, "and on the way to the camp")
	for away: float in [3.0, 8.0, 12.0]: is_near(at.call(away, { is_home = true }), Sounds.fading(away, 17.0) * 0.5, "on the home screen, %.0f m away" % away, 0.002)

func hot_spring() -> void:
	var spring := Here.land.springs[0]
	var loud: Array[float] = []
	for away: float in [0.0, 2.5, 6.0, 10.0, 14.0]: loud.append(listen(above(spring.x + away, spring.z, 0.3), 5.0)._bubbles._wanted)
	is_true(loud[0] > 0.99 and loud[1] > 0.8 and loud[2] > 0.3 and loud[3] > 0.05 and loud[4] < 0.004, "a hot spring gets quieter over some steps: %s" % [loud])

# Away from the water and the fires, snow is quiet, but it doesn't seem as if the sound was off
func winter() -> void:
	for spot: Vector2 in [Vector2(30, -40), Vector2(78, 30)]:
		for weather: Dictionary in [{ snow = 1.0, wind = 0.2 }, { wind = 0.15, dark = 1.0 }]:
			var ears := above(spot.x, spot.y)
			var ambience := listen(ears, 3.0, weather.merged({ nature = "winter" }))
			# All files that go on are at -21
			var gust := db_to_linear(Ambience.GUSTS * (ambience._gust_at(ears, Ambience.CALM_STRONG) - Ambience.USUAL_GUST))
			var loud := -21.2 + linear_to_db(ambience._wind._wanted / gust * SoundRecipes.ALL[&"wind"].level)
			is_true(loud > -45.0 and loud < -41.5, "the wind at %s in winter is at %.1f" % [spot, loud])

# Nor is a calm day silent, up on the hill or in a tent, and it isn't windy either
func calm_days() -> void:
	for spot: Array in [["the woods", 30, -40, &"", -46.5, -43.5], ["the lookout", 78, 30, &"", -44.5, -41.5], ["a tent", 11.4, 10, &"tent", -50.0, -46.0]]:
		for weather: Dictionary in [{}, { wind = 0.05 }, { nature = "fall" }, { dark = 1.0 }, { nature = "spring", wind = 0.3 }]:
			var ears := above(spot[1], spot[2])
			var ambience := listen(ears, 3.0, weather.merged({ roof = spot[3] }))
			var gust := db_to_linear(Ambience.GUSTS * (ambience._gust_at(ears, Ambience.CALM_STRONG) - Ambience.USUAL_GUST))
			var loud := -21.2 + linear_to_db(ambience._wind._wanted / gust * SoundRecipes.ALL[&"wind"].level)
			is_true(loud > spot[4] and loud < spot[5], "the wind of %s with %s is at %.1f" % [spot[0], weather, loud])

func slides() -> void:
	# How long grains really take from there, on their way through the air
	var particles := Particles.new()
	root.add_child(particles)
	particles.land = Here.land
	var told: Array[Array] = [[], []]
	for screen in 2:
		var slides := Slides.new()
		slides.settle(Here.land.props)
		var from := []
		slides.slid.connect(func(tree: Prop, at: Vector3) -> void: from.assign([tree, at, SharedTime.exact]))
		slides.landed.connect(func(at: Vector3, take: int, higher: float) -> void: told[screen].append([from[0], from[1], at, take, higher, SharedTime.exact - from[2]]))
		for snow_cover: float in [0.0, 1.0]:
			SharedTime.exact = BEGINS
			while SharedTime.exact < BEGINS + 600.0:
				SharedTime.exact += FRAME
				slides.update(above(30 + screen, -40), snow_cover)
			if snow_cover == 0.0: is_equal(told[screen].size(), 0, "no snow falls where none is")
	is_equal(told[0], told[1], "both see the same snow fall")
	is_true(told[0].size() > 10 and told[0].size() < 40, "%d times in 10 minutes" % told[0].size())
	for one: Array in told[0]:
		is_true(one[0].kind == &"pine" and Vector2(one[1].x - one[0].x, one[1].z - one[0].z).length() < 2.0 * one[0].scale, "off a pine: %s" % one[1])
		var lasts := particles.lands_after(Particles.KINDS[&"grain"], one[1], Vector3.ZERO, 0.0) + Particles.SLIDES / 2.0
		is_true(absf(one[5] - lasts) < 0.1, "heard after %.2f s, and most of it lands after %.2f s" % [one[5], lasts])
	particles.free()

# --- Wind

# The wind gets loud when a gust gets to the player, as far as it's seen in the trees there, but not each time and not equally: it isn't
# something that comes and goes by itself every few seconds.
func gusts() -> void:
	const EVERY := 0.1
	const LEAST := 2.0
	const MOST := 12.0
	for weather: Array in [[{ wind = 0.15 }, 2.0, 5.0, 0.7, 0.6], [{ wind = 1.0, rain = 1.0 }, 1.5, 5.0, 0.5, 0.4], [{ wind = 1.0, snow = 1.0 }, 1.5, 5.0, 0.5, 0.4]]:
		var at := above(30, -40)
		var ambience := listen(at, 1.0, weather[0])
		var loud := PackedFloat32Array()
		var seen := PackedFloat32Array()
		for i in 6000:
			SharedTime.exact += EVERY
			ambience.update(EVERY)
			loud.append(10.0 * log(power(ambience, [&"wind", &"gale", &"blizzard", &"leaves", &"rain"])) / log(10.0))
			seen.append(Wind.gust_at(at))
		is_true(_alike(loud, seen, 0) > weather[3], "with %s, it goes with the trees by %.2f" % [weather[0], _alike(loud, seen, 0)])
		var most := 0.0
		for later in range(LEAST / EVERY, MOST / EVERY): most = maxf(most, _alike(loud, loud, later))
		is_true(most < weather[4], "and is like itself some seconds later by %.2f" % most)
		var steps := 0.0
		for i in range(1, loud.size()): steps = maxf(steps, absf(loud[i] - loud[i - 1]))
		is_true(steps < 1.2, "it never jumps by more than %.2f dB" % steps)
		# Each gust that's easy to see is louder than a lull on a calm day
		var strong := PackedFloat32Array()
		var lulls := PackedFloat32Array()
		for i in loud.size():
			if seen[i] > 0.85: strong.append(loud[i])
			elif seen[i] < 0.35: lulls.append(loud[i])
		strong.sort()
		lulls.sort()
		var least := strong[strong.size() / 10] - lulls[lulls.size() / 2]
		is_true(least > (1.5 if weather[0].wind < 1.0 else -0.5), "a strong one is at least %.1f dB louder than a lull" % least)
		loud.sort()
		var by := loud[loud.size() * 9 / 10] - loud[loud.size() / 10]
		is_true(by > weather[1] and by < weather[2], "gusts are %.1f dB louder than lulls" % by)

# How much one goes with another so many steps later, up to 1 for all of it
func _alike(one: PackedFloat32Array, other: PackedFloat32Array, later: int) -> float:
	var middle := Vector2.ZERO
	for i in one.size(): middle += Vector2(one[i], other[i]) / one.size()
	var both := 0.0
	var each := Vector2.ZERO
	for i in one.size() - later:
		var off := Vector2(one[i], other[i + later]) - middle
		both += off.x * off.y
		each += off * off
	return both / sqrt(each.x * each.y)

# --- In the air

func air() -> void:
	var loud := func(speed: float, high: float, flies := true) -> float:
		var from := above(-40, 0, high)
		var ambience := listen(from, 1.0, { flies = flies })
		for i in 80:
			Sounds.listen(from + Vector3(speed * FRAME * i, 0, 0), 0.0)
			ambience.update(FRAME)
		return -21.2 + linear_to_db(ambience._air._wanted * SoundRecipes.ALL[&"wind"].level) if ambience._air._wanted > Sounds.SMALL else -INF
	is_equal(loud.call(0.0, 30.0), -INF, "nothing while hovering")
	is_equal(loud.call(9.0, 30.0, false), -INF, "nor for someone who's carried")
	is_near(loud.call(9.0, 30.0), -36.0, "flying", 0.7)
	is_true(loud.call(9.0, 1.0) < loud.call(9.0, 30.0), "less of it close to the ground")
	is_near(loud.call(40.0, 30.0), -32.0, "as fast as it gets", 0.7)
	is_true(loud.call(400.0, 30.0) < -31.5, "and never more, wherever someone suddenly is")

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
