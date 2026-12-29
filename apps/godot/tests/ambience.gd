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
	over_water()
	thunder()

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
