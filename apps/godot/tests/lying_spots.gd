extends "res://tests/checks.gd"
# Whoever lies down close to somebody turns so far that nobody's head ends up in anybody, in every way to lie, and nobody turns without a reason

const FRAME := 1.0 / 60
const DISTANCES: Array[float] = [0.5, 0.65, 0.8]
const ANGLES: Array[float] = [0.0, 0.4, -0.8, 1.6, PI]
const KINDS: Array[StringName] = [&"sleep", &"lie", &"lieLeft", &"lieBack", &"lieRight"]
const OTHERS: Array[StringName] = [&"", &"sit", &"sleep"]
const HATS: Array[Array] = [["none", "none"], ["mushroom", "none"], ["none", "witch"]]
# How long it takes to lie there, in seconds
const LIES := 1.6
# How far a head can be from the middle of somebody's hips and chest at least, but for the head itself, in metres
const BODY := 0.12
# How much further heads can get into each other for a moment on the way down, in metres
const GRAZES := 0.06

var land := Land.new(Land.HUB_SIZE, Land.HUB_SEED)
var things: Array[Prop] = []
var at := Vector2.ZERO

func run() -> void:
	at = _open_spot()
	var n := 0
	for hats in HATS: for far in DISTANCES: for angle in ANGLES: for how in OTHERS:
		n += 1
		# Those who lie need more room anyway, so nobody stands that close to one
		if how == &"sleep" and far < 0.6: continue
		_lies(KINDS[n % KINDS.size()], hats, far, angle, how, n)
	_keeps_its_way()
	_next_to_things()
	_on_and_under_things()

func _open_spot() -> Vector2:
	for far in range(5, 60): for i in 32:
		var spot := Vector2.from_angle(i * TAU / 32) * far
		if land.terrain_height(spot.x, spot.y) < 0.4: continue
		if land.props.all(func(prop: Prop) -> bool: return Vector2(prop.x, prop.z).distance_to(spot) > prop.radius + 2.5): return spot
	return Vector2.ZERO

func _body(spot: Vector2) -> Body:
	var body := Body.new()
	body.x = spot.x
	body.z = spot.y
	body.y = land.floor_height(spot.x, spot.y)
	body.grounded = true
	return body

func _make(hat: String, species: String, who: String) -> Animal:
	var plain := { species = species, hat = hat, clothes = "none", neck = "none", back = "none", face = "none", glasses = "none" }
	var animal := Animal.new(Looks.random_look(PawRandom.new(4).next).merged(plain, true))
	# Fidgets the same way each time
	animal._seed = 0
	root.add_child(animal)
	animal.set_who(who)
	return animal

func _lies(what: StringName, hats: Array, far: float, angle: float, how: StringName, n: int) -> void:
	var state := Animal.State.new()
	state.grounded = true
	var one := _make(hats[0], "cat", "one")
	var other := _make(hats[1], "bear", "other")
	var body := _body(at)
	# On one level, as it's about their ways here
	one.position = Vector3(at.x, body.y, at.y)
	other.position = one.position + Vector3(sin(angle), 0.0, cos(angle)) * far
	# Whoever lies there has its head on the other side
	other.rotation.y = angle if how == &"sleep" else angle + PI
	if how: other.play(how, null, "", 0)
	for i in 90: other.update(state, FRAME)
	one.rotation.y = LyingSpots.way_for(land, things, body, 0.0, one, [other] as Array[Animal])
	for i in 10: one.update(state, FRAME)
	one.play(what, null, "", n)
	# Whoever is that close has their head in the other's before
	var before := _air(one, other)
	var air := INF
	var beside := INF
	for i in ceili(LIES / FRAME):
		for animal: Animal in [one, other]: animal.update(state, FRAME)
		if i % 4 == 0: air = minf(air, _air(one, other))
		var head := one.head_place().orthonormalized()
		for place: Transform3D in [other.hips_place(), other.chest_place()]:
			var spot := head.affine_inverse() * place.origin
			beside = minf(beside, spot.length() - CharacterShapes.on_head(spot.normalized(), one._hat).length())
	var named := "%s, %s, %.2f m from someone who does '%s' at %.1f, turned to %.1f" % [what, hats, far, how, angle, one.rotation.y]
	is_true(air >= minf(0.0, before) - GRAZES, "%s: their heads get %.1f cm apart, from %.1f" % [named, air * 100.0, before * 100.0])
	is_true(_air(one, other) >= 0.0, "%s: their heads are %.1f cm apart in the end" % [named, _air(one, other) * 100.0])
	is_true(beside >= BODY, "%s: its head is %.1f cm from the other's belly" % [named, beside * 100.0])
	for animal: Animal in [one, other]: animal.free()

func _air(one: Animal, other: Animal) -> float:
	var heads: Array[Transform3D] = [one.head_place().orthonormalized(), other.head_place().orthonormalized()]
	return maxf(Pats.air(heads[0], one._hat, heads[1], other._hat), Pats.air(heads[1], other._hat, heads[0], one._hat))

func _keeps_its_way() -> void:
	var one := _make("none", "cat", "one")
	var other := _make("none", "bear", "other")
	var body := _body(at)
	one.position = Vector3(at.x, body.y, at.y)
	is_equal(LyingSpots.way_for(land, things, body, 0.7, one, []), 0.7, "alone")
	for angle: float in [PI / 2.0, PI, -PI / 2.0]:
		other.position = one.position + Vector3(sin(angle), 0.0, cos(angle)) * 0.8
		is_equal(LyingSpots.way_for(land, things, body, 0.0, one, [other] as Array[Animal]), 0.0, "with someone at %.1f" % angle)
	other.position = one.position + Vector3(0.0, 0.0, 1.4)
	is_equal(LyingSpots.way_for(land, things, body, 0.0, one, [other] as Array[Animal]), 0.0, "with someone further ahead")
	for animal: Animal in [one, other]: animal.free()

# Nobody turns towards a tree or down from a log
func _next_to_things() -> void:
	var one := _make("none", "cat", "one")
	var other := _make("none", "bear", "other")
	var seen := 0
	for prop in land.props:
		if prop.kind not in [&"pine", &"oak", &"birch", &"rock"] or prop.y < 0.3: continue
		for i in 8:
			var body := _body(Vector2(prop.x, prop.z) + Vector2.from_angle(i * TAU / 8) * (prop.radius + 0.4))
			if not Movement.has_room(land, body, things): continue
			one.position = Vector3(body.x, body.y, body.z)
			var yaw := i * 0.9
			other.position = one.position + Vector3(sin(yaw), 0.0, cos(yaw)) * 0.7
			var way := LyingSpots.way_for(land, things, body, yaw, one, [other] as Array[Animal])
			if way == yaw: continue
			seen += 1
			var goes := Vector2(sin(way), cos(way))
			if Movement.free_way(land, body, goes, LyingSpots.HEAD_AHEAD, things) < LyingSpots.HEAD_AHEAD: is_true(false, "%s %d: into something" % [prop.kind, i])
		if seen > 400: break
	is_true(seen > 50, "%d turns next to things" % seen)
	for animal: Animal in [one, other]: animal.free()

# Along a log rather than across it, and with a head that isn't inside of a post or a table, also without anyone around
func _on_and_under_things() -> void:
	var one := _make("none", "cat", "one")
	var logs := 0
	var turned := 0
	for prop in land.props:
		if prop.kind == &"log" and prop.y > 0.3:
			var body := _body(Vector2(prop.x, prop.z))
			body.y = Surfaces.surface_at(land, prop.x, prop.z, prop.y + 1.0, 0.0, things).height
			if body.y < prop.y + 0.3: continue
			logs += 1
			var way := LyingSpots.way_for(land, things, body, prop.rotation, one, [])
			is_true(absf(sin(way - prop.rotation)) > 0.9, "log %d: lies along it, not at %.1f" % [logs, way - prop.rotation])
		elif prop.kind in [&"shelter", &"table", &"oak", &"post"] and prop.y > 0.3:
			for i in 16:
				var body := _body(Vector2(prop.x, prop.z) + Vector2.from_angle(i * TAU / 16) * (prop.radius + 0.35))
				if not Movement.has_room(land, body, things): continue
				var into := atan2(prop.x - body.x, prop.z - body.z)
				var way := LyingSpots.way_for(land, things, body, into, one, [])
				if way != into: turned += 1
				var free := Movement.free_way(land, body, Vector2(sin(way), cos(way)), LyingSpots.HEAD_AHEAD, things)
				is_true(free >= LyingSpots.HEAD_AHEAD, "%s: a head is %.2f m into it" % [prop.kind, LyingSpots.HEAD_AHEAD - free])
	is_true(logs > 5 and turned > 50, "%d logs, and %d turned away from things" % [logs, turned])
	one.free()
