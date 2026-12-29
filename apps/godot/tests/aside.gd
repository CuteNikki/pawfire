extends "res://tests/checks.gd"
# The camera that goes aside while someone cooks or fishes: only once, softly, never against the player, and never into a tree

const STEP := 1.0 / 60
const EYES := Vector3(0, 0.9, 0)

func run() -> void:
	var land := Land.new(&"small", 7)
	Here.settle(land)
	var orbit := OrbitCamera.new()
	root.add_child(orbit)
	_glides(orbit)
	_leaves_it_to_the_player(orbit)
	_finds_a_side(orbit, land)
	_sees_over_the_stones(orbit, land)
	orbit.queue_free()

func _stay(orbit: OrbitCamera, seconds: float) -> void: for i in roundi(seconds / STEP): orbit.follow(EYES, STEP)

func _glides(orbit: OrbitCamera) -> void:
	orbit.yaw = 1.0
	orbit.snap(EYES)
	orbit.glide_to(1.8)
	var fastest := 0.0
	for i in 150:
		var before := orbit._yaw
		orbit.follow(EYES, STEP)
		fastest = maxf(fastest, absf(orbit._yaw - before) / STEP)
	is_near(orbit.yaw, 1.8, "gets there", 0.001)
	is_true(fastest < 0.9, "softly: %.2f radians a second" % fastest)

func _leaves_it_to_the_player(orbit: OrbitCamera) -> void:
	orbit.yaw = 1.0
	orbit.snap(EYES)
	orbit.forget_turns()
	orbit.glide_to(1.8)
	_stay(orbit, 0.3)
	# A pixel or two back and forth, in every frame of a second
	for i in 60:
		orbit.turn(0.006 if i % 2 else -0.0055)
		orbit.tilt(0.004 if i % 3 else -0.008)
		orbit.follow(EYES, STEP)
	is_true(orbit._goes != 0.0 and not orbit.was_turned, "a hand that rests on the mouse doesn't stop it")
	orbit.turn(-0.2)
	var there := orbit.yaw
	_stay(orbit, 2.0)
	is_equal(orbit.yaw, there, "one that turns it does")
	is_true(orbit.was_turned, "and it's known")
	orbit.forget_turns()
	orbit.glide_to(1.8)
	orbit.tilt(0.1)
	is_equal(orbit._goes, 0.0, "up and down as well")

func _finds_a_side(orbit: OrbitCamera, land: Land) -> void:
	# Somewhere with room all around, on a meadow
	var eyes := Vector3.INF
	var none: Array[Prop] = []
	for x in range(-60, 60, 3):
		for z in range(-60, 60, 3):
			var at := Vector3(x, land.floor_height(x, z) + 0.9, z)
			if land.terrain_height(x, z) < 0.3: continue
			var down := at + Vector3.DOWN * 0.9
			if range(60).all(func(i: int) -> bool: return ViewAside._has_room(orbit, at, i * TAU / 60, none) and ViewAside._sees(orbit.place_at(at, i * TAU / 60), down, none)):
				eyes = at
				break
		if eyes != Vector3.INF: break
	is_true(eyes != Vector3.INF, "there's a meadow")
	var fire := eyes + Vector3(0, -0.9, -0.9)
	orbit.yaw = 0.0
	is_near(ViewAside.found(orbit, eyes, fire, ViewAside.MOST, none), ViewAside.MOST, "goes aside from straight behind", 0.001)
	orbit.yaw = -0.2
	is_near(ViewAside.found(orbit, eyes, fire, ViewAside.MOST, none), -ViewAside.MOST, "to the side it's on", 0.001)
	for off: float in [1.0, -1.4, 3.0]:
		orbit.yaw = off
		is_equal(ViewAside.found(orbit, eyes, fire, ViewAside.MOST, none), null, "stays where it sees it already")
	# A pine where the camera would go
	orbit.yaw = 0.1
	var camera := orbit.place_at(eyes, ViewAside.MOST)
	var pine := land.place(&"pine", Point.new(camera.x, camera.z), 0.4)
	is_near(ViewAside.found(orbit, eyes, fire, ViewAside.MOST, [pine] as Array[Prop]), -ViewAside.MOST, "to the other one, away from a tree", 0.001)
	var other := orbit.place_at(eyes, -ViewAside.MOST)
	var second := land.place(&"pine", Point.new(other.x, other.z), 0.4)
	is_equal(ViewAside.found(orbit, eyes, fire, ViewAside.MOST, [pine, second] as Array[Prop]), null, "or not at all")
	# Nor into a tent, through its open side
	orbit.yaw = 0.0
	var tent := land.place(&"tent", Point.new(camera.x, camera.z), 2.4)
	is_near(ViewAside.found(orbit, eyes, fire, ViewAside.MOST, [tent] as Array[Prop]), -ViewAside.MOST, "and from a tent", 0.001)
	orbit.yaw = 0.1
	# One that is only in front of the bobber
	var spot := eyes + Vector3(0, -1, -4)
	var between := orbit.place_at(eyes, ViewAside.found(orbit, eyes, spot, ViewAside.MOST, none)).lerp(spot, 0.7)
	var third := land.place(&"pine", Point.new(between.x, between.z), 0.4)
	is_true(ViewAside.found(orbit, eyes, spot, ViewAside.MOST, [third] as Array[Prop]) < 0, "not to where a tree hides the bobber")
	# The bobber stays in a narrow picture
	var size := root.size
	root.size = Vector2i(390, 844)
	orbit.yaw = 0.0
	var narrow: Variant = ViewAside.found(orbit, eyes, eyes + Vector3(0, -1, -4), ViewAside.MOST, none)
	is_true(narrow == null or narrow < ViewAside.MOST / 2, "not as far on a phone: %s" % narrow)
	is_true(narrow == null or ViewAside._across(orbit, 4, narrow) <= ViewAside.IN_PICTURE, "still in the picture")
	root.size = size

# The stones around a fire aren't in the way of what is held over it, wherever someone stands
func _sees_over_the_stones(orbit: OrbitCamera, land: Land) -> void:
	var none: Array[Prop] = []
	var fire: Point = land.fires[0]
	for i in 24:
		var way := i * TAU / 24
		var x := fire.x + sin(way) * Player.COOK_AT
		var z := fire.z + cos(way) * Player.COOK_AT
		var height := land.floor_height(x, z)
		var eyes := Vector3(x, height, z) + EYES
		orbit.yaw = way
		if not ViewAside.ON_THE_WAY.all(func(part: float) -> bool: return ViewAside._has_room(orbit, eyes, way + ViewAside.MOST * part, none)): continue
		is_true(ViewAside.found(orbit, eyes, ViewAside.over_fire(fire, height), ViewAside.MOST, none) != null, "goes aside at a fire, from %d degrees" % (i * 15))
