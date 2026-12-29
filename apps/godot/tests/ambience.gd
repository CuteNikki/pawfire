extends "res://tests/checks.gd"
# godot --headless --audio-driver Dummy --path . --script tests/ambience.gd: what places, weather and animals sound like around the player

const BEGINS := 1790000000.0
const FRAME := 0.05
# What's quieter than this next to how loud it gets isn't heard over the wind
const HEARD := 0.1

# What was played, as [name, volume, pitch, place, when]
var heard: Array[Array] = []

func run() -> void:
	root.add_child(Camera3D.new())
	Sounds.the().played.connect(func(name: StringName, volume: float, pitch: float, place: Variant) -> void: heard.append([name, volume, pitch, place, SharedTime.exact]))
	Here.move_to(&"huge", 153)
	await process_frame
	birds()
	grasshoppers()
	over_water()
	fire()
	hot_spring()
	winter()
	slides()
	loops()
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
		Sounds.the()._last.clear()
		Sounds.the()._often.clear()
		ambience.update(FRAME)
	return ambience

func above(x: float, z: float, up := 1.0) -> Vector3: return Vector3(x, maxf(0.0, Here.land.terrain_height(x, z)) + up, z)

func calls_of(kind: StringName, least := 0.0) -> Array: return heard.filter(func(one: Array) -> bool: return one[0] == kind and one[1] >= least)

# --- Animals

func birds() -> void:
	var here := above(30, -40)
	# In about every other square, as on the island
	var all := PackedVector3Array()
	for x in range(-96, 97, 24): for z in range(-96, 97, 24): all.append(Vector3(x + fposmod(z * 7.0, 11.0), 6.0, z + fposmod(x * 5.0, 13.0)))
	var often := func(changes: Dictionary, at := here) -> float:
		listen(at, 600.0, { birds = all }.merged(changes))
		return calls_of(&"bird", HEARD).size() / 10.0
	var day: float = often.call({ nature = "summer" })
	is_true(day > 5.0 and day < 9.0, "%.1f birds are heard in a minute in summer" % day)
	for spot: Vector2 in [Vector2(-30, 40), Vector2(0, 5), Vector2(64, -6)]:
		var there: float = often.call({ nature = "summer" }, above(spot.x, spot.y))
		is_true(there > 4.0 and there < 10.0, "and %.1f at %s" % [there, spot])
	var spring: float = often.call({ nature = "spring", hour = 11.0 })
	var dawn: float = often.call({ nature = "spring", hour = 5.5 })
	is_true(dawn > spring * 1.6 and dawn < spring * 2.4, "%.1f at dawn, and %.1f later" % [dawn, spring])
	var fall: float = often.call({ nature = "fall" })
	is_true(fall > day * 0.4 and fall < day * 0.8, "%.1f in fall" % fall)
	is_equal(often.call({ animals = false }), 0.0, "none for those who want no animals")

	# Two friends some steps apart hear the same ones, with the same song, at the same moment
	var told: Array[Array] = []
	for at: Vector3 in [here, here + Vector3(5, 0, 3)]:
		listen(at, 300.0, { birds = all })
		told.append(calls_of(&"bird", 0.3).map(func(one: Array) -> Array: return [snappedf(one[4], 0.01), one[3], snappedf(one[2], 0.001)]))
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

func grasshoppers() -> void:
	# The middle of the camp with its tents, the edge of the woods and the beach
	for spot: Vector2 in [Vector2(0, 5), Vector2(11.4, 10), Vector2(30, -40), Vector2(18, 63)]:
		listen(above(spot.x, spot.y), 600.0)
		var all := calls_of(&"grasshopper")
		if spot.x == 30: is_true(all.size() > 20, "%d grasshoppers in the grass" % all.size())
		for one: Array in all:
			var at: Vector3 = one[3] if one[3] != null else above(spot.x, spot.y)
			is_true(Ambience._is_meadow(at), "a grasshopper at %s, on %s" % [at, Footing.ground_at(Here.land, at.x, at.z)])
	for weather: Dictionary in [{ rain = 0.6 }, { snow = 1.0 }, { dark = 1.0 }]:
		listen(above(30, -40), 300.0, weather)
		is_equal(calls_of(&"grasshopper").size(), 0, "no grasshoppers with %s" % weather)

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
			var gust := db_to_linear(Ambience.GUSTS * (Wind.gust_at(ears) - Ambience.USUAL_GUST))
			var loud := -21.2 + linear_to_db(ambience._wind._wanted / gust * SoundRecipes.ALL[&"wind"].level)
			is_true(loud > -45.0 and loud < -41.5, "the wind at %s in winter is at %.1f" % [spot, loud])

func slides() -> void:
	var pines: Array[Prop] = Here.land.props.filter(func(prop: Prop) -> bool: return prop.kind == &"pine")
	var told: Array[Array] = [[], []]
	for screen in 2:
		var slides := Slides.new()
		slides.settle(Here.land.props)
		var from := [Vector3.ZERO]
		slides.slid.connect(func(at: Vector3) -> void: from[0] = at)
		slides.landed.connect(func(at: Vector3, take: int, higher: float) -> void: told[screen].append([from[0], at, take, higher]))
		for snow_cover: float in [0.0, 1.0]:
			SharedTime.exact = BEGINS
			while SharedTime.exact < BEGINS + 600.0:
				SharedTime.exact += [FRAME, 0.013][screen]
				slides.update(above(30 + screen, -40), snow_cover)
			if snow_cover == 0.0: is_equal(told[screen].size(), 0, "no snow falls where none is")
	is_equal(told[0], told[1], "both see the same snow fall")
	is_true(told[0].size() > 10 and told[0].size() < 40, "%d times in 10 minutes" % told[0].size())
	for one: Array in told[0]:
		var from: Vector3 = one[0]
		is_true(from.y > one[1].y + 0.4, "it falls")
		is_true(pines.any(func(pine: Prop) -> bool: return Vector2(pine.x - from.x, pine.z - from.z).length() < 2.1 * pine.scale and from.y > pine.y and from.y < pine.y + 5.0 * pine.scale), "out of a pine: %s" % from)
	# Nobody sees what is inside of the branches
	var faces: PackedVector3Array = load(Nature.SHAPES).meshes["pine"].get_faces()
	for edge in Slides.EDGES:
		var wide := 0.0
		for at in faces: if absf(at.y - edge.y) < 0.2: wide = maxf(wide, Vector2(at.x, at.z).length())
		is_true(absf(edge.x - wide) < 0.1, "branches end %.2f m out at a height of %.1f m, where snow falls %.2f m out" % [wide, edge.y, edge.x])

# --- Everyone hears the same

func loops() -> void:
	var one := Sounds.loop(&"waves")
	var other := Sounds.loop(&"waves", true)
	var stream := Sounds.the().cooked(&"waves").variants[0] as AudioStreamOggVorbis
	var round_length := stream.get_length() - stream.loop_offset
	SharedTime.exact = BEGINS
	var part := one._part_now(stream)
	is_near(one._part_now(stream), part, "two who come at the same moment hear the same part", 1e-4)
	SharedTime.exact += round_length * 3 + 1.0
	is_near(fposmod(one._part_now(stream) - part, round_length), 1.0, "and someone who comes later as well", 1e-3)
	one.set_volume(1.0)
	one.step(0.1)
	is_near(fposmod(other._part_now(stream) - one._part_now(stream), round_length), round_length / 2.0, "the second one of them isn't at the same part", 1e-3)
	one.stop()

# The wind gets loud when a gust gets to the player, as far as it's seen in the trees there
func gusts() -> void:
	for weather: Array in [[0.15, 1.5, 3.5], [1.0, 4.5, 8.0]]:
		var at := above(30, -40)
		var ambience := listen(at, 1.0, { wind = weather[0] })
		var all: Array[Vector2] = []
		for i in 1200:
			SharedTime.exact += FRAME * 2
			ambience.update(FRAME * 2)
			var loud := ambience._leaves._wanted + ambience._wind._wanted
			all.append(Vector2(Wind.gust_at(at), linear_to_db(loud)))
		all.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
		for i in range(1, all.size()): if all[i].y < all[i - 1].y - 0.01: return is_true(false, "a stronger gust is louder")
		var by := all[all.size() * 9 / 10].y - all[all.size() / 10].y
		is_true(by > weather[1] and by < weather[2], "gusts are %.1f dB louder than lulls with a wind of %.2f" % [by, weather[0]])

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
		var all: Array[StringName] = [&"wind", &"gale", &"blizzard", &"leaves", &"rain", &"rain_in_tent", &"rain_on_tent", &"waves", &"surf", &"river", &"crickets"]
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
