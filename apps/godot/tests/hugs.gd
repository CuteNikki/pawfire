extends "res://tests/checks.gd"
# Hugs of two who wear something on their faces: nothing of it gets into the other one's head or gets tangled, from wherever that's seen

const FRAME := 1.0 / 60
const LASTS := 2.5
# When both are there, in seconds
const THERE := 0.6
const VIEWS: Array[float] = [0.0, 0.5, PI / 2.0, -PI / 2.0]

func run() -> void:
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
		one.position.z = Player.APART[&"hug"] * i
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
