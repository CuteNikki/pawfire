extends "res://tests/checks.gd"
# Whether a pat really touches the head it's for, with an arm that's only as long as an arm, and with the same paw all the time

const FRAME := 1.0 / 60
# In seconds: until the paw is there, and until it goes back
const THERE := 0.75
const GOES := 2.4
# How far the middle of the paw is from the spot at most, in metres: the paw itself, what it moves, and what the other one moves meanwhile
const TOUCHES := 0.16
const LONGEST := 0.26

func run() -> void:
	for how: StringName in [&"idle", &"sit", &"lie"]: for style in Poses.ways_of(&"pat").size(): for species: String in ["cat", "axolotl", "bunny"]:
		_pat(how, style, species)

func _pat(how: StringName, style: int, species: String) -> void:
	var state := Animal.State.new()
	state.grounded = true
	var other := _make(species, "other")
	other.rotation.y = 0.0 if how == &"lie" else 0.5
	if how != &"idle": other.play(how)
	for i in ceili(1.0 / FRAME): other.update(state, FRAME)
	var one := _make("cat", "someone")
	var head := other.head_top()
	one.position = Vector3(head.x if how == &"lie" else 0.0, 0.0, (head.z if how == &"lie" else 0.0) + Player.APART[&"pat"])
	one.rotation.y = PI
	var takes := EveryWay.Fixed.new()
	takes.its_style = style
	one._takes = takes
	one.play(&"pat")
	var furthest := 0.0
	var longest := 0.0
	var paws := {}
	for i in ceili(GOES / FRAME):
		one.reach_for = other.pat_spot(one.position)
		other.update(state, FRAME)
		one.update(state, FRAME)
		if i * FRAME < THERE: continue
		var is_left := one.pose.left_reach > one.pose.right_reach
		paws[is_left] = true
		furthest = maxf(furthest, one.paw_spot(is_left).distance_to(one.reach_for))
		longest = maxf(longest, ArmSpots.length(one, is_left))
	var named := "%s, %s %s" % [(Poses.ways_of(&"pat")[style] as Callable).get_method(), species, how]
	is_true(furthest <= TOUCHES, "%s: the paw is %.1f cm from the head" % [named, furthest * 100.0])
	is_true(longest <= LONGEST, "%s: the arm is %.1f cm long" % [named, longest * 100.0])
	is_equal(paws.size(), 1, "%s: with how many paws" % named)
	one.free()
	other.free()

func _make(species: String, who: String) -> Animal:
	var animal := Animal.new(Looks.random_look(PawRandom.new(4).next).merged({ species = species, hat = "none", clothes = "none", neck = "none" }, true))
	root.add_child(animal)
	animal.set_who(who)
	return animal
