extends "res://tests/checks.gd"
# Hugs of two who wear something on their faces: nothing of it gets into the other one's head or gets tangled, from wherever that's seen

const FRAME := 1.0 / 60
const LASTS := 2.5
# When both are there, in seconds
const THERE := 0.6
const VIEWS: Array[float] = [0.0, 0.5, PI / 2.0, -PI / 2.0]

# What some wear for the way there and back, how long all of that takes, in seconds, and how far cheeks can press into each other, in metres
const WORN: Array[Array] = [["none", "none"], ["straw", "none"], ["straw", "straw"], ["witch", "beanie"]]
const ALL_OF_IT := 6.0
const PRESSED := 0.03
# Spots all over a head
const SPOTS := 400

func run() -> void:
	for style in Poses.ways_of(&"hug").size(): for hats: Array in WORN: _comes_and_goes(style, hats)
	for style in Poses.ways_of(&"hug").size(): for part: String in ["glasses", "face"]: for item: String in Looks.OPTIONS[part]:
		if item == "none": continue
		for who in 3: _hug(style, { part: item }, who)

func _hug(style: int, wears: Dictionary, who: int) -> void:
	var both: Array[Animal] = []
	var states: Array[Animal.State] = []
	var view := VIEWS[(style + who) % VIEWS.size()]
	for i in 2:
		var bare := { species = ["cat", "bear"][i], hat = "none", clothes = "none", neck = "none", back = "none", face = "none", glasses = "none" }
		var one := Animal.new(Looks.random_look(PawRandom.new(4).next).merged(bare, true).merged(wears if who != i else {}, true))
		root.add_child(one)
		one.set_who(["one", "other"][i])
		one.position.z = Animal.HUGS_FROM * i
		one.rotation.y = PI * i
		both.append(one)
		states.append(Animal.State.new())
		states[i].grounded = true
		states[i].view = view
	for one in both: one.play(&"hug", Choreography.new(style, 0))
	var most := -INF
	var tangled := 0
	for i in ceili(LASTS / FRAME):
		for k in 2: both[k].hold(both[1 - k])
		for k in 2: both[k].update(states[k], FRAME)
		if i * FRAME < THERE or i % 6: continue
		most = maxf(most, maxf(Worn.in_head(both[0], both[1]), Worn.in_head(both[1], both[0])))
		tangled = maxi(tangled, Worn.tangled(both[0], both[1]))
	var named := "hug %d with %s on %s, seen from %.1f" % [style + 1, wears, ["the second", "the first", "both"][who], view]
	is_true(most <= 0.0, "%s: %.1f cm of it are in the other one's head" % [named, most * 100.0])
	is_equal(tangled, 0, "%s: tangled" % named)
	for one in both: one.free()

# From where they stand before a hug until they stand there again, their heads are never inside each other
func _comes_and_goes(style: int, hats: Array) -> void:
	var both: Array[Animal] = []
	var state := Animal.State.new()
	state.grounded = true
	for i in 2:
		var bare := { species = ["bunny", "bear"][i], hat = hats[i], clothes = "none", neck = "none", back = "none", face = "none", glasses = "none" }
		var one := Animal.new(Looks.random_look(PawRandom.new(4).next).merged(bare, true))
		root.add_child(one)
		one.set_who(["one", "other"][i])
		both.append(one)
	both[1].position.z = Pats.stands_to_hug(both[0], both[1])
	both[1].rotation.y = PI
	for i in 30: for one in both: one.update(state, FRAME)
	for one in both: one.play(&"hug", Choreography.new(style, 0))
	var most := -INF
	var at := 0.0
	var closest := INF
	for i in ceili(ALL_OF_IT / FRAME):
		for k in 2: if both[k].emote == &"hug": both[k].hold(both[1 - k])
		for one in both: one.update(state, FRAME)
		if i % 3: continue
		var deep := maxf(_pressed(both[0], both[1]), _pressed(both[1], both[0]))
		if deep > most:
			most = deep
			at = i * FRAME
		closest = minf(closest, both[0].head_place().origin.distance_to(both[1].head_place().origin))
	var named := "hug %d with %s" % [style + 1, hats]
	print("  %s: %.1f cm at %.2f s, heads %.2f m apart at the closest" % [named, most * 100.0, at, closest])
	is_true(most <= PRESSED, "%s: their heads are %.1f cm inside each other after %.2f s" % [named, most * 100.0, at])
	is_true(not both[0].emote and not both[1].emote, named + ": it's over by then")
	for one in both: one.free()

func _pressed(one: Animal, other: Animal) -> float:
	var over := other.head_place().orthonormalized().affine_inverse() * one.head_place().orthonormalized()
	var most := -INF
	for i in SPOTS:
		var up := 1.0 - 2.0 * (i + 0.5) / SPOTS
		var way := Vector3(cos(i * 2.4) * sqrt(1.0 - up * up), up, sin(i * 2.4) * sqrt(1.0 - up * up))
		var at := over * CharacterShapes.on_head(way, "none")
		most = maxf(most, CharacterShapes.on_head(at.normalized(), "none").length() - at.length())
	return most
