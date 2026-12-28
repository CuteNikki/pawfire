extends "res://tests/checks.gd"
# Bushes that rustle by themselves: the same ones on every screen, not all the time, along with what's heard, and with a way out for the
# birds in them

const BEGINS := 1790000000.0
const ROUNDS := 40
# How much louder or quieter a part of a recording may be than what the shaking goes by
const OFF := 0.12
# How many of them someone gets to see in a minute at most, and at least, at an average spot
const A_MINUTE := Vector2(0.8, 6.0)

func run() -> void:
	_sounds()
	Here.move_to(Land.HUB_SIZE, Land.HUB_SEED)
	var nature := Nature.new()
	root.add_child(nature)
	await nature.make(Here.land, INF)
	var bushes := nature.growing.shared_bushes()
	is_true(bushes.size() > 20 and bushes.size() < nature.growing.bushes().size(), "some of the bushes are always there: %d" % bushes.size())
	_leaves()
	_look_at_rounds(bushes)
	_agree(bushes)
	_push(bushes)
	_come_and_go(nature)
	await _birds(nature)
	nature.free()

# The shaking goes by how loud the recordings really are
func _sounds() -> void:
	var cooked := Sounds.the().cooked(&"rustle")
	is_equal(cooked.variants.size(), Stirs.LOUD.size(), "there's one for each recording")
	for take in cooked.variants.size():
		var playback := cooked.variants[take].instantiate_playback()
		playback.start(0)
		var parts: Array[float] = []
		for i in ceili(cooked.variants[take].get_length() / Stirs.STEP):
			var sum := 0.0
			var frames := playback.mix_audio(1.0, int(AudioServer.get_mix_rate() * Stirs.STEP))
			for frame in frames: sum += frame.length_squared()
			parts.append(sqrt(sum / frames.size()))
		var most: float = parts.max()
		for i in parts.size(): is_near(Stirs.LOUD[take][i] if i < Stirs.LOUD[take].size() else 0.0, parts[i] / most, "how loud recording %d is after %.2f s" % [take, i * Stirs.STEP], OFF)

# Leaves have the color of the bush they come from in whatever season the sky has: only some are orange in fall, and others stay green.
# And they're as bright as the bush looks from outside.
func _leaves() -> void:
	var before := SeasonLook.now
	var heaven := Heaven.new()
	var greens: Array = Plants.BUSHES[&"bush"]
	var colors: Array = SeasonLook.BUSH.fall.colors
	var in_summer := _leaves_of(heaven, "summer", greens, 0)
	for i in in_summer.size(): is_true(in_summer[i].is_equal_approx(SeasonLook.linear(greens[0]).lerp(SeasonLook.linear(greens[1]), lerpf(Plants.OUTSIDE, 1.0, i))), "leaves are green in summer")
	for i in colors.size():
		# A spot whose lot is in the middle of that one
		var leaves := _leaves_of(heaven, "fall", greens, (i + 0.5) / colors.size() / 7.13)
		for k in leaves.size():
			if colors[i]: is_true(absf(angle_difference(leaves[k].h * TAU, SeasonLook.linear(colors[i]).h * TAU)) < 0.25, "a leaf of a %s bush is %s" % [colors[i], leaves[k].to_html()])
			else: is_true(leaves[k].is_equal_approx(in_summer[k]), "a green bush has green leaves")
			is_near(_bright(leaves[k]), _bright(in_summer[k]), "how bright a leaf of bush %d is in fall" % i, 0.02)
	heaven.free()
	SeasonLook.now = before

# The darkest and the brightest leaf of a bush once it's that season
func _leaves_of(heaven: Heaven, season: String, greens: Array, x: float) -> Array[Color]:
	heaven.season = season
	heaven.change_weather(SeasonNow.TURNS)
	return [Plants.leaf_color(greens, 0.0, x, 0), Plants.leaf_color(greens, 1.0, x, 0)]

static func _bright(color: Color) -> float: return Vector3(color.r, color.g, color.b).dot(SeasonLook.BRIGHTNESS)

func _made(bushes: Array[Prop]) -> Stirs:
	var stirs := Stirs.new()
	stirs.settle(bushes)
	return stirs

func _look_at_rounds(bushes: Array[Prop]) -> void:
	var stirs := _made(bushes)
	var first := floori(BEGINS / Stirs.EVERY)
	var birds := 0
	var all := 0
	var seen := 0
	var which: Dictionary[Prop, bool] = {}
	for turn in range(first, first + ROUNDS):
		for stir in stirs.planned(turn):
			all += 1
			birds += int(stir.has_bird)
			which[stir.bush] = true
			for bush in bushes: seen += int(Vector2(bush.x - stir.bush.x, bush.z - stir.bush.z).length() < Rustle.SEEN)
			is_true(stir.shakes[0].from >= turn * Stirs.EVERY and stir.until < (turn + 1) * Stirs.EVERY, "it's over before the next round")
			is_true(stir.shakes.size() >= Stirs.SHAKES.x and stir.shakes.size() <= Stirs.SHAKES.y, "shakes %d times" % stir.shakes.size())
			for i in range(1, stir.shakes.size()): is_true(stir.shakes[i].take != stir.shakes[i - 1].take, "not the same recording twice in a row")
	var minutes := ROUNDS * Stirs.EVERY / 60.0
	var often := seen / float(bushes.size()) / minutes
	is_true(often > A_MINUTE.x and often < A_MINUTE.y, "%.1f a minute around someone who stands by a bush" % often)
	is_true(birds > 0 and birds < all / 4, "%d birds in %d" % [birds, all])
	is_true(which.size() > bushes.size() / 2, "%d of %d bushes had their turn" % [which.size(), bushes.size()])

# Two screens, with other frames, and one of them only comes later
func _agree(bushes: Array[Prop]) -> void:
	var told: Array[Array] = [[], []]
	for screen in 2:
		var stirs := _made(bushes)
		stirs.shook.connect(func(stir: Stirs.Stir, shake: Stirs.Shake) -> void: if shake.from > BEGINS + 35: told[screen].append([stir.key, stir.bush.x, shake.from, shake.take, shake.higher, shake.strength]))
		SharedTime.exact = BEGINS + screen * 33.0
		while SharedTime.exact < BEGINS + 120:
			SharedTime.exact += [1.0 / 30, 1.0 / 144][screen]
			stirs.update()
	var order := func(a: Array, b: Array) -> bool: return a[2] < b[2]
	for one in told: one.sort_custom(order)
	is_true(told[0].size() > 10, "%d shakes" % told[0].size())
	is_equal(told[1], told[0], "both screens")

# It shakes well enough to see, from side to side, and never so much that the shader takes it for someone who stands there
func _push(bushes: Array[Prop]) -> void:
	for stir in _made(bushes).planned(floori(BEGINS / Stirs.EVERY)):
		var most := 0.0
		var least := 0.0
		var farthest := 0.0
		var time := stir.shakes[0].from
		while time < stir.until:
			var push := Rustle.push_of(stir, time)
			most = maxf(most, push.w)
			least = minf(least, push.w)
			var away := Vector2(stir.bush.x - push.x, stir.bush.z - push.z)
			farthest = maxf(farthest, (away / Rustle.FULL_FROM * push.w + Vector2(cos(stir.bush.x * 7.0), sin(stir.bush.z * 7.0)) * push.w).length())
			time += 1.0 / 60
		is_true(most <= 0.72 and least >= -0.72, "only shakes")
		is_true(most > 0.1 and least < -0.1, "to both sides: %.2f and %.2f" % [most, least])
		is_true(farthest > 0.4 and farthest <= 1.05, "moves far enough: %.2f" % farthest)
		is_near(Rustle.push_of(stir, stir.until).w, 0.0, "is still in the end", 0.05)

func _come_and_go(nature: Nature) -> void:
	SharedTime.exact = BEGINS
	var count := [0]
	nature.stirs.shook.connect(func(_stir: Stirs.Stir, _shake: Stirs.Shake) -> void: count[0] += 1)
	nature.stirs.are_out = false
	for i in 60 * 30:
		SharedTime.exact += 1.0 / 30
		nature.stirs.update()
	is_equal(count[0], 0, "none on the home screen")
	is_true(nature.stirs.going.is_empty(), "nothing moves there")

func _birds(nature: Nature) -> void:
	var creatures := Creatures.new()
	creatures.bushes = nature.growing.bushes()
	creatures.flowers = nature.growing.shared_flowers
	root.add_child(creatures)
	await creatures.make(Here.land, INF)
	var out := 0
	var all := 0
	var longest := 0
	for turn in 60:
		for stir in nature.stirs.planned(turn):
			if not stir.has_bird: continue
			all += 1
			var began := Time.get_ticks_usec()
			var way := Flushed.find_way(stir, creatures.obstacles)
			longest = maxi(longest, Time.get_ticks_usec() - began)
			if is_nan(way): continue
			out += 1
			# Whoever stands next to the bush isn't in its way
			var beside := Flushed._place_at(stir.middle, way, stir.bush.radius + 0.4)
			is_true(beside.y - stir.bush.y > 1.2, "it's over someone's head by then: %.2f" % (beside.y - stir.bush.y))
	print("%d of %d birds find a way, which takes %d us at most" % [out, all, longest])
	is_true(out > all * 0.6, "%d of %d birds find a way" % [out, all])
	creatures.free()
