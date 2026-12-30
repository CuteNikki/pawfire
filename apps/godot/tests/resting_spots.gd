extends "res://tests/checks.gd"
# Whoever lies down or sits has something below all of them, and nothing and nobody goes through them, in every way to do that: with all
# their corners in each pose against the triangles that are drawn (solid_world.gd), on many places of islands of every size.
#   -- --island=huge:153   only that one, or none     --tell   says which kinds of things it was

const SolidWorld := preload("res://tests/solid_world.gd")
const ISLANDS: Array[String] = ["huge:153", "small:7", "medium:9", "large:33"]
# How often each kind of thing is tried, and how many places and ways around each
const EACH := 5
const PLACES := 6
# So many ways to turn to
const WAYS := 6
# Next to others tails are looked at in so many moments of their swing, so far apart, in seconds
const MOMENTS := 5
const MOMENT := 0.77
# How long someone walks against something, in seconds, how far it may be in their head without being told, in metres, and how many of
# those who had it in there still may
const WALKS := 1.5
const STILL_IN := 0.1
const STAYS_IN := 0.45
const KINDS: Array[StringName] = [&"sleep", &"lie", &"lieLeft", &"lieBack", &"lieRight", &"sit"]
const ON: Array[StringName] = [&"log", &"shelter", &"oldTree", &"rock", &"tent", &"wreck"]
const BESIDE: Array[StringName] = [&"log", &"shelter", &"oldTree", &"rock", &"tent", &"wreck", &"table", &"pine", &"oak", &"birch", &"stone", &"sign", &"rack", &"post", &"rail", &"campfire", &"lighthouse"]
# Who lies there, as all heads have the same shape, but ears and hats don't
const PEOPLE: Array[Array] = [["cat", "none"], ["bunny", "none"], ["deer", "none"], ["bear", "witch"], ["axolotl", "mushroom"], ["monkey", "none"]]
const FRAME := 1.0 / 60
# How long it takes to lie there, in seconds
const LIES := 1.6
# How far something can get into them, or into their ears and the brim of a hat, and how far what they lie on can be below them, in metres: the round top of a log falls away
const GIVES := 0.07
const BENDS := 0.17
const HANGS := 0.2
# Everything is looked at in cells, so once in a while something gets a little further into a head than that: so far, and so often at most
const GRAZES := 0.12
const MOST_GRAZES := 0.0005
const BESIDE_GAPS: Array[Vector3] = [Vector3.ZERO, Vector3(0.06, 0, 0), Vector3(0, 0, 0.06), Vector3(-0.06, 0, 0), Vector3(0, 0, -0.06)]
# How closely together the corners are that are looked at, in metres
const GRID := 0.09
# Those that hardly are there, or give way
const KNOBBLY: Array[String] = ["log", "tent", "shelter"]
const KNOT := 0.12
const HEAD := 0.38
const GIVES_WAY: Array[String] = ["bush", "berry", "fern", "reeds", "egg", "", "flames"]
# How much work it may be to find a place, and how much of that may be done at once, which is the least that's done in a frame, as
# `RestingSpots.worked` counts it: a thousand are about 0.3 ms on a computer
const USUAL_WORK := 2000
const OFTEN_WORK := 20000
const MOST_WORK := 60000
const MOST_AT_ONCE := 2500

# Someone in one pose, seen from their feet: the corners of each part around its middle
class Posed:
	var parts: Array[PackedVector3Array] = []
	var middles: Array[Vector3] = []
	var mesh := ArrayMesh.new()
	var on: Array[Vector3] = []

var world: SolidWorld
var land: Land
var posed: Dictionary[String, Posed] = {}
var animals: Dictionary[String, Animal] = {}
var found := {}
var work: Array[int] = []
var most_at_once := 0
var tells := false
var _moment := 0
# How often someone who found a place was looked at again there, and how often there was no room any more
var stays := 0
var looks := 0
var grazes := 0
var moves := 0

func run() -> void:
	tells = "--tell" in OS.get_cmdline_user_args()
	var only := ""
	for one in OS.get_cmdline_user_args(): if one.begins_with("--island="): only = one.get_slice("=", 1)
	for who in PEOPLE: for moment in MOMENTS: _pose(who[0], who[1], moment)
	for island: String in ([only] if only else ISLANDS): if island != "none": await _on(island)
	work.sort()
	if work:
		print("  finding a place is %d in the middle, %d for 99 of 100, %d at most, and at most %d at once" % [work[work.size() / 2], work[work.size() * 99 / 100], work[-1], most_at_once])
		is_true(work[work.size() / 2] < USUAL_WORK and work[work.size() * 99 / 100] < OFTEN_WORK and work[-1] < MOST_WORK, "it doesn't take much to find a place")
		is_true(most_at_once < MOST_AT_ONCE, "nor much at once, in one frame")
	await _next_to_others()
	is_true(grazes <= looks * MOST_GRAZES, "hardly anything grazes a head: %d of %d" % [grazes, looks])
	is_true(moves < stays * 0.005, "whoever has found a place has room there: %d of %d haven't" % [moves, stays])
	for animal: Animal in animals.values(): animal.free()

# What people are posed in
func _kinds() -> Array[StringName]: return KINDS + ([&""] as Array[StringName])

func _pose(species: String, hat: String, moment := 0) -> void:
	for kind in _kinds():
		var one := EveryWay.new({ species = species, hat = hat })
		one.animal._time += moment * MOMENT
		if kind: one.does(kind, 0)
		for i in ceili(LIES / FRAME) * 2: one.animal.update(one.state, FRAME)
		var shape := Posed.new()
		var head := one.animal.head_place().origin
		shape.middles.assign([head, (one.animal.chest_place().origin + one.animal.hips_place().origin) / 2.0])
		shape.middles.append(shape.middles[1])
		for i in 3: shape.parts.append(PackedVector3Array())
		var had := {}
		var corners := _corners(one.animal)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(corners.map(func(corner: Array) -> Vector3: return corner[0]))
		arrays[Mesh.ARRAY_INDEX] = CharacterShapes.take(CharacterShapes.key_of(one.animal.look, 0), true).surface_get_arrays(0)[Mesh.ARRAY_INDEX]
		shape.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		for corner: Array in corners:
			var part := 0 if corner[1] == Bones.HEAD or corner[1] >= Bones.EARS else (2 if corner[1] >= Bones.TAIL and corner[1] < Bones.TAIL + Tail.PARTS else 1)
			var cell := [part, Vector3i((corner[0] / GRID).round())]
			# Ears that lie below them are in the ground
			if cell in had or corner[0].y < 0.02: continue
			had[cell] = true
			shape.parts[part].append(corner[0])
		shape.on.assign([Vector3.ZERO, Vector3(head.x, 0, head.z)] if Animal.is_lying(kind) else [Vector3(0, 0, -0.05)])
		posed["%s %s %s%s" % [species, hat, kind, moment if moment else ""]] = shape
		one.animal.free()
	if moment: return
	var animal := Animal.new(Looks.random_look(PawRandom.new(4).next).merged({ species = species, hat = hat, clothes = "none", neck = "none", back = "none", face = "none", glasses = "none" }, true))
	root.add_child(animal)
	animals["%s %s" % [species, hat]] = animal

# Where all of someone is, and which bone each corner hangs on the most
func _corners(animal: Animal) -> Array:
	var arrays := CharacterShapes.take(CharacterShapes.key_of(animal.look, 0), true).surface_get_arrays(0)
	var bones: Array[Transform3D] = []
	for bind in animal.figure.skin.get_bind_count(): bones.append(animal.figure.skeleton.get_bone_global_pose(animal.figure.skin.get_bind_bone(bind)) * animal.figure.skin.get_bind_pose(bind))
	var places: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var corners := []
	for i in places.size():
		var at := Vector3.ZERO
		var most := 0.0
		var bone := 0
		for k in 4:
			var weight := weights[i * 4 + k]
			if not weight: continue
			at += bones[joints[i * 4 + k]] * places[i] * weight
			if weight <= most: continue
			most = weight
			bone = animal.figure.skin.get_bind_bone(joints[i * 4 + k])
		corners.append([at, bone])
	return corners

func _on(island: String) -> void:
	land = Land.new(StringName(island.get_slice(":", 0)), int(island.get_slice(":", 1)))
	Here.settle(land)
	var nature := Nature.new()
	var made := Things.new()
	for node: Node in [nature, made]: root.add_child(node)
	await nature.make(land, INF)
	await made.make(land, Here.extras, Lamps.new(), INF)
	world = SolidWorld.new()
	for node in nature.get_children(): if node is Crowd: world.add_crowd(node)
	world.add_things(made)
	world.add_games(land)
	for i in 2: await physics_frame
	var tried := {}
	for prop in land.props:
		tried[prop.kind] = tried.get(prop.kind, 0) + 1
		if prop.kind == &"shelter" or prop.kind == &"rock":
			var of := "%s %d" % [prop.kind, prop.shape]
			tried[of] = tried.get(of, 0) + 1
			if tried[of] > 2: continue
		elif tried[prop.kind] > EACH: continue
		for i in PLACES * 2:
			var random := PawRandom.new(hash([island, prop.kind, tried[prop.kind], i]))
			var on: bool = i % 2 and prop.kind in ON
			var far := random.next() * Surfaces.reach_of(prop) * 0.9 if on else Surfaces.reach_of(prop) + random.next() * 0.9
			var way := random.next() * TAU
			_try("%s %s %d" % [island, prop.kind, tried[prop.kind]], prop.x + sin(way) * far, prop.z + cos(way) * far, prop.y + (3.6 if on and i % 4 == 1 else 0.6), i)
	for deck in land.decks: for i in PLACES * 6:
		var random := PawRandom.new(hash([island, deck.x, i]))
		var along := random.next() * deck.length
		var across := (random.next() * 2.0 - 1.0) * deck.half
		_try("%s %s" % [island, deck.kind], deck.x + along * deck.ahead + across * deck.aside, deck.z + along * deck.aside - across * deck.ahead, INF, i)
	_against_things(island)
	# On the beach and on slopes
	for i in PLACES * 12:
		var random := PawRandom.new(hash([island, i]))
		_try(island + " anywhere", (random.next() - 0.5) * land.half * 1.6, (random.next() - 0.5) * land.half * 1.6, 0.0, i)
	for name in found:
		if tells: print("  ", name, ": ", found[name])
	for node: Node in [made, nature]: node.queue_free()
	world.free_all()
	await process_frame

# Stands someone there, if anybody could, and has them lie down and sit in every way, facing all around
func _try(where: String, x: float, z: float, from: float, n: int) -> void:
	var body := Body.new()
	body.x = x
	body.z = z
	body.y = Surfaces.ground_at(land, x, z, from if from != INF else 9.0, 0.0) if from != 0.0 else land.floor_height(x, z)
	body.grounded = true
	if body.y < 0.0 or not Movement.is_reachable(land, x, body.y, z) or not Movement.has_room(land, body, []): return
	if land.in_spring(x, body.y, z) > 0.0: return
	for k in KINDS.size():
		var who := PEOPLE[(n + k) % PEOPLE.size()]
		var name := "%s %s" % [who[0], who[1]]
		var yaw := (n * 7 + k * 3) * TAU / 16
		var place := _find(body, yaw, animals[name], KINDS[k])
		var of := "%s, %s: %s" % [where, name, KINDS[k]]
		found["places"] = found.get("places", 0) + 1
		if not place:
			_count("nowhere %s %s" % [where.get_slice(" ", 1), KINDS[k]])
			continue
		var moved := Exact.hypot(place.x - x, place.z - z)
		is_true(moved < 0.8, "%s: %.2f m away" % [of, moved])
		# As they walk there
		var there := Body.new()
		there.x = place.x
		there.z = place.z
		there.y = Surfaces.ground_at(land, place.x, place.z, body.y, Movement.PROP_STEP)
		is_true(absf(there.y - body.y) < 0.45 and Movement.is_reachable(land, there.x, there.y, there.z), "%s: %.2f m higher up, where nobody gets" % [of, there.y - body.y])
		_look(of, there, place.yaw, posed["%s %s" % [name, KINDS[k]]])
		if k % 3 == n % 3: _turn(of, there, place.yaw, name, KINDS[k], [], k)

# The place as the game finds it, bit by bit. How much work that was is what counts, as time depends on what else this computer does.
func _find(body: Body, yaw: float, animal: Animal, kind: StringName) -> Dictionary:
	var spots := RestingSpots.new(land, [], body, yaw, animal)
	spots.look_for(kind)
	var before := 0
	while true:
		var is_done := spots.go_on(0)
		most_at_once = maxi(most_at_once, spots.worked - before)
		before = spots.worked
		if is_done: break
	work.append(spots.worked)
	return spots.found

# Walks against everything as far as anyone gets, and steps aside from there: hardly any head, ear or hat is in it any more. A few can't
# help it, such as those who walked in below the boards of a sign.
func _against_things(island: String) -> void:
	var tried := {}
	var heads := 0
	var before := 0
	var after := 0
	var none: Array[Prop] = []
	for prop in land.props:
		tried[prop.kind] = tried.get(prop.kind, 0) + 1
		if tried[prop.kind] > EACH: continue
		for i in WAYS:
			var way := (i + 0.2) * TAU / WAYS
			var far := Surfaces.reach_of(prop) + 1.2
			var body := _body_at(prop.x + sin(way) * far, prop.z + cos(way) * far)
			if body.y < 0 or not Movement.is_reachable(land, body.x, body.y, body.z): continue
			var intent := Intent.new()
			intent.x = -sin(way)
			intent.z = -cos(way)
			for k in ceili(WALKS / FRAME): Movement.step(land, body, intent, FRAME, none)
			for who in PEOPLE:
				var name := "%s %s" % [who[0], who[1]]
				var place := RestingSpots.new(land, none, body, way + PI, animals[name]).find(RestingSpots.ASIDE_FROM)
				heads += 1
				before += int(_is_in_head(name, body.place(), way + PI))
				if not place: place = { x = body.x, z = body.z, yaw = way + PI }
				is_equal(place.yaw, way + PI, "nobody turns to step aside")
				var at := Vector3(place.x, Surfaces.ground_at(land, place.x, place.z, body.y, Movement.PROP_STEP), place.z)
				is_true(Movement.is_reachable(land, at.x, at.y, at.z) or not Movement.is_reachable(land, body.x, body.y, body.z), "%s: steps aside to where nobody gets" % prop.kind)
				after += int(_is_in_head(name, at, way + PI))
				if tells and _is_in_head(name, at, way + PI): _count("still in at %s, %s" % [prop.kind, "nowhere" if at == body.place() else "moved"])
	if tells: print("  %s: %d of %d heads were in things, and %d are after a step aside" % [island, before, heads, after])
	is_true(after < before * STAYS_IN, "%s: %d heads of %d are still in things" % [island, after, before])

func _is_in_head(name: String, at: Vector3, yaw: float) -> bool:
	var stands := Transform3D(Basis(Vector3.UP, yaw), at)
	var shape := posed[name + " "]
	var middle := stands * shape.middles[0]
	for corner in shape.parts[0]:
		var end := stands * corner
		var hit := world.through(middle, middle.lerp(end, maxf(0.0, 1.0 - STILL_IN / middle.distance_to(end))))
		if hit and hit not in GIVES_WAY: return true
	return false

# Whoever is there turns to other ways, but only as far as there's room
func _turn(of: String, there: Body, yaw: float, name: String, kind: StringName, others: Array[Animal], n: int) -> void:
	there.grounded = true
	var spots := RestingSpots.new(land, [], there, yaw, animals[name], others)
	stays += 1
	var fits := spots.fits(kind)
	moves += int(not fits)
	spots.look_right_here(kind)
	spots.go_on()
	is_equal(not spots.found.is_empty(), fits, "%s: rolls over where there's room, and only there" % of)
	for i in WAYS:
		var way := yaw + (i + 0.5 + n * 0.1) * TAU / WAYS
		var to := spots.turn_to(kind, way)
		is_true(absf(angle_difference(way, to)) <= absf(angle_difference(way, yaw)) + 0.001, "%s: never turns the other way" % of)
		if to != way: found["turns less"] = found.get("turns less", 0) + 1
		if to != yaw: _look("%s, turned by %.1f" % [of, to - yaw], there, to, posed["%s %s" % [name, kind]])

# Beds are soft, and a log that someone lies on has a knot here and there
func _is_on(kind: String, there: Body, spot: Vector3) -> bool: return Surfaces.under != null and Surfaces.under.kind == kind and spot.y < there.y + KNOT

func _count(what: String) -> void: found[what] = found.get(what, 0) + 1

func _look(of: String, there: Body, yaw: float, shape: Posed) -> void:
	Surfaces.ground_at(land, there.x, there.z, there.y, Movement.PROP_STEP)
	var climb := Avatar.climb_at(land, there.place())
	var at := Transform3D(Basis(Quaternion(Vector3.UP, Vector3(-climb.x, 1.0, -climb.y).normalized())) * Basis(Vector3.UP, yaw), there.place())
	var sits := shape.on.size() == 1
	for part in shape.parts.size():
		var middle := at * shape.middles[part]
		var into := ""
		var deep := 0.0
		for corner in shape.parts[part]:
			var end := at * corner
			var far := middle.distance_to(end)
			var short := middle.lerp(end, maxf(0.0, 1.0 - (GIVES if far < HEAD else BENDS) / far))
			var hit := world.through(middle, short)
			if hit in GIVES_WAY or (hit in KNOBBLY and _is_on(hit, there, at * corner)): continue
			# Ears and hats may touch a branch where they sit
			if part == 2 and hit != "someone": continue
			if hit == "pine" and sits and far > HEAD: continue
			into = hit
			deep = maxf(deep, end.distance_to(world.last_hit))
		looks += 1
		if into and part == 0 and deep < GRAZES:
			grazes += 1
			into = ""
		if into: _count("in %s" % into)
		is_true(not into, "%s: %s has its %s in it, at %s" % [of, into, ["head", "body", "tail"][part], there.place()])
	for spot in shape.on:
		var from := at * (spot + Vector3.UP * 0.3)
		var to := at * (spot + Vector3.DOWN * HANGS)
		# There are gaps between planks
		var holds := maxf(land.floor_height(to.x, to.z, from.y), land.terrain_height(to.x, to.z)) > to.y
		for beside in BESIDE_GAPS: holds = holds or world.through(from + beside, to + beside) != ""
		if not holds: _count("in the air")
		is_true(holds, "%s: hangs in the air at %s" % [of, spot.snappedf(0.01)])

# --- Next to others

const ROOM := 3.5
# How close together people sit in a row, and how far from the middle of a fire, in metres
const ROW := 0.95
const FROM_FIRE := 1.6
# So many pairs are looked at, this far apart at most
const PAIRS := 1500
const FAR := 1.6
const LOGS := 4
# So many times someone is this close at most to someone who lies there, in metres
const GIVING_WAY := 60
const SAME_PLACE := 0.8

# What stands around on that island, for those who need it
var _things: Things

func _open_spot() -> Vector2:
	for far in range(5, 60): for i in 32:
		var spot := Vector2.from_angle(i * TAU / 32) * far
		if land.terrain_height(spot.x, spot.y) < 0.4: continue
		if land.props.all(func(prop: Prop) -> bool: return Vector2(prop.x, prop.z).distance_to(spot) > prop.radius + ROOM): return spot
	return Vector2.ZERO

# Someone in another moment than the last one
func _posed_now(name: String, kind: StringName) -> Posed:
	_moment = (_moment + 1) % MOMENTS
	return posed["%s %s%s" % [name, kind, _moment if _moment else ""]]

func _body_at(x: float, z: float, y := INF) -> Body:
	var body := Body.new()
	body.x = x
	body.z = z
	body.y = land.floor_height(x, z) if y == INF else y
	body.grounded = true
	return body

# Someone who is there already: as the game knows them, and all of their triangles
func _someone(who: Array, kind: StringName, body: Body, yaw: float) -> Animal:
	var animal := Animal.new(Looks.random_look(PawRandom.new(4).next).merged({ species = who[0], hat = who[1] }, true))
	root.add_child(animal)
	animal.position = body.place()
	animal.rotation.y = yaw
	animal.emote = kind
	world.add(_posed_now("%s %s" % who, kind).mesh, Transform3D(Basis(Vector3.UP, yaw), body.place()), "someone")
	return animal

# How many of all ways to lie have room for each of them there, none of which may go through anyone
func _count_ways(what: String, body: Body, others: Array[Animal], kinds: Array[StringName]) -> int:
	var count := 0
	for who in PEOPLE: for kind in kinds: for turn in 8:
		var name := "%s %s" % [who[0], who[1]]
		var place := RestingSpots.new(land, [], body, turn * TAU / 8, animals[name], others).find(kind)
		if not place: continue
		count += 1
		var there := _body_at(place.x, place.z)
		there.y = Surfaces.ground_at(land, place.x, place.z, body.y, Movement.PROP_STEP)
		_look("%s, %s: %s" % [what, name, kind], there, place.yaw, _posed_now(name, kind))
		_turn("%s, %s: %s" % [what, name, kind], there, place.yaw, name, kind, others, turn)
		var one := animals[name]
		one.position = there.place()
		one.rotation.y = place.yaw
		one.emote = kind
		is_true(not others.any(func(other: Animal) -> bool: return RestingSpots.are_in_each_other(one, other)), "%s, %s: %s, but gets up again" % [what, name, kind])
	return count

func _starts() -> void:
	world = SolidWorld.new()
	if _things: world.add_things(_things)
	for i in 2: await physics_frame

func _ends(others: Array[Animal]) -> void:
	for other in others: other.free()
	others.clear()
	world.free_all()

func _next_to_others() -> void:
	land = Land.new(Land.HUB_SIZE, Land.HUB_SEED)
	Here.settle(land)
	var lying: Array[StringName] = KINDS.filter(func(kind: StringName) -> bool: return kind != &"sit")
	var sitting: Array[StringName] = [&"sit"]
	var at := _open_spot()
	var body := _body_at(at.x, at.y)
	var one: Animal = animals["cat none"]
	is_equal(RestingSpots.new(land, [], body, 0.7, one).find(&"lie"), { x = body.x, z = body.z, yaw = 0.7 }, "nobody moves without a reason")
	var others: Array[Animal] = []
	var all := PEOPLE.size() * 8

	await _starts()
	for side: float in [-1, 1]: others.append(_someone(PEOPLE[1 if side > 0 else 3], &"sit", _body_at(at.x + side * ROW, at.y), 0.0))
	is_true(_count_ways("between two who sit", body, others, sitting) == all, "there's room to sit between two who sit")
	_count_ways("between two who sit", body, others, lying)
	_ends(others)

	# As many as there's room for all around, and one more
	await _starts()
	var count := floori(TAU * FROM_FIRE / ROW)
	for i in range(1, count):
		var way := Vector2.from_angle(i * TAU / count)
		others.append(_someone(PEOPLE[i % PEOPLE.size()], &"sit", _body_at(at.x + way.x * FROM_FIRE, at.y + way.y * FROM_FIRE), atan2(-way.x, -way.y)))
	body = _body_at(at.x + FROM_FIRE, at.y)
	is_equal(_count_ways("the last one around a fire", body, others, sitting), all, "there's room for the last one in a circle to sit")
	_count_ways("the last one around a fire", body, others, lying)
	_ends(others)

	# With people on all sides nobody lies down
	await _starts()
	for i in 6: others.append(_someone(PEOPLE[i % PEOPLE.size()], &"sit", _body_at(at.x + sin(i * TAU / 6) * ROW, at.y + cos(i * TAU / 6) * ROW), i * TAU / 6 + PI))
	is_equal(_count_ways("in the middle of six", _body_at(at.x, at.y), others, lying), 0, "nobody lies down with people on all sides")
	_ends(others)

	_things = Things.new()
	root.add_child(_things)
	await _things.make(land, Here.extras, Lamps.new(), INF)
	await _gives_way(at, lying)
	var logs: Array[Prop] = land.props.filter(func(prop: Prop) -> bool: return prop.kind == &"log")
	for log_prop: Prop in logs.slice(0, LOGS):
		var along := Vector2(cos(log_prop.rotation), -sin(log_prop.rotation)) * log_prop.scale
		var on_log := func(share: float) -> Body: return _body_at(log_prop.x + along.x * share, log_prop.z + along.y * share, Surfaces.ground_at(land, log_prop.x + along.x * share, log_prop.z + along.y * share, log_prop.y + 1.0, 0.0))
		await _starts()
		others.append(_someone(PEOPLE[1], &"sit", on_log.call(0.0), log_prop.rotation))
		is_equal(_count_ways("next to someone on a log", on_log.call(0.7), others, lying), 0, "nobody lies on a log that somebody sits on in the middle")
		_ends(others)
		await _starts()
		others.append(_someone(PEOPLE[1], &"sit", on_log.call(-0.7), log_prop.rotation))
		_count_ways("next to someone at the end of a log", on_log.call(0.5), others, lying)
		is_true(_count_ways("next to someone at the end of a log", on_log.call(0.5), others, sitting) > 0, "two sit on a log")
		_ends(others)
	_things.free()
	_in_each_other(at, lying)

# Of two who lie in the same place one ends up beside the other, and nowhere in them
func _gives_way(at: Vector2, lying: Array[StringName]) -> void:
	var random := PawRandom.new(5)
	var counts := { &"sit": 0, &"": 0 }
	for i in GIVING_WAY:
		await _starts()
		var others: Array[Animal] = [_someone(PEOPLE[i % PEOPLE.size()], lying[i % lying.size()], _body_at(at.x, at.y), 0.0)]
		var way := random.next() * TAU
		var far := random.next() * SAME_PLACE
		var body := _body_at(at.x + sin(way) * far, at.y + cos(way) * far)
		for who in PEOPLE:
			var name := "%s %s" % [who[0], who[1]]
			var yaw := random.next() * TAU
			for kind: StringName in [&"sit", &""]:
				var place := RestingSpots.new(land, [], body, yaw, animals[name], others).find(kind)
				if not place:
					is_true(kind == &"sit", "%s finds nowhere to stand next to someone %.2f m away who lies there" % [name, far])
					continue
				counts[kind] += 1
				_look("%s beside someone who lies there: %s" % [name, kind if kind else &"stands"], _body_at(place.x, place.z), place.yaw, _posed_now(name, kind))
				break
		_ends(others)
	print("  of those who give way %d sit and %d stand" % [counts[&"sit"], counts[&""]])

# Whether two are in each other is about what's drawn as well
func _in_each_other(at: Vector2, lying: Array[StringName]) -> void:
	var random := PawRandom.new(9)
	var wrong := 0
	for i in PAIRS:
		var kinds: Array[StringName] = [lying[i % lying.size()], KINDS[int(random.next() * KINDS.size())]]
		var way := random.next() * TAU
		var far := random.next() * FAR
		var bodies: Array[Body] = [_body_at(at.x, at.y), _body_at(at.x + sin(way) * far, at.y + cos(way) * far)]
		var pair: Array[Animal] = [animals["cat none"], animals["bunny none"]]
		var middles: Array[Array] = []
		for k in 2:
			pair[k].position = bodies[k].place()
			pair[k].rotation.y = random.next() * TAU
			pair[k].emote = kinds[k]
			var stands := Transform3D(Basis(Vector3.UP, pair[k].rotation.y), pair[k].position)
			middles.append((posed["%s %s" % [["cat none", "bunny none"][k], kinds[k]]] as Posed).middles.map(func(middle: Vector3) -> Vector3: return stands * middle))
		var heads: float = middles[0][0].distance_to(middles[1][0])
		var says := RestingSpots.are_in_each_other(pair[0], pair[1])
		is_equal(RestingSpots.are_in_each_other(pair[1], pair[0]), says, "both see the same")
		# Two heads are one head's width apart where they touch
		if heads < HEAD * 2 - 0.1: is_true(says, "%s and %s have their heads in each other, %.2f m apart" % [kinds[0], kinds[1], heads])
		if says: is_true(middles[0].any(func(a: Vector3) -> bool: return middles[1].any(func(b: Vector3) -> bool: return a.distance_to(b) < HEAD * 2)), "%s and %s aren't in each other" % kinds)
	for animal: Animal in animals.values(): animal.position = Vector3.ZERO
