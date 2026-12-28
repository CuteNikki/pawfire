extends "res://tests/checks.gd"
# The ways of ghosts around the camp: the quick search has to find the same ones as one that simply looks at everything, as they fly
# the same way on every screen

const ISLANDS := [[&"huge", 153], [&"small", 7], [&"medium", 9], [&"large", 33]]
const AWAYS := [9.0, 13.0]
const WIDE := 0.45

func run() -> void:
	for about: Array in ISLANDS:
		var land := Land.new(about[0], about[1])
		var extras := Extras.new(land)
		var close := Flyways.close_to(land, extras.in_season(&"halloween"), Flyways.TO + 6)
		for away: float in AWAYS:
			var way := Flyways.way_around(close, away, WIDE)
			var name := "%s %d, %.0f m from the fire" % [about[0], about[1], away]
			is_equal(way, _slowly(close, away, WIDE), "the same way: " + name)
			var hits := 0
			var widest := 0.0
			for part in Flyways.PARTS:
				var at := Flyways.spot_on(way, TAU * part / Flyways.PARTS)
				for prop in close: if prop.kind not in Flyways.LOW and at.distance_to(Vector2(prop.x, prop.z)) < Flyways.reach_of(prop): hits += 1
				widest = maxf(widest, absf(way[part] - way[part - 1]))
			is_equal(hits, 0, "it leads through nothing: " + name)
			is_true(widest <= Flyways.STEP, "and has no leaps, also where it begins again: %s, %.2f m" % [name, widest])
	var free := Flyways.way_around([] as Array[Prop], 9.0, WIDE)
	is_true(Array(free).all(func(far: float) -> bool: return far == 9.0), "a circle where nothing stands")

# As it's meant, one lane and thing after the other
static func _slowly(close: Array[Prop], away: float, wide: float) -> PackedFloat32Array:
	var lanes := int((Flyways.TO - Flyways.FROM) / Flyways.STEP) + 1
	var costs := PackedFloat32Array()
	for part in Flyways.PARTS:
		var turn := TAU * part / Flyways.PARTS
		for lane in lanes:
			var far := Flyways.FROM + lane * Flyways.STEP
			var at := Vector2(sin(turn), cos(turn))
			var cost: float = (far - away) ** 2 * Flyways.FAR
			for prop in close:
				if prop.kind in Flyways.LOW: continue
				var inside := Flyways.reach_of(prop) + wide - sqrt((at.x * far - prop.x) ** 2 + (at.y * far - prop.z) ** 2)
				if inside > 0: cost += Flyways.THROUGH * (1 + inside)
			costs.append(cost)
	var best := PackedFloat32Array()
	best.resize(lanes)
	var came: Array[PackedInt32Array] = []
	for i in Flyways.PARTS * 3:
		var next := PackedFloat32Array()
		var from := PackedInt32Array()
		for lane in lanes:
			var chosen := lane
			for other: int in [lane - 1, lane + 1]:
				if other >= 0 and other < lanes and best[other] + Flyways.TURN < best[chosen] + (0.0 if chosen == lane else Flyways.TURN): chosen = other
			next.append(best[chosen] + (0.0 if chosen == lane else Flyways.TURN) + costs[(i % Flyways.PARTS) * lanes + lane])
			from.append(chosen)
		best = next
		came.append(from)
	var at := Array(best).find(Array(best).min())
	var fars := PackedFloat32Array()
	fars.resize(Flyways.PARTS)
	for i in range(came.size() - 1, Flyways.PARTS - 1, -1):
		if i < Flyways.PARTS * 2: fars[i - Flyways.PARTS] = Flyways.FROM + at * Flyways.STEP
		at = came[i][at]
	var smooth := PackedFloat32Array()
	for i in Flyways.PARTS: smooth.append((fars[i - 1] + fars[i] * 2 + fars[(i + 1) % Flyways.PARTS]) / 4)
	return smooth
