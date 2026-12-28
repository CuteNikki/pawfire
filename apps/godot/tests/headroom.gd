extends "res://tests/resting_spots.gd"
# Whoever crouches or crawls gets along everything there is on an island, turns to any way and stands up again without their head in anything:
# with all their corners against the triangles that are drawn, as in resting_spots.gd. Those who stand touch things here and there too, which
# is what's compared.

const LOWS: Array[StringName] = [&"idle", &"sneak", &"crawl"]
const FAST: Array[float] = [Movement.WALK_SPEED, 1.4, 0.8]
# How long each of them goes on in a direction before they turn, in frames, and how often they do. They're looked at every so many frames
const GOES := 40
const ROUNDS := 4
const LOOKS := 10
const TURNS_BY := 2.2
# As the player does it
const TURNS_FAST := 14.0
const GOES_BACK := 2.5
# How much more often than theirs a head that's low can be in something, and how often there may be no room to stand up
const MORE_OFTEN := 1.25
const RARELY := 0.01
# Branches give way
const SOFT: Array[String] = ["pine"]

var looked := {}
var touches := {}
var is_in := {}
var stands := 0
var stays_there := 0
var nowhere := 0
var stuck := 0
var steps := PackedFloat32Array()

func run() -> void:
	tells = "--tell" in OS.get_cmdline_user_args()
	var only := ""
	for one in OS.get_cmdline_user_args(): if one.begins_with("--island="): only = one.get_slice("=", 1)
	for who in PEOPLE: _pose(who[0], who[1])
	for island: String in ([only] if only else ISLANDS): await _on(island)
	steps.sort()
	print("  looked at %s, in something: %s" % [looked, touches])
	if tells: print("  ", is_in)
	print("  stands up %d times, right there %d, nowhere %d, and couldn't go on %d times" % [stands, stays_there, nowhere, stuck])
	print("  a step takes %.3f ms in the middle and %.3f ms for 99 of 100" % [steps[steps.size() / 2], steps[steps.size() * 99 / 100]])
	for low in LOWS:
		var share: float = float(touches.get(low, 0)) / looked[low]
		var usual: float = float(touches[&"idle"]) / looked[&"idle"]
		is_true(share < usual * MORE_OFTEN, "who does %s has their head in something in %.2f%% of all places, and in %.2f%% while they stand" % [low, share * 100, usual * 100])
	is_true(nowhere < stands * RARELY, "there's room to stand up again: %d of %d" % [nowhere, stands])
	for animal: Animal in animals.values(): animal.free()

func _kinds() -> Array[StringName]: return LOWS + ([&""] as Array[StringName])

func _try(where: String, x: float, z: float, from: float, n: int) -> void:
	var start := Body.new()
	start.x = x
	start.z = z
	start.y = Surfaces.ground_at(land, x, z, from if from != INF else 9.0, 0.0) if from != 0.0 else land.floor_height(x, z)
	start.grounded = true
	if start.y < 0.0 or not Movement.is_reachable(land, x, start.y, z) or not Movement.has_room(land, start, []): return
	if land.in_spring(x, start.y, z) > 0.0: return
	for k in LOWS.size():
		var who := PEOPLE[(n + k) % PEOPLE.size()]
		var body := Body.new()
		body.x = x
		body.y = start.y
		body.z = z
		body.grounded = true
		var yaw := n * 7 * TAU / 16
		if not Headroom.has_room(land, [], body, yaw, k): continue
		_go_around("%s, %s %s: %s" % [where, who[0], who[1], LOWS[k]], body, yaw, "%s %s" % [who[0], who[1]], k, n)

func _go_around(of: String, body: Body, yaw: float, name: String, k: int, n: int) -> void:
	var chance := PawRandom.new(n * 2 + k)
	var intent := Intent.new()
	for around in ROUNDS:
		var way := yaw + (chance.next() - 0.5) * 2.0 * TURNS_BY
		intent.x = sin(way) * FAST[k] / Movement.WALK_SPEED
		intent.z = cos(way) * FAST[k] / Movement.WALK_SPEED
		for i in GOES:
			var was := body.place()
			var faced := yaw
			Movement.step(land, body, intent, FRAME)
			yaw += angle_difference(yaw, way) * (1.0 - exp(-TURNS_FAST * FRAME))
			if not body.grounded or body.y < 0.0: return
			var before := Time.get_ticks_usec()
			if k and not Headroom.make_room(land, [], body, yaw, k, Headroom.AHEAD[k], GOES_BACK * FRAME):
				body.x = was.x
				body.z = was.z
				yaw = faced
				stuck += 1
			steps.append((Time.get_ticks_usec() - before) / 1000.0)
			if i % LOOKS == LOOKS - 1: _look(of, body, yaw, posed["%s %s" % [name, LOWS[k]]])
		if not k: continue
		stands += 1
		var place := RestingSpots.new(land, [], body, yaw, animals[name]).find(&"rise")
		if not place:
			nowhere += 1
			if tells: print("  %s: no room to stand up at %s" % [of, body.place()])
		elif place.x == body.x and place.z == body.z: stays_there += 1

func _look(of: String, there: Body, yaw: float, shape: Posed) -> void:
	Surfaces.ground_at(land, there.x, there.z, there.y, Movement.PROP_STEP)
	var climb := Avatar.climb_at(land, there.place())
	var at := Transform3D(Basis(Quaternion(Vector3.UP, Vector3(-climb.x, 1.0, -climb.y).normalized())) * Basis(Vector3.UP, yaw), there.place())
	var middle := at * shape.middles[0]
	var does := StringName(of.get_slice(": ", 1))
	looked[does] = looked.get(does, 0) + 1
	for corner in shape.parts[0]:
		var end := at * corner
		var far := middle.distance_to(end)
		var short := middle.lerp(end, maxf(0.0, 1.0 - (GIVES if far < HEAD else BENDS) / far))
		var hit := world.through(middle, short)
		if not hit or hit in GIVES_WAY or hit in SOFT: continue
		var kind := "%s %s" % [does, hit]
		touches[does] = touches.get(does, 0) + 1
		is_in[kind] = is_in.get(kind, 0) + 1
		if tells: print("  %s: its head is in %s at %s" % [of, hit, there.place()])
		return
