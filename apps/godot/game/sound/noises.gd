class_name Noises
extends RefCounted
# What everyone sounds like, from where they are (noises.ts). What happens in one moment is told by calling its function, and
# `update` hears the rest from what everyone does. Feet are `at`, a Vector3, and `ground` is what `Footing.felt_at` says: 'grass',
# 'dirt', 'sand', 'wetSand', 'snow', 'cloth', 'wood', 'hull', 'mushroom', 'stone', 'puddle', or nothing in the water.

# From how far away sounds can be heard, in metres: of steps, of whatever else someone does, of a big splash, of a snowball that
# lands, which is up to 27 metres from whoever threw it, of one that flies past, and of a torch
const STEPS := 13.0
const USUAL := 18.0
const SPLASH := 28.0
const SNOWBALL := 45.0
const PASSING := 8.0
const TORCH := 7.0
# How loud someone's own steps are next to those of others, as they hear them all the time
const OWN := 0.75
# How loud a bush is that rustles by itself, next to someone who runs through a whole one
const STIRS := 0.6
# And the branches of a tree that a snowball hit
const SHAKEN := 0.7
# Someone runs this fast, in m/s
const RUNNING := 6.4
# From this fast on, steps in puddles are those of someone who runs
const HARD := 5.0
# The hull of a boat is hollow, and lower than planks on the ground
const HOLLOW := 0.78
# How loud someone is who jumps up out of the water, next to a step in there
const LEAVES_WATER := 0.8
# Someone slower than this in the water isn't getting anywhere
const DRIFTING := 0.4
# How loud the paws are of someone who only stays above the water
const TREADS := 0.35
# When someone who sits or lies down touches the ground, in seconds after they began, and how loud that and getting up again are
const TOUCHES: Dictionary[StringName, float] = { &"sit": 0.5, &"lie": 0.88, &"lieBack": 0.47, &"sleep": 0.67 }
const TOUCHES_AT := 0.9
const GETS_UP := 0.4
# How loud feet are that dance or hop on the spot, next to someone who tiptoes: a single one, and both at once
const STAMPS := 1.0
const STAMPS_BOTH := 1.4
# A little stick falls to the ground, or into a puddle, where it's a lot lighter than a foot: how loud and how high
const STICK_DRY := [0.4, 1.9]
const STICK_WET := [0.12, 1.9]
# How often bubbles come up from those who go under, in seconds, and when they stop beating the water
const GURGLES := 0.55
const SINKS := 1.9
# When someone presses a snowball together, in seconds after they began to make it
const PRESSED := 0.4
# What's crisp still crunches between the teeth, but less and less
const CRUMBS: Array[float] = [0.55, 0.38, 0.26]
# From how far away food can be heard that fries, in metres, and how loud it is until it's golden
const FRYING := 7.0
const FRIES := { &"raw": 0.5, &"warm": 0.7 }
# How much higher the note of golden food is as it comes off the fire, and how loud for whoever only sees it
const OFF_THE_FIRE := 1.12
const NEXT_TO_IT := 0.5
# When the rod swings forwards and when the bobber hits the water, in seconds after the cast began
const WHIPS := 0.3
const LANDS := 0.95
# How loud it is when a fish gets away by itself, next to someone who reels in nothing
const GETS_AWAY := 0.6
# The line comes in when someone walks away from it
const WALKS_OFF := 0.5
# A lantern goes out as its owner lies down, and is lit again when they get up
const LIES_DOWN := 0.5
# How quickly the water is quiet again after a bite, in seconds
const CALMS := 0.1
# Things smaller than this sound like the bobber, where 1 is a cat
const SMALL := 0.4
# Someone only dives in where it's this deep, in metres
const DEEP := 0.45
# How much of someone shakes: just a foot is quieter and quicker than all of them
const SHAKES := { &"feet": [0.4, 1.45], &"belly": [0.7, 1.12], &"all": [1.0, 0.95] }
const SHAKING := 0.15
# A bell that swings slower than this stays silent, and one that's this fast is at its loudest, in radians per second. It rings with every
# second step, or with every one if those are hops or that slow, and not again for so many seconds, as paws that small run too fast for
# it. For that it may swing slower too. Where there are no steps, like after a fall, it rings as it swings, but seldom, and sooner on
# someone who just stopped or shakes themselves. On someone who only stands there it's softer.
const BELL_FROM := 3.0
const BELL_LOUDEST := 15.0
const BELL_FROM_STEPS := 0.6
const BELL_STEPS := 2
const BELL_SLOW := 0.6
const BELL_HURRIES := 0.3
# How much of its swing a step no longer knows about after a second
const BELL_CALMS := 2.5
const BELL_APART := 1.2
const BELL_RESTS := 0.5
const BELL_SHAKEN := 0.13
# Whoever hops up and down in a campfire makes it puff each time: how loud, how high, and how much of its beginning is left out, for it to
# be there with the paws, in seconds
const HOT := [0.3, 1.5, 0.05]
# A soft gust goes along with whoever takes off to fly: how loud and how high next to that of a stick, and how much of
# its beginning is left out, in seconds
const TAKES_OFF := [0.9, 0.5, 0.08]
# What there is to hear of a snowball
const SNOW_SOUNDS := {
	&"scoop": &"snow_scoop", &"press": &"snow_press", &"throw": &"snow_throw", &"breaks": &"snow_breaks", &"hits": &"snow_hits",
}
# A piece is put down on a board, on another one, or falls into its place
const PIECES := { &"put": [1.0, 2.1], &"takes": [1.4, 1.7], &"falls": [1.1, 2.6] }

# What's below someone's feet, as `Feet` has it, for those who sit down there
var ground_at := func(_at: Vector3) -> StringName: return &"grass"

# What everyone close by was doing a moment ago, by their ids
var _before: Dictionary[String, Audible] = {}
var _torch := Sounds.loop(&"fire", true, 0.5)

# How loud those are of someone who sneaks or crawls, for others and for themselves, who should still hear that they're quiet
const SNEAKS := 0.45
const SNEAKS_OWN := 0.7
# How loud planks are beneath the snow on them, next to steps on dry ones
const BENEATH := 0.45
# How many fallen leaves around a paw are as loud as it gets, and how loud a single one is next to that
const MANY_LEAVES := 3
const ONE_LEAF := 0.55
# How much louder and lower a landing from high up gets than the hardest one after a jump
const FALL_LOUDER := 0.8
const FALL_LOWER := 0.15

# How loud someone is for how fast they are
static func effort(speed: float) -> float: return 0.4 + 0.6 * minf(1.0, speed / RUNNING)

static func sneaks(is_me: bool) -> float: return SNEAKS_OWN if is_me else SNEAKS

# Only what the player does is their own: someone else who stands in them isn't them
static func _play(is_me: bool, name: StringName, at: Vector3, reach: float, volume := 1.0, pitch := 1.0, after := 0.0, skip := 0.0) -> Node:
	return Sounds.play_at(name, at, reach, volume, pitch, after, skip, is_me)

# A foot comes down, harder the faster they are. Those `in_water` wade, unless they swim. `extra` is for those who come down on both, and
# `beneath` what the snow lies on.
func step(at: Vector3, speed: float, ground: StringName, in_water: bool, is_me: bool, afloat := false, extra := 1.0, beneath := &"") -> void:
	if in_water:
		if not afloat: _play(is_me, &"wade", at, USUAL, effort(speed))
		return
	var volume := effort(speed) * extra * (OWN if is_me else 1.0)
	_play(is_me, _of(ground, speed), at, STEPS, volume, HOLLOW if ground == &"hull" else 1.0)
	if beneath == &"wood" or beneath == &"hull": _play(is_me, &"wood", at, STEPS, volume * BENEATH, HOLLOW if beneath == &"hull" else 1.0)

# The same for one of someone who dances or hops on the spot, or `both`
func stamp(at: Vector3, both: bool, ground: StringName, in_water: bool, is_me: bool, beneath := &"") -> void:
	step(at, 0.0, ground, in_water, is_me, false, STAMPS_BOTH if both else STAMPS, beneath)

# Fallen leaves are heard on top of the ground they lie on, for how many there are, and how dry, from 0 to 1. Wet ones aren't crisp.
func litter(at: Vector3, speed: float, leaves: int, dry: float, is_me: bool, extra := 1.0) -> void:
	if leaves == 0 or dry <= 0: return
	var share := lerpf(ONE_LEAF, 1.0, minf(1.0, (leaves - 1.0) / (MANY_LEAVES - 1.0)))
	_play(is_me, &"litter", at, STEPS, effort(speed) * share * dry * extra * (OWN if is_me else 1.0))

static func _of(ground: StringName, speed: float) -> StringName:
	match ground:
		&"cloth", &"mushroom": return &"tent_floor"
		&"hull": return &"wood"
		# At the edge of the water someone may be neither in it nor on the beach
		&"wetSand", &"": return &"wet_sand"
		&"puddle": return &"splat_hard" if speed >= HARD else &"splat"
	return ground

# Out of the water it's what comes along and drips off them
func jump(at: Vector3, in_water: bool, is_me: bool) -> void:
	if in_water: _play(is_me, &"wade", at, USUAL, LEAVES_WATER)
	else: _play(is_me, &"jump", at, STEPS, OWN if is_me else 1.0)

# Some grounds have one of their own, and below a puddle it's soft
static func _landing_on(ground: StringName) -> StringName:
	var own := StringName("landing_%s" % (&"wet_sand" if ground == &"puddle" else _of(ground, 0.0)))
	return own if own in SoundRecipes.ALL else &"landing"

# Back on the ground, up to 1 for the hardest landing after a jump, and up to 2 for one from high up. Water has a splash of its own.
func land(at: Vector3, speed: float, strength: float, ground: StringName, in_water: bool, is_me: bool, beneath := &"") -> void:
	if in_water: return
	var falls := maxf(0.0, strength - 1.0)
	strength -= falls
	_play(is_me, _landing_on(ground), at, USUAL, 0.25 + 0.75 * strength + FALL_LOUDER * falls, 1.15 - 0.3 * strength - FALL_LOWER * falls)
	# The splash of both feet has all there is to hear of a step
	if ground == &"puddle": _play(is_me, &"puddle", at, USUAL, 0.6 + 0.4 * strength)
	else: step(at, speed, ground, false, is_me, false, 1.2, beneath)

# The player is somewhere else all at once, such as back at the fire: they shake out their clothes and stand there
func arrive(at: Vector3, ground: StringName) -> void:
	_play(true, &"clothes", at, STEPS, 0.7)
	step(at, 0.0, ground, ground == &"", true)

# Plants that someone walks through, up to 1 for the loudest
func brush(at: Vector3, speed: float, amount: float, is_me: bool) -> void:
	_play(is_me, &"rustle", at, STEPS, amount * (0.35 + 0.65 * minf(1.0, speed / RUNNING)))

# A bush that rustles by itself: the same recording for everyone, which it shakes along with
func stir(at: Vector3, shake: Stirs.Shake) -> void: Sounds.play_take(&"rustle", shake.take, shake.higher, at, STEPS, shake.strength * STIRS)

# Something falls into the water, as big as `size`, where 1 is a cat
func plop(at: Vector3, size: float) -> void: Sounds.play_at(&"plop" if size > SMALL else &"bobber", at, SPLASH, 0.4 + 0.6 * size)

# Someone jumps into water that is so deep, in metres, up to 1 for the hardest
func jump_in(at: Vector3, depth: float, strength: float) -> void:
	Sounds.play_at(&"splash" if depth > DEEP else &"splash_shallow", at, SPLASH, 0.4 + 0.6 * strength)

# Someone's paws in the snow, a ball that leaves them, and one that breaks apart, on something or on someone: see SNOW_SOUNDS
func snow(at: Vector3, what: StringName, is_me := false) -> void:
	_play(is_me, SNOW_SOUNDS[what], at, SNOWBALL if what == &"breaks" or what == &"hits" else USUAL)

# A snowball that fell into a fire: any of the recordings, the same one for everyone
func hiss(at: Vector3) -> void: Sounds.play_take(&"hiss_in_snow", roundi((at.x + at.z) * 100.0), 0.0, at, SNOWBALL)

# The branches of a tree that a snowball hit, which the snow slides off then: the same recording for everyone as well
func shake_tree(at: Vector3) -> void: Sounds.play_take(&"rustle", roundi((at.x + at.z) * 100.0), 0.0, at, SPLASH, SHAKEN)

# Someone else's snowball comes `from` somewhere, and is `closest` in a moment. The first `skip` seconds of it are over.
func comes(closest: Vector3, from: Vector3, skip: float) -> void:
	Sounds.play_from(&"snow_comes", from, Sounds.fading(Sounds.the().ears.position.distance_to(closest), PASSING), 1.0, skip)

# On a board: 'put', 'takes' or 'falls'
func piece(at: Vector3, how: StringName) -> void: Sounds.play_at(&"wood", at, STEPS, PIECES[how][0], PIECES[how][1])

# A bird flies off
func take_off(at: Vector3) -> void: Sounds.play_at(&"wings", at, USUAL)

# A campfire is lit, or goes out
func fire(at: Vector3, lit: bool) -> void: Sounds.play_at(&"flare" if lit else &"out", at, USUAL)

# Every frame, with an `Audible` of everyone there by their ids, and the player's own id
func update(seconds: float, everyone: Dictionary, me: String) -> void:
	var ears := Sounds.the().ears.position
	var torch := 0.0
	var torch_at := Vector3.ZERO
	for id: String in _before.keys():
		if not everyone.has(id): _before.erase(id)
	for id: String in everyone:
		var now: Audible = everyone[id]
		# Nobody hears anything of those who are further away
		if now.at.distance_squared_to(ears) > SPLASH * SPLASH:
			_before.erase(id)
			continue
		# A tail that burns crackles as well
		var has_torch := now.light == &"torch" and not now.is_light_away
		if has_torch or now.burning:
			var burns := now.light_at if has_torch else now.at
			var loud := Sounds.fading(burns.distance_to(ears), TORCH)
			if loud > torch:
				torch = loud
				torch_at = burns
		var last: Audible = _before.get(id)
		if last:
			last._owed += seconds
			if now.is_same or (now.is_quiet and last.is_quiet and not _settles(last)): continue
			_hear(now, last, last._owed, id == me)
			last._owed = 0.0
		else:
			last = Audible.new()
			_before[id] = last
		last.copy(now)
	_torch.set_volume(torch * 0.4, torch_at)

# Nothing of what they do is heard to end: for whoever leaves
func forget(id: String) -> void:
	var last: Audible = _before.get(id)
	if last and last.fishing == &"bite": Sounds.fade_out(&"bite", last._bite, CALMS)
	_before.erase(id)

func _hear(now: Audible, last: Audible, seconds: float, is_me: bool) -> void:
	last._gurgles -= seconds
	# Nobody counts them for those who are quiet
	var pulls := not last.is_quiet and now.strokes != last.strokes
	if pulls and now.afloat and not now.emote and now.speed > DRIFTING: _play(is_me, &"swim", now.at, USUAL, effort(now.speed))
	elif pulls and now.afloat and not now.emote and not now.floatie and now.sinking < 0.0: _play(is_me, &"swim", now.at, USUAL, TREADS)
	var shakes := now.shaking > SHAKING
	var bell := rings(now, last, seconds)
	if bell: _play(is_me, &"bell", now.at, STEPS, bell)
	if now.fishing or last.fishing: _fish(now, last, is_me)
	if now.meal or last.meal or now.sticks != last.sticks: _cook(now, last, is_me)
	if now.snow == &"scoop":
		if last.snow != &"scoop": snow(now.at, &"scoop", is_me)
		elif last.snow_time < PRESSED and now.snow_time >= PRESSED: snow(now.at, &"press", is_me)
	if shakes and last.shaking <= SHAKING:
		var how: Array = SHAKES.get(now.soaked, SHAKES[&"all"])
		_play(is_me, &"shake", now.at, USUAL, how[0], how[1])
	if now.burning and not last.burning: _play(is_me, &"flare", now.at, USUAL)
	elif now.burning and last._goes_down and now.at.y > last._was_at: _play(is_me, &"flare", now.at, USUAL, HOT[0], HOT[1], 0.0, HOT[2])
	last._goes_down = now.at.y < last._was_at
	last._was_at = now.at.y
	if now.flies and not last.flies:
		_play(is_me, &"whip", now.at, USUAL, TAKES_OFF[0], TAKES_OFF[1], 0.0, TAKES_OFF[2])
		_play(is_me, &"clothes", now.at, STEPS)
	if now.floatie != last.floatie: _play(is_me, &"floatie" if now.floatie else &"floatie_off", now.at, USUAL)
	# Whoever takes one out or puts it away while they lie there changes nothing until they get up
	var burns := now.light if not now.is_light_away else &""
	if burns != (last.light if not last.is_light_away else &""): _play(is_me, burns if burns else &"out", now.at, USUAL, 1.0 if now.is_light_away == last.is_light_away else LIES_DOWN)
	if now.emote and now.emote != last.emote and now.emote != &"pat":
		_play(is_me, &"clothes", now.at, STEPS, 1.0 if now.emote == &"hug" else 0.5)
	_settle(now, last, seconds, is_me)
	if now.pats != last.pats and now.pats > 0: _play(is_me, now.pats_how, now.head, STEPS)
	_sink(now, last, pulls, is_me)

# Whether someone is still on their way down to the ground, which is heard once they are there
static func _settles(last: Audible) -> bool: return last._emotes_for < TOUCHES.get(last.emote, 0.0)

# Whoever sits or lies down gets to the ground a moment later, and has to get up again. Their steps are enough for those who walk away.
func _settle(now: Audible, last: Audible, seconds: float, is_me: bool) -> void:
	if now.emote != last.emote:
		# Whatever they did before went on until now, however long nobody asked
		last._emotes_for = 0.0
		seconds = 0.0
		if not now.emote and TOUCHES.has(last.emote) and now.speed <= DRIFTING: _play(is_me, &"clothes", now.at, STEPS, GETS_UP)
	if not TOUCHES.has(now.emote) or now.afloat: return
	var touches := TOUCHES[now.emote]
	if last._emotes_for < touches and last._emotes_for + seconds >= touches:
		var ground: StringName = ground_at.call(now.at)
		step(now.at, 0.0, ground, ground == &"", is_me, false, TOUCHES_AT)
	last._emotes_for += seconds

# The ball in a bell hits it whenever that's at its fastest. Returns how loud, or 0 when it doesn't.
static func rings(now: Audible, last: Audible, seconds: float) -> float:
	last._rang_for += seconds
	var rose := last._rises
	last._rises = now.bell > last.bell
	last._swung = maxf(last._swung * maxf(0.0, 1.0 - seconds * BELL_CALMS), now.bell)
	# Not for a foot, which is far away from it
	if now.bell > 0.0 and now.shaking > SHAKING and now.soaked != &"feet":
		if last._rang_for < BELL_SHAKEN: return 0.0
		last._rang_for = 0.0
		return now.shaking
	# Not at its fastest while they walk: that's a bit sooner or later every time
	var is_due := now.steps != last.steps and last._rang_for >= BELL_HURRIES and (now.hops or last._rang_for > BELL_SLOW or now.steps - last._rang_at >= BELL_STEPS)
	if not is_due and (last._rises or not rose or last._rang_for < (BELL_HURRIES if last._rang_with_step and now.speed <= DRIFTING else BELL_APART)): return 0.0
	var swung := last._swung if is_due else last.bell
	if swung < (BELL_FROM_STEPS if is_due else BELL_FROM): return 0.0
	last._rang_for = 0.0
	last._rang_at = now.steps
	last._rang_with_step = is_due
	return minf(1.0, swung / BELL_LOUDEST) ** 1.5 * (1.0 if now.speed > DRIFTING else BELL_RESTS)

# Goes under, and `beats` the water in this moment
func _sink(now: Audible, last: Audible, beats: bool, is_me: bool) -> void:
	if now.sinking < 0.0: return
	if now.sinking <= SINKS:
		if beats and _splashing(now.sinking) > 0.2: _play(is_me, &"struggle", now.at, USUAL)
	elif last._gurgles <= 0.0:
		last._gurgles = GURGLES * randf_range(0.85, 1.15)
		_play(is_me, &"gurgle", now.at, USUAL)

# How hard someone who goes under beats the water, as in cat-poses.ts
static func _splashing(time: float) -> float: return smoothstep(0.15, 0.45, time) * (1.0 - smoothstep(SINKS - 0.2, SINKS + 0.35, time))

# The water is heard by itself, with whatever falls into it
func _fish(now: Audible, last: Audible, is_me: bool) -> void:
	if now.fishing == &"cast":
		if last.fishing_time < WHIPS and now.fishing_time >= WHIPS: _play(is_me, &"whip", now.at, USUAL)
		if last.fishing_time < LANDS and now.fishing_time >= LANDS: _play(is_me, &"bobber", now.bobber, USUAL)
	if now.nibbles > last.nibbles: _play(is_me, &"nibble", now.bobber, USUAL)
	if now.fishing == last.fishing: return
	if last.fishing == &"bite":
		Sounds.fade_out(&"bite", last._bite, CALMS)
		if now.fishing != &"reel": _play(is_me, &"missed", now.bobber, USUAL, GETS_AWAY)
	match now.fishing:
		&"bite": last._bite = _play(is_me, &"bite", now.at, USUAL)
		&"reel": _play(is_me, &"reel", now.at, USUAL)
		&"toss": _play(is_me, &"whip", now.at, USUAL, 0.6)
		# Whoever has it for longer already carries it from the start
		&"carry": if last.fishing == &"pull": _play(is_me, &"special" if now.is_special else &"caught", now.at, STEPS, 1.0 if is_me else 0.6)
		&"":
			if last.fishing == &"reel" and is_me: Sounds.play(&"missed")
			elif last.fishing in [&"cast", &"wait", &"bite"]: _play(is_me, &"reel", now.at, USUAL, WALKS_OFF)

func _cook(now: Audible, last: Audible, is_me: bool) -> void:
	# With the teeth coming together
	if now.bites > last.bites: _play(is_me, &"crunch" if now.is_crisp else &"munch", now.at, STEPS)
	if now.chews > last.chews:
		_play(is_me, &"chew", now.at, STEPS)
		if now.is_crisp: _play(is_me, &"crunch", now.at, STEPS, CRUMBS[last.chews % CRUMBS.size()])
	if now.sticks > last.sticks:
		var how: Array = STICK_WET if now.stick_is_wet else STICK_DRY
		_play(is_me, &"splat" if now.stick_is_wet else &"wood", now.at, STEPS, how[0], how[1])
	if now.charred and not last.charred: _play(is_me, &"flare", now.at, USUAL, 0.45, 1.3)
	if now.meal == &"roast" and last.meal == &"roast":
		if now.fried > last.fried: _play(is_me, &"sear", now.food_at, FRYING, FRIES.get(now.stage, 1.0))
		# Only for who has to take it off
		if is_me and now.stage == &"golden" and last.stage != &"golden": _play(is_me, &"just_right", now.at, STEPS)
	if now.meal == last.meal: return
	if now.meal == &"roast" or last.meal == &"get": _play(is_me, &"clothes", now.at, STEPS, 0.7)
	if last.meal != &"roast" or now.meal != &"hold": return
	if now.stage == &"burning": _play(is_me, &"out", now.at, USUAL)
	else: _play(is_me, &"whip", now.at, USUAL, 0.4)
	if now.stage == &"golden": _play(is_me, &"just_right", now.at, STEPS, 1.0 if is_me else NEXT_TO_IT, OFF_THE_FIRE)

func stop() -> void: _torch.stop()
