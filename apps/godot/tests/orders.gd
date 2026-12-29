extends "res://tests/checks.gd"
# Everyone does one thing after the other within a few seconds, as people who play do, with nothing left out or put in place of something:
# what they do is one of the ways there are for it, in every frame

const FRAME := 1.0 / 60
const PEOPLE := 26
const ROUNDS := 14
const WALK := 3.6
const RUN := 6.4
const JUMP_SPEED := 6.8
const GRAVITY := 17.0
const SECONDS := Vector2(0.15, 1.6)
const DOES: Array[StringName] = [&"stand", &"walk", &"stand", &"jump", &"sit", &"stand", &"run", &"jump", &"walk", &"sit", &"wave", &"walk", &"stand", &"float", &"crouch", &"sneak", &"crawl", &"fours", &"jump", &"crouch", &"walk"]

func run() -> void:
	for who in PEOPLE: _one_after_the_other(who)

func _one_after_the_other(who: int) -> void:
	var chance := Rounds.Chance.new(who + 3)
	var animal := Animal.new(Looks.random_look(PawRandom.new(who).next).merged({ species = Looks.SPECIES[who % Looks.SPECIES.size()] }, true))
	root.add_child(animal)
	animal.set_who("player %d" % who)
	var state := Animal.State.new()
	state.rain = &"none"
	var outings := Outings.new()
	outings.who = animal.who()
	outings.species = animal.look.species
	var time := 5000.0
	var rise := 0.0
	var wrong := ""
	for i in ROUNDS * DOES.size():
		# In their order first, and then in any
		var what := DOES[i if i < DOES.size() else int(chance.next() * DOES.size())]
		animal.stop_looping()
		state.low = { crouch = 1, sneak = 1, fours = 2, crawl = 2 }.get(what, 0)
		state.speed = { walk = WALK, run = RUN, sneak = EveryWay.SNEAKS, crawl = EveryWay.CRAWLS }.get(what, state.speed if what == &"jump" else 0.0)
		state.floating = what == &"float"
		state.depth = INF if state.floating else 0.0
		if what == &"jump":
			state.grounded = false
			rise = JUMP_SPEED
		elif what == &"sit" or what == &"wave": animal.play(what, null, "", i)
		for f in int(lerpf(SECONDS.x, SECONDS.y, chance.next()) / FRAME):
			time += FRAME * 1000.0
			animal.position.z += state.speed * FRAME
			if not state.grounded:
				rise -= GRAVITY * FRAME
				animal.position.y = maxf(0.0, animal.position.y + rise * FRAME)
				state.grounded = animal.position.y == 0.0
				state.above = animal.position.y
			state.outing = outings.add(time, Pose.at(animal.position, 0.0, state.speed))
			animal.update(state, FRAME)
			var ways := Poses.ways_of(animal._take_of)
			if animal._take_style >= ways.size() or animal._take != ways[animal._take_style]: wrong = "%s in %s: %d of %s" % [animal.look.species, what, animal._take_style, animal._take_of]
			if not animal.pose or not is_finite(animal.pose.lean + animal.pose.left_leg + animal.pose.left_arm): wrong = "%s in %s: no pose" % [animal.look.species, what]
		if wrong: break
	is_equal(wrong, "", "who does one thing after the other")
	animal.free()
