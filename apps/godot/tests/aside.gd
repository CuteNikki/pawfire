extends "res://tests/checks.gd"
# The camera that goes aside while someone cooks or fishes: only once, softly, never against the player, and never into a tree

const STEP := 1.0 / 60
const EYES := Vector3(0, 0.9, 0)
# How far a picture that's 1280 wide and 720 high reaches to each side and up, a metre ahead, and how much of it may be covered
const WIDE := 0.829
const HIGH := 0.466
const MOSTLY_FREE := 0.15

func run() -> void:
	var land := Land.new(&"small", 7)
	Here.settle(land)
	var orbit := OrbitCamera.new()
	root.add_child(orbit)
	_glides(orbit)
	_leaves_it_to_the_player(orbit)
	_follows(orbit, _finds_a_side(orbit, land))
	_at_every_fire(orbit)
	_from_the_front(orbit)
	_from_docks(orbit)
	_where_they_begin(orbit)
	_with_the_fire(orbit)
	_past_what_is_wide(orbit)
	_past_a_friend(orbit)
	_over_a_rise(orbit)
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
	is_true(orbit._goes.x != 0.0 and not orbit.was_turned, "a hand that rests on the mouse doesn't stop it")
	orbit.turn(-0.2)
	var there := orbit.yaw
	_stay(orbit, 2.0)
	is_equal(orbit.yaw, there, "one that turns it does")
	is_true(orbit.was_turned, "and it's known")
	orbit.forget_turns()
	orbit.glide_to(1.8)
	orbit.tilt(0.1)
	is_equal(orbit._goes, Vector3.ZERO, "up and down as well")

# Returns where there's room all around
func _finds_a_side(orbit: OrbitCamera, land: Land) -> Vector3:
	# Somewhere with room all around, on a meadow
	var eyes := Vector3.INF
	var none: Array[Prop] = []
	for x in range(-60, 60, 3):
		for z in range(-60, 60, 3):
			var at := Vector3(x, land.floor_height(x, z) + 0.9, z)
			if land.terrain_height(x, z) < 0.3: continue
			var down := at + Vector3.DOWN * 0.9
			if range(60).all(func(i: int) -> bool: return ViewAside._has_room(orbit.place_at(at, i * TAU / 60), at, none, none) and ViewAside._sees(orbit.place_at(at, i * TAU / 60), down, none, none)):
				eyes = at
				break
		if eyes != Vector3.INF: break
	is_true(eyes != Vector3.INF, "there's a meadow")
	var fire := eyes + Vector3(0, -0.9, -0.9)
	orbit.yaw = 0.0
	is_near(_yaw_of(ViewAside.found(orbit, eyes, fire, ViewAside.MOST, none)), ViewAside.MOST, "goes aside from straight behind", 0.001)
	orbit.yaw = -0.2
	is_near(_yaw_of(ViewAside.found(orbit, eyes, fire, ViewAside.MOST, none)), -ViewAside.MOST, "to the side it's on", 0.001)
	for off: float in [1.0, -1.4, 3.0]:
		orbit.yaw = off
		is_equal(ViewAside.found(orbit, eyes, fire, ViewAside.MOST, none), null, "stays where it sees it already")
	# A pine where the camera would go
	orbit.yaw = 0.1
	var camera := orbit.place_at(eyes, ViewAside.MOST)
	var pine := land.place(&"pine", Point.new(camera.x, camera.z), 0.4)
	is_near(_yaw_of(ViewAside.found(orbit, eyes, fire, ViewAside.MOST, [pine] as Array[Prop])), -ViewAside.MOST, "to the other one, away from a tree", 0.001)
	var other := orbit.place_at(eyes, -ViewAside.MOST)
	var second := land.place(&"pine", Point.new(other.x, other.z), 0.4)
	var past: Variant = ViewAside.found(orbit, eyes, fire, ViewAside.MOST, [pine, second] as Array[Prop])
	is_true(past != null and absf(past.x) < ViewAside.MOST, "or not as far, between both: %s" % past)
	if past != null: for one in [pine, second]: is_true(not ViewAside._is_in(one, orbit.place_at(eyes, past.x, past.y, past.z)), "in neither of them")
	# Nor into a tent, also not through its open side, whichever way that is
	orbit.yaw = 0.0
	for i in 24:
		var tents: Array[Prop] = []
		for side: float in [-1.0, 1.0]:
			for angle: float in [0.35, 0.95]:
				var at := orbit.place_at(eyes, side * angle)
				tents.append(land.place(&"tent", Point.new(at.x, at.z), 1.0, i * TAU / 24))
		var to: Variant = ViewAside.found(orbit, eyes, fire, ViewAside.MOST, tents)
		if to != null: for one in tents: if ViewAside._is_in(one, orbit.place_at(eyes, to.x, to.y, to.z)): is_true(false, "in a tent that is turned by %d degrees" % (i * 15))
		is_true(ViewAside._is_in(tents[0], Vector3(tents[0].x, tents[0].y + 1.0, tents[0].z)), "that's in a tent")
		is_true(not ViewAside._has_room(Vector3(tents[0].x, tents[0].y + 1.0, tents[0].z), eyes, tents, none), "where there's no room for the camera")
	is_true(ViewAside._has_room(eyes + Vector3(0, 0.3, 0.4), eyes, [land.place(&"tent", Point.new(eyes.x, eyes.z), 1.0)] as Array[Prop], none), "but for those who are in it themselves")
	orbit.yaw = 0.1
	# One that is only in front of the bobber
	var spot := eyes + Vector3(0, -1, -4)
	var first: Vector3 = ViewAside.found(orbit, eyes, spot, ViewAside.MOST, none)
	var between := orbit.place_at(eyes, first.x).lerp(spot, 0.7)
	var third := land.place(&"pine", Point.new(between.x, between.z), 0.4)
	var clear: Variant = ViewAside.found(orbit, eyes, spot, ViewAside.MOST, [third] as Array[Prop])
	is_true(clear != null and clear.x < 0, "not to where a tree hides the bobber")
	# The bobber stays in a narrow picture
	var size := root.size
	root.size = Vector2i(390, 844)
	orbit.yaw = 0.0
	var narrow: Variant = ViewAside.found(orbit, eyes, eyes + Vector3(0, -1, -4), ViewAside.MOST, none)
	is_true(narrow != null and narrow.x < ViewAside.MOST / 2, "not as far on a phone: %s" % narrow)
	is_true(narrow != null and ViewAside._across(orbit, 4, narrow.x, narrow.z) <= ViewAside.IN_PICTURE, "still in the picture")
	root.size = size
	return eyes

static func _yaw_of(to: Variant) -> float: return to.x if to != null else INF

# At every fire of everyone's camp and from nearly everywhere, though there are trees and tents around: over the stones, and never
# into the ground or a tent
func _at_every_fire(orbit: OrbitCamera) -> void:
	Here.move_to(Land.HUB_SIZE, Land.HUB_SEED)
	var land := Here.land
	var none: Array[Prop] = []
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(390, 844)]:
		root.size = size
		for fire in land.fires:
			var goes := 0
			for i in 24:
				var way := i * TAU / 24
				var x := fire.x + sin(way) * AtFire.COOK_AT
				var z := fire.z + cos(way) * AtFire.COOK_AT
				var height := land.floor_height(x, z)
				var eyes := Vector3(x, height, z) + EYES
				orbit.yaw = way
				orbit.pitch = MenuView.PLAY_PITCH
				orbit.distance = MenuView.play_distance()
				var to: Variant = ViewAside.found(orbit, eyes, ViewAside.over_fire(fire, height), ViewAside.MOST, none)
				if to == null: continue
				goes += 1
				var at := orbit.place_at(eyes, to.x, to.y, to.z)
				var is_fine := at.y > land.terrain_height(at.x, at.z) + 0.1 and at.y > 0.1
				for prop in land.near(at.x, at.z):
					if not ViewAside._is_in(prop, at): continue
					is_fine = is_fine and Nature.TREES.has(prop.kind) and OutOfBranches.of_tree(prop).distance_to_go(at, at.direction_to(eyes)) <= 0.0
				if not is_fine: is_true(false, "the camera is in something at (%.0f, %.0f), from %d degrees" % [fire.x, fire.z, i * 15])
			is_equal(goes, 24, "%d wide, goes aside at the fire at (%.0f, %.0f) from every side" % [size.x, fire.x, fire.z])

# Someone who looks into the fire, on the page of their character
func _from_the_front(orbit: OrbitCamera) -> void:
	const FAR := 4.2
	var land := Here.land
	var none: Array[Prop] = []
	orbit.distance = FAR
	var hidden := 0
	for i in land.fires.size():
		Here.set_lit(i, true)
		var fire := land.fires[i]
		for turned in 24:
			for away: float in [AtFire.COOK_AT, 2.5]:
				var way := turned * TAU / 24
				var x := fire.x + sin(way) * away
				var z := fire.z + cos(way) * away
				var eyes := Vector3(x, land.floor_height(x, z), z) + EYES
				var front := way + PI
				hidden += int(ViewAside._is_behind_fire(orbit.place_at(eyes, front, MenuView.PITCH), eyes))
				var to := ViewAside.on_them(orbit, eyes, eyes, eyes - EYES, front, Vector2(front, MenuView.PITCH), none)
				var at := orbit.place_at(eyes, to.x, to.y)
				if ViewAside._is_behind_fire(at, eyes) or not ViewAside._has_room(at, eyes, none, ViewAside._gone_at(at, eyes)): is_true(false, "their face is hidden at the fire at (%.0f, %.0f), from %d degrees, %.1f m away" % [fire.x, fire.z, turned * 15, away])
				if absf(angle_difference(front, to.x)) > ViewAside.FRONT_MOST + 0.01: is_true(false, "and still seen from the front")
	is_true(hidden > 40, "the flames would be in front of %d of them" % hidden)
	var meadow := Vector3.INF
	for i in 400:
		var at := Vector3(fposmod(i * 7.3, 60.0) - 30.0, 0, fposmod(i * 4.1, 60.0) - 30.0)
		at.y = land.floor_height(at.x, at.z)
		if at.y > 0.2 and range(16).all(func(one: int) -> bool: return ViewAside._has_room(orbit.place_at(at + EYES, one * TAU / 16, MenuView.PITCH), at + EYES, none, none) and not ViewAside._is_behind_fire(orbit.place_at(at + EYES, one * TAU / 16, MenuView.PITCH), at + EYES)):
			meadow = at + EYES
			break
	is_true(meadow != Vector3.INF, "there's a meadow")
	is_equal(ViewAside.on_them(orbit, meadow, meadow, meadow - EYES, 1.0, Vector2(1.0, MenuView.PITCH), none), Vector2(1.0, MenuView.PITCH), "where it's right from the front, as ever")

# All around the fire of everyone's camp, where the server lets people begin, who look at it
func _where_they_begin(orbit: OrbitCamera) -> void:
	var land := Here.land
	var none: Array[Prop] = []
	var turned := 0
	var begins := 0
	var hidden := 0
	root.size = Vector2i(1280, 720)
	orbit.pitch = MenuView.PLAY_PITCH
	orbit.distance = MenuView.play_distance()
	for i in 72:
		for out: float in [5.0, 8.0, 11.1]:
			var way := i * TAU / 72
			var eyes := Vector3(sin(way) * out, land.floor_height(sin(way) * out, cos(way) * out), cos(way) * out) + EYES
			if land.is_blocked(eyes.x, eyes.z) or not ViewAside._has_room(eyes + Vector3(0, 0.3, 0.4), eyes, none, none): continue
			var yaw := ViewAside.on_arrival(orbit, eyes, way, none)
			turned += int(yaw != way)
			if not ViewAside._has_room(orbit.place_at(eyes, yaw), eyes, none, none): is_true(false, "something in the way for whoever begins at %s" % eyes)
			begins += 1
			hidden += int(_covered(orbit.place_at(eyes, yaw), eyes) > MOSTLY_FREE)
	is_true(turned > 0 and turned < 50, "straight from behind for nearly everyone, but for %d" % turned)
	is_true(hidden * 40 < begins, "a tent, a roof or the like covers much of the first picture for %d of %d" % [hidden, begins])
	var tent := Vector3(-8.7, land.floor_height(-8.7, 6.9), 6.9) + EYES
	var behind := atan2(tent.x, tent.z)
	is_true(ViewAside.on_arrival(orbit, tent, behind, none) != behind, "past the tent that was all over the first picture")

# Next to a shelter, its roof was over half of the picture, as none of a few thin lines went through it
func _past_what_is_wide(orbit: OrbitCamera) -> void:
	root.size = Vector2i(1280, 720)
	orbit.pitch = MenuView.PLAY_PITCH
	orbit.distance = MenuView.play_distance()
	for one: Array in [[1000, &"winter", Vector2(-4.26, -1.56)], [48514, &"christmas", Vector2(-4.69, 1.94)], [96028, &"easter", Vector2(2.31, 4.56)]]:
		var land := Land.new(&"small", one[0])
		Here.settle(land)
		var others := Extras.new(land).in_season(one[1])
		var eyes := Vector3(one[2].x, land.floor_height(one[2].x, one[2].y), one[2].y) + EYES
		var behind := atan2(eyes.x, eyes.z)
		var yaw := ViewAside.on_arrival(orbit, eyes, behind, others)
		var side := _covered(orbit.place_at(eyes, yaw), eyes, others, true)
		is_true(side < MOSTLY_FREE, "island %d: %.2f of one half of the first picture is covered, and from right behind %.2f" % [one[0], side, _covered(orbit.place_at(eyes, behind), eyes, others, true)])
		is_true(_is_seen(orbit, eyes, yaw, ViewAside.over_fire(land.fires[0], land.floor_height(0, 0))), "island %d: the fire is in it" % one[0])
	Here.move_to(Land.HUB_SIZE, Land.HUB_SEED)

# On every shape of screen: whoever would see the fire from straight behind does so, whatever else is covered then
func _with_the_fire(orbit: OrbitCamera) -> void:
	var none: Array[Prop] = []
	orbit.pitch = MenuView.PLAY_PITCH
	orbit.distance = MenuView.play_distance()
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390), Vector2i(820, 1180), Vector2i(390, 844)]:
		root.size = size
		var turned := 0
		var lost := 0
		for camp in 3:
			Here.settle(Land.new(&"small", camp + 1))
			var land := Here.land
			var fire := land.fires[0]
			var flames := ViewAside.over_fire(fire, land.floor_height(fire.x, fire.z))
			for i in 24:
				var way := i * TAU / 24
				var out := 4.0 + i % 5 * 2.0
				var x := fire.x + sin(way) * out
				var z := fire.z + cos(way) * out
				if land.is_blocked(x, z): continue
				var eyes := Vector3(x, land.floor_height(x, z), z) + EYES
				var straight := way
				for step in 19:
					var next := way + ceili(step / 2.0) * ViewAside.COMES_IN * (1 if step % 2 else -1)
					if not ViewAside._has_room(orbit.place_at(eyes, next), eyes, none, none): continue
					straight = next
					break
				var yaw := ViewAside.on_arrival(orbit, eyes, way, none)
				turned += int(yaw != straight)
				lost += int(_is_seen(orbit, eyes, straight, flames) and not _is_seen(orbit, eyes, yaw, flames))
		is_true(turned > 0, "%s: turned for %d" % [size, turned])
		is_equal(lost, 0, "%s: nobody loses the fire for that" % size)
	Here.move_to(Land.HUB_SIZE, Land.HUB_SEED)

func _is_seen(orbit: OrbitCamera, eyes: Vector3, yaw: float, spot: Vector3) -> bool:
	var at := orbit.place_at(eyes, yaw)
	orbit.camera.look_at_from_position(at, eyes)
	var none: Array[Prop] = []
	return orbit.camera.is_position_in_frustum(spot) and ViewAside._sees(at, spot, none, none)

# The share of the picture with something else in front of it than the ground, up to about where the player is, or of its worse half
func _covered(at: Vector3, eyes: Vector3, others: Array[Prop] = [], of_half := false) -> float:
	var ahead := at.direction_to(eyes)
	var right := ahead.cross(Vector3.UP).normalized() * WIDE
	var up := right.cross(ahead) / WIDE * HIGH
	var none: Array[Prop] = []
	var hits := 0
	var left := 0
	for x in range(-9, 10): for y in range(-9, 6):
		var to := at + (ahead + right * x / 10.0 + up * y / 10.0) * MenuView.play_distance() * 0.85
		var before := at
		for step in range(1, 17):
			var spot := at.lerp(to, step / 16.0)
			if spot.y < Here.land.terrain_height(spot.x, spot.z) + 0.05: break
			if SnowballLanding.is_in_the_way(Here.land, before, spot, others, none):
				hits += 1
				left += int(x < 0)
				break
			before = spot
	return maxi(left, hits - left) / 142.5 if of_half else hits / 285.0

# From all over every dock: whatever the bobber is thrown past, no post is in front of it then
func _from_docks(orbit: OrbitCamera) -> void:
	var land := Here.land
	var none: Array[Prop] = []
	root.size = Vector2i(1280, 720)
	var goes := 0
	var hidden := 0
	for deck in land.decks:
		if deck.kind != &"dock": continue
		for along: float in [2.5, 4.0, 5.5, 7.0, 8.5, deck.length - 0.6]:
			for across: float in [-1.2, 0.0, 1.2]:
				for off: float in [-PI / 2, -1.1, -0.7, -0.3, 0.0, 0.3, 0.7, 1.1, PI / 2]:
					var at := deck.beside(deck.rotation, along, across)
					var eyes := Vector3(at.x, deck.top, at.z) + EYES
					var way := deck.rotation + off
					var spot := Vector3(at.x + sin(way) * 5.0, 0.0, at.z + cos(way) * 5.0)
					orbit.yaw = way + PI
					orbit.pitch = MenuView.PLAY_PITCH
					orbit.distance = MenuView.play_distance()
					var to: Variant = ViewAside.found(orbit, eyes, spot, ViewAside.MOST, none)
					if to == null: continue
					goes += 1
					var from := orbit.place_at(eyes, to.x, to.y, to.z)
					# Finely, along the whole way
					for post in ViewAside._posts_around(eyes):
						for i in 200:
							var there := from.lerp(spot, i / 200.0)
							if there.y < post.y and Vector2(there.x - post.x, there.z - post.z).length() < Deck.POSTS.radius:
								hidden += 1
								break
	is_true(goes > 100, "goes aside on docks: %d times" % goes)
	is_equal(hidden, 0, "no post is in front of the bobber")

# Roasting next to each other: to the other side, or over their head
func _past_a_friend(orbit: OrbitCamera) -> void:
	var none: Array[Prop] = []
	for fire: Point in Here.land.fires.slice(0, 2):
		for i in 12:
			var way := i * TAU / 12
			var x := fire.x + sin(way) * AtFire.COOK_AT
			var z := fire.z + cos(way) * AtFire.COOK_AT
			var eyes := Vector3(x, Here.land.floor_height(x, z), z) + EYES
			for side: float in [-0.6, 0.6]:
				var head := Vector3(fire.x + sin(way + side) * AtFire.COOK_AT, eyes.y, fire.z + cos(way + side) * AtFire.COOK_AT)
				orbit.yaw = way
				orbit.pitch = MenuView.PLAY_PITCH
				orbit.distance = MenuView.play_distance()
				var spot := ViewAside.over_fire(fire, eyes.y - EYES.y)
				var to: Variant = ViewAside.found(orbit, eyes, spot, ViewAside.MOST, none, true, PackedVector3Array([head]))
				is_true(to != null, "goes aside with a friend there, too")
				if to == null: continue
				var from := orbit.place_at(eyes, to.x, to.y, to.z)
				if Geometry3D.get_closest_point_to_segment(head, from, spot).distance_to(head) < 0.4: is_true(false, "a friend's head is in front of the fire, from %d degrees" % (i * 30))

# Once, and not again close to where the player turned it themselves. How high up and how far away it was comes back.
func _follows(orbit: OrbitCamera, eyes: Vector3) -> void:
	root.size = Vector2i(1280, 720)
	var aside := ViewAside.new()
	var none: Array[Prop] = []
	var go := func(doing: StringName, at: Vector3, seconds: float) -> void:
		for i in roundi(seconds / STEP):
			aside.follow(orbit, doing, at, func() -> Vector3: return at + Vector3(0, -0.4, -1.5), func() -> Array[Prop]: return none, func() -> PackedVector3Array: return PackedVector3Array())
			orbit.follow(at, STEP)
	orbit.yaw = 0.0
	orbit.pitch = MenuView.PLAY_PITCH
	orbit.distance = MenuView.play_distance()
	go.call(&"roast", eyes, 2.5)
	is_true(absf(orbit.yaw) > 0.5, "aside while they roast")
	go.call(&"", eyes, 1.0)
	orbit.yaw = 0.0
	go.call(&"roast", eyes, 0.5)
	orbit.turn(0.3)
	var there := orbit.yaw
	go.call(&"roast", eyes, 2.0)
	is_equal(orbit.yaw, there, "stays where the player turns it")
	go.call(&"", eyes, 1.0)
	orbit.yaw = 0.0
	go.call(&"roast", eyes + Vector3(1, 0, 0), 2.0)
	is_equal(orbit.yaw, 0.0, "and isn't turned again right there")
	go.call(&"", eyes, 1.0)
	orbit.is_steady = true
	aside._kept_at = Vector3.INF
	go.call(&"roast", eyes, 2.0)
	is_equal(orbit.yaw, 0.0, "nor for those who want less motion")
	orbit.is_steady = false
	go.call(&"", eyes, 1.0)
	# Somewhere it has to come closer for it
	for zooms: bool in [false, true]:
		orbit.distance = MenuView.play_distance()
		orbit.pitch = MenuView.PLAY_PITCH
		orbit.yaw = 0.0
		go.call(&"roast", eyes, 0.1)
		orbit.glide_to(0.8, 0.6, 3.0)
		aside._before = Vector2(MenuView.PLAY_PITCH, MenuView.play_distance())
		go.call(&"roast", eyes, 2.0)
		is_near(orbit.distance, 3.0, "closer", 0.001)
		if zooms: orbit.zoom(0.9)
		var was := orbit.distance
		go.call(&"", eyes, 2.0)
		is_near(orbit.distance, was if zooms else MenuView.play_distance(), "as far away as the player had it", 0.001)
		is_near(orbit.pitch, MenuView.PLAY_PITCH, "and as high up", 0.001)
		is_near(orbit.yaw, 0.8, "but still from that side", 0.001)

# Whoever turns around somewhere on the island, near and far, is never behind the ground, and the camera goes up for that softly
func _over_a_rise(orbit: OrbitCamera) -> void:
	var land := Here.land
	var random := RandomNumberGenerator.new()
	random.seed = 3
	var hidden := 0
	var rises := 0
	var fastest := 0.0
	orbit.pitch = 0.05
	for i in 150:
		var at := Vector3(random.randf_range(-45, 45), 0, random.randf_range(-45, 45))
		at.y = land.terrain_height(at.x, at.z)
		if at.y < 0: continue
		orbit.distance = OrbitCamera.FURTHEST if i % 2 else MenuView.play_distance()
		orbit.yaw = 0.0
		orbit.snap(at + EYES)
		orbit.follow(at + EYES, STEP)
		var before := orbit.camera.position
		for turn in 120:
			orbit.yaw += TAU / 120
			orbit.snap(at + EYES)
			orbit.follow(at + EYES, STEP)
			var from := orbit.camera.position
			fastest = maxf(fastest, absf(from.y - before.y) / before.distance_to(from))
			before = from
			rises += int(from.y > orbit.place_at(at + EYES, orbit.yaw).y + 0.01)
			for part: float in [0.4, 0.5, 0.6, 0.7, 0.8, 0.9]:
				var past := (at + EYES).lerp(from, part)
				if land.terrain_height(past.x, past.z) > past.y:
					hidden += 1
					break
	is_equal(hidden, 0, "nobody is behind a rise in the ground")
	is_true(rises > 0 and fastest < 1.5, "the camera goes up for %d, no steeper than %.2f" % [rises, fastest])
