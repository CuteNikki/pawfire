class_name Fish
# packages/shared/src/play/fish.ts. Something that was pulled out of the water is { kind, size: its length in centimetres,
# style: which color and style it comes in, below STYLES }.

const CATCHES: Array[String] = ["minnow", "perch", "mackerel", "clownfish", "pufferfish", "starfish", "boot", "tuna", "goldfish", "blahaj"]
# Divisible by everything up to 6, so that every number of styles gets an even share
const STYLES := 60

# How often it bites, next to the others, its least and its most size, and whether it's worth some extra joy
const CATCH_INFO := {
	minnow = { name = "Minnow", chance = 24.0, size = [5, 11], rare = false },
	perch = { name = "Perch", chance = 20.0, size = [14, 32], rare = false },
	mackerel = { name = "Mackerel", chance = 18.0, size = [22, 45], rare = false },
	clownfish = { name = "Clownfish", chance = 11.0, size = [7, 13], rare = false },
	pufferfish = { name = "Pufferfish", chance = 8.0, size = [18, 36], rare = false },
	starfish = { name = "Starfish", chance = 8.0, size = [10, 22], rare = false },
	boot = { name = "Old boot", chance = 6.0, size = [26, 31], rare = false },
	tuna = { name = "Tuna", chance = 4.0, size = [70, 140], rare = true },
	goldfish = { name = "Golden fish", chance = 1.0, size = [20, 40], rare = true },
	blahaj = { name = "Blåhaj", chance = 0.5, size = [100, 100], rare = true },
}

# How far someone can cast, in metres, and what else that has to do with
const CAST_REACH := 6.0
# How deep the water has to be for fish
const FISH_DEPTH := 0.4
# How long there is to reel in once something bites, in ms
const BITE_TIME := 1400.0
# From where on a fish is a huge one, between the smallest and the biggest of its kind: about one in fifteen
const HUGE := 0.9

# Whether it's worth more joy than others: the first one of its kind, a rare one, or one as long as its kind hardly ever gets. No boot is.
static func is_special(caught: Dictionary, is_first := false) -> bool:
	var info: Dictionary = CATCH_INFO[caught.kind]
	return info.rare or (caught.kind != "boot" and (is_first or caught.size >= lerpf(info.size[0], info.size[1], HUGE)))

# Whether someone can catch something at a spot: in the water, and not under planks
static func has_fish(land: Land, x: float, z: float) -> bool: return land.terrain_height(x, z) < -FISH_DEPTH and land.deck_at(x, z) == null

# Who's on the hook. `random` gives a number from 0 up to 1.
static func pick_catch(random: Callable) -> Dictionary:
	var total := 0.0
	for kind in CATCHES: total += CATCH_INFO[kind].chance
	var left: float = random.call() * total
	var caught := "minnow"
	for kind in CATCHES:
		left -= CATCH_INFO[kind].chance
		if left < 0:
			caught = kind
			break
	# Big ones are rarer than small ones
	var size: Array = CATCH_INFO[caught].size
	var length := floori(size[0] + (size[1] - size[0]) * pow(random.call(), 1.6) + 0.5)
	return { kind = caught, size = length, style = floori(random.call() * STYLES) }
