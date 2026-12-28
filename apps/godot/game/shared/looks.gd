class_name Looks
# packages/shared/src/looks.ts: everything a player can pick for their character, and the emotes.
# A look is a dictionary with one of the options for every part, by the names in OPTIONS, as it's sent and saved.

## Which looks this game knows, sent along with everything that's saved: `LOOKS_VERSION` there. The server keeps what older games can't know.
const VERSION := 4

const SPECIES: Array[String] = ["cat", "dog", "fox", "bunny", "bear", "redPanda", "raccoon", "monkey", "mouse", "otter", "deer", "sheep", "axolotl"]
const COATS: Array[String] = ["snow", "cream", "honey", "ginger", "rose", "cinnamon", "cocoa", "smoke", "slate", "midnight"]
const PATTERNS: Array[String] = ["plain", "socks", "tabby", "flame", "patches", "points", "mittens", "mask"]
const EYES: Array[String] = ["ink", "amber", "leaf", "sea", "violet", "berry"]
const NOSES: Array[String] = ["pink", "coral", "mauve", "cocoa", "ink"]
const EYE_SHAPES: Array[String] = ["round", "almond", "dreamy", "button", "slit", "sparkly"]
const LASHES: Array[String] = ["none", "short", "long"]
const BROWS: Array[String] = ["none", "dots", "lines", "thick", "bushy", "arched", "worried", "cross", "raised", "notched", "wavy"]
const MOUTHS: Array[String] = ["cat", "smile", "fang", "smirk", "tiny", "tongue", "fangs", "grin", "underbite", "blep", "wobbly", "pout"]
const CHEEKS: Array[String] = ["none", "blush", "rosy", "freckles", "hearts", "lines"]
const BLUSHES: Array[String] = ["pink", "peach", "berry", "lilac"]
const WHISKERS: Array[String] = ["none", "short", "long", "curly", "droopy", "dots"]
const NECKWEAR: Array[String] = ["none", "collar", "bandana", "scarf", "bow"]
const CLOTHS: Array[String] = ["cherry", "pumpkin", "sun", "pine", "lagoon", "denim", "plum", "petal", "chalk", "coal"]
const CLOTH_PATTERNS: Array[String] = ["plain", "stripes", "dots"]
const HATS: Array[String] = ["none", "beanie", "santa", "straw", "flowers", "frog", "mushroom", "party", "crown", "witch", "antennae", "sprout", "ribbon", "tiara",
	"bucket", "headphones", "earmuffs", "chef"]
# Worn together with any hat
const GLASSES: Array[String] = ["none", "round", "square", "hearts", "stars", "shades"]
# On the face or over it, together with any hat
const FACES: Array[String] = ["none", "sleepmask", "foxmask", "eyepatch", "snorkel", "plaster", "blossom", "bandit"]
const CLOTHES: Array[String] = ["none", "shirt", "sweater", "raincoat", "overalls", "pinafore", "hoodie", "pyjamas", "vest", "robe", "dragon", "sailor", "coat"]
# On their back, over any clothes
const BACKS: Array[String] = ["none", "backpack", "wings", "cape"]
const LIGHTS: Array[String] = ["lantern", "torch"]

const OPTIONS := {
	species = SPECIES,
	coat = COATS,
	pattern = PATTERNS,
	# The color of the pattern
	mark = COATS,
	eyes = EYES,
	# The color of the eye on its left, which is the same for most cats
	otherEye = EYES,
	eyeShape = EYE_SHAPES,
	lashes = LASHES,
	brows = BROWS,
	nose = NOSES,
	mouth = MOUTHS,
	# The color of the soft parts under the paws and in the ears
	beans = NOSES,
	cheeks = CHEEKS,
	blush = BLUSHES,
	whiskers = WHISKERS,
	neck = NECKWEAR,
	neckColor = CLOTHS,
	neckPattern = CLOTH_PATTERNS,
	# The color of what's printed on it
	neckMark = CLOTHS,
	hat = HATS,
	hatColor = CLOTHS,
	hatPattern = CLOTH_PATTERNS,
	hatMark = CLOTHS,
	glasses = GLASSES,
	glassesColor = CLOTHS,
	face = FACES,
	faceColor = CLOTHS,
	clothes = CLOTHES,
	clothesColor = CLOTHS,
	clothesPattern = CLOTH_PATTERNS,
	clothesMark = CLOTHS,
	back = BACKS,
	backColor = CLOTHS,
	backPattern = CLOTH_PATTERNS,
	backMark = CLOTHS,
	# The color of the floatie they get when they take one
	floatie = CLOTHS,
	# What they hold when they want some light
	light = LIGHTS,
	lightColor = CLOTHS,
}

# The fur most of them have, until the player picks something else. Every part, or it would keep that of the animal before.
const SPECIES_COATS := {
	cat = { coat = "ginger", pattern = "tabby", mark = "cinnamon", nose = "coral", beans = "coral" },
	fox = { coat = "ginger", pattern = "mittens", mark = "midnight", nose = "ink", beans = "mauve" },
	bunny = { coat = "cream", pattern = "plain", mark = "cinnamon", nose = "pink", beans = "pink" },
	bear = { coat = "cocoa", pattern = "plain", mark = "midnight", nose = "ink", beans = "mauve" },
	redPanda = { coat = "cinnamon", pattern = "mittens", mark = "midnight", nose = "ink", beans = "mauve" },
	raccoon = { coat = "smoke", pattern = "mittens", mark = "midnight", nose = "ink", beans = "mauve" },
	monkey = { coat = "cocoa", pattern = "plain", mark = "cream", nose = "cocoa", beans = "pink" },
	dog = { coat = "honey", pattern = "plain", mark = "cinnamon", nose = "ink", beans = "mauve" },
	mouse = { coat = "smoke", pattern = "plain", mark = "slate", nose = "pink", beans = "pink" },
	otter = { coat = "cocoa", pattern = "plain", mark = "midnight", nose = "ink", beans = "mauve" },
	deer = { coat = "cinnamon", pattern = "plain", mark = "cocoa", nose = "ink", beans = "pink" },
	sheep = { coat = "snow", pattern = "plain", mark = "midnight", nose = "pink", beans = "pink" },
	axolotl = { coat = "rose", pattern = "plain", mark = "cinnamon", nose = "pink", beans = "coral" },
}

# What each hat looks best in, until the player picks something else
const HAT_COLORS := {
	none = {},
	beanie = { hatColor = "pumpkin", hatPattern = "plain", hatMark = "chalk" },
	santa = { hatColor = "cherry", hatPattern = "plain", hatMark = "chalk" },
	straw = { hatColor = "cherry", hatPattern = "plain", hatMark = "chalk" },
	flowers = { hatColor = "petal", hatPattern = "plain", hatMark = "chalk" },
	frog = { hatColor = "pine", hatPattern = "plain", hatMark = "chalk" },
	mushroom = { hatColor = "cherry", hatPattern = "plain", hatMark = "chalk" },
	party = { hatColor = "lagoon", hatPattern = "plain", hatMark = "sun" },
	crown = { hatColor = "sun", hatPattern = "plain", hatMark = "cherry" },
	witch = { hatColor = "plum", hatPattern = "plain", hatMark = "coal" },
	antennae = { hatColor = "coal", hatPattern = "plain", hatMark = "sun" },
	sprout = { hatColor = "pine", hatPattern = "plain", hatMark = "chalk" },
	ribbon = { hatColor = "petal", hatPattern = "plain", hatMark = "cherry" },
	tiara = { hatColor = "sun", hatPattern = "plain", hatMark = "petal" },
	bucket = { hatColor = "sun", hatPattern = "plain", hatMark = "chalk" },
	headphones = { hatColor = "lagoon", hatPattern = "plain", hatMark = "chalk" },
	earmuffs = { hatColor = "cherry", hatPattern = "plain", hatMark = "chalk" },
	chef = { hatColor = "chalk", hatPattern = "plain", hatMark = "chalk" },
}
const GLASSES_COLORS := {
	none = {},
	round = { glassesColor = "coal" },
	square = { glassesColor = "cherry" },
	hearts = { glassesColor = "petal" },
	stars = { glassesColor = "sun" },
	shades = { glassesColor = "coal" },
}
const FACE_COLORS := {
	none = {},
	sleepmask = { faceColor = "lagoon" },
	foxmask = { faceColor = "cherry" },
	eyepatch = { faceColor = "coal" },
	snorkel = { faceColor = "lagoon" },
	plaster = { faceColor = "petal" },
	blossom = { faceColor = "petal" },
	bandit = { faceColor = "cherry" },
}
const CLOTHES_COLORS := {
	none = {},
	shirt = { clothesColor = "lagoon", clothesPattern = "stripes", clothesMark = "chalk" },
	sweater = { clothesColor = "cherry", clothesPattern = "stripes", clothesMark = "chalk" },
	raincoat = { clothesColor = "sun", clothesPattern = "plain", clothesMark = "chalk" },
	overalls = { clothesColor = "denim", clothesPattern = "plain", clothesMark = "chalk" },
	pinafore = { clothesColor = "petal", clothesPattern = "plain", clothesMark = "chalk" },
	hoodie = { clothesColor = "plum", clothesPattern = "plain", clothesMark = "chalk" },
	pyjamas = { clothesColor = "lagoon", clothesPattern = "dots", clothesMark = "chalk" },
	vest = { clothesColor = "pumpkin", clothesPattern = "plain", clothesMark = "chalk" },
	robe = { clothesColor = "denim", clothesPattern = "dots", clothesMark = "cherry" },
	dragon = { clothesColor = "pine", clothesPattern = "plain", clothesMark = "sun" },
	sailor = { clothesColor = "chalk", clothesPattern = "plain", clothesMark = "denim" },
	coat = { clothesColor = "cherry", clothesPattern = "plain", clothesMark = "chalk" },
}
const BACK_COLORS := {
	none = {},
	backpack = { backColor = "pine", backPattern = "plain", backMark = "sun" },
	wings = { backColor = "petal", backPattern = "plain", backMark = "chalk" },
	cape = { backColor = "cherry", backPattern = "plain", backMark = "sun" },
}

# The emotes there are to pick from
const EMOTES: Array[String] = ["wave", "bow", "yes", "no", "shrug", "kiss", "cheer", "laugh", "love", "shy", "gasp", "cry", "grumpy", "dance", "sit", "lie", "sleep", "stretch"]
# On the belly, the left side, the back and the right side: the order in which a cat rolls over
const LYING: Array[String] = ["lie", "lieLeft", "lieBack", "lieRight"]
# What takes two: a pat on the head, and a hug, which one offers with open arms and the other accepts
const TOUCHES: Array[String] = ["pat", "hug"]

# How long every emote plays, in seconds. The ones without a time go on until the player moves.
const EMOTE_SECONDS := {
	wave = 2.2,
	bow = 2.2,
	yes = 1.7,
	no = 1.9,
	shrug = 1.8,
	kiss = 2.2,
	cheer = 2.2,
	laugh = 2.4,
	love = 2.8,
	shy = 2.8,
	gasp = 1.9,
	cry = 3.2,
	grumpy = 2.6,
	dance = null,
	sit = null,
	lie = null,
	lieLeft = null,
	lieBack = null,
	lieRight = null,
	sleep = null,
	stretch = 2.8,
	openArms = null,
	pat = 3.0,
	hug = 4.2,
}

# What came later. Looks from before then, and games and servers from before then, don't have it.
const LATER := {
	glasses = "none", glassesColor = "coal", face = "none", faceColor = "lagoon",
	back = "none", backColor = "pine", backPattern = "plain", backMark = "sun",
}
# Servers from before these ignore every look with one, so nobody could join them: what comes closest there. Whatever is new to a
# list goes here. This can go once there are no such servers.
const OLDER := {
	brows = { thick = "lines", bushy = "lines", arched = "lines", worried = "lines", cross = "lines", raised = "lines", notched = "lines", wavy = "lines" },
	mouth = { fangs = "fang", grin = "smile", underbite = "fang", blep = "tongue", wobbly = "cat", pout = "tiny" },
	hat = { party = "none", crown = "none", witch = "none", antennae = "none", sprout = "none", ribbon = "none", tiara = "none", bucket = "straw", headphones = "none", earmuffs = "none", chef = "none" },
	clothes = { pinafore = "overalls", hoodie = "sweater", pyjamas = "shirt", vest = "none", robe = "none", dragon = "overalls", sailor = "shirt", coat = "raincoat" },
}

# A look that another version of the game made, as far as this one knows it: without anything that only comes later, and with what
# there wasn't yet. Everything that a server says goes through this, see `read_looks`.
static func known_look(value: Dictionary) -> Dictionary:
	var look := {}
	for part: String in OPTIONS:
		var picked: Variant = value.get(part)
		look[part] = picked if picked is String and picked in OPTIONS[part] else LATER.get(part, OPTIONS[part][0])
	return look

# Has every look in what a server says be one that can be drawn
static func read_looks(said: Variant) -> void:
	if said is Array: for one: Variant in said: read_looks(one)
	if not said is Dictionary: return
	for key: Variant in said:
		if key is String and key == "look" and said[key] is Dictionary: said[key] = known_look(said[key])
		else: read_looks(said[key])

# Reads a look someone sent or saved, or returns an empty one if it isn't one. What a newer game made only lacks what isn't known here.
static func parse_look(value: Variant) -> Dictionary:
	if not value is Dictionary: return {}
	for part: String in OPTIONS: if not value.get(part, LATER.get(part)) is String: return {}
	return known_look(value)

# The look as a server from before what's in OLDER knows it
static func older_look(look: Dictionary) -> Dictionary:
	var older := look.duplicate()
	for part: String in OLDER: older[part] = OLDER[part].get(look[part], look[part])
	return older

# Whether two cats look just the same
static func is_same_look(a: Dictionary, b: Dictionary) -> bool:
	for part: String in OPTIONS:
		if a.get(part) != b.get(part): return false
	return true

# Reads a look that may have been saved before there was all of this to pick, as the cat it was
static func parse_saved_look(value: Variant) -> Dictionary:
	if not value is Dictionary: return {}
	var neck_color: Variant = value.get("neckColor")
	# They used to be one of the cheeks, together with blush
	var had_whiskers: bool = Checked.is_same_value(value.get("cheeks"), "whiskers")
	var look := {
		species = "cat",
		otherEye = value.get("eyes"),
		eyeShape = "round",
		lashes = "none",
		brows = "none",
		mouth = "cat",
		blush = "pink",
		whiskers = "short" if had_whiskers else "none",
		# The same as the nose, until there was a choice
		beans = value.get("nose"),
		neckMark = "coal" if Checked.is_same_value(neck_color, "chalk") else "chalk",
		hat = "none",
		clothes = "none",
		# It used to have the color of what they wear around the neck
		floatie = neck_color,
		light = "lantern",
		lightColor = value.get("floatie", neck_color),
	}
	look.merge(HAT_COLORS.beanie)
	look.merge(CLOTHES_COLORS.raincoat)
	look.merge(value, true)
	if had_whiskers: look.cheeks = "blush"
	return parse_look(look)

# What there's no room for next to something on the face: whatever covers the eyes goes without glasses, and brims are in the way
const NO_ROOM := {
	eyepatch = { glasses = true, hats = [] },
	snorkel = { glasses = true, hats = ["straw", "mushroom", "witch", "bucket", "headphones", "earmuffs"] },
	bandit = { glasses = true, hats = [] },
	foxmask = { glasses = false, hats = ["straw", "mushroom", "witch", "bucket"] },
}

# Takes off what a look has no room for, but keeps what was just put on: that of `kept`, which is "face", "glasses" or "hat"
static func fitting(look: Dictionary, kept := "face") -> Dictionary:
	var room: Dictionary = NO_ROOM.get(look.face, {})
	var no_glasses: bool = room.get("glasses", false) and look.glasses != "none"
	var no_hat: bool = look.hat in room.get("hats", [])
	if no_glasses and kept == "glasses" or no_hat and kept == "hat": return look.merged({ face = "none" }, true)
	var off := {}
	if no_glasses: off.glasses = "none"
	if no_hat: off.hat = "none"
	return look.merged(off, true)

# A surprise, with a pattern that can be told from the coat. `random` gives a number from 0 up to 1.
static func random_look(random: Callable = randf) -> Dictionary:
	var pick := func(options: Array) -> String: return options[floori(random.call() * options.size())]
	var others := func(options: Array, but: String) -> Array: return options.filter(func(one: String) -> bool: return one != but)
	var coat: String = pick.call(COATS)
	# A color for fabric, what's on it, and another color for that
	var dyes := func() -> Array:
		var color: String = pick.call(CLOTHS)
		var print_on_it: String = pick.call(CLOTH_PATTERNS)
		return [color, print_on_it, pick.call(others.call(CLOTHS, color))]
	var neck: Array = dyes.call()
	var hat: Array = dyes.call()
	var clothes: Array = dyes.call()
	var back: Array = dyes.call()
	# Not everyone wears something, or nobody's ears and pattern would show
	var hat_kind: String = "none" if random.call() < 0.4 else pick.call(HATS)
	var clothes_kind: String = "none" if random.call() < 0.4 else pick.call(CLOTHES)
	var eyes: String = pick.call(EYES)
	var glasses: String = "none" if random.call() < 0.75 else pick.call(GLASSES)
	var face: String = "none" if random.call() < 0.8 else pick.call(FACES)
	var back_kind: String = "none" if random.call() < 0.8 else pick.call(BACKS)
	var look := {}
	look.species = pick.call(SPECIES)
	look.coat = coat
	look.pattern = pick.call(PATTERNS)
	look.mark = pick.call(others.call(COATS, coat))
	look.eyes = eyes
	# As rare as it is special
	look.otherEye = pick.call(EYES) if random.call() < 0.1 else eyes
	look.eyeShape = pick.call(EYE_SHAPES)
	look.lashes = pick.call(LASHES)
	look.brows = "none" if random.call() < 0.6 else pick.call(BROWS)
	look.nose = pick.call(NOSES)
	look.mouth = pick.call(MOUTHS)
	look.beans = pick.call(NOSES)
	look.cheeks = pick.call(CHEEKS)
	look.blush = pick.call(BLUSHES)
	look.whiskers = pick.call(WHISKERS)
	look.neck = pick.call(NECKWEAR)
	look.neckColor = neck[0]
	look.neckPattern = neck[1]
	look.neckMark = neck[2]
	look.hat = hat_kind
	look.hatColor = hat[0]
	look.hatPattern = hat[1]
	look.hatMark = hat[2]
	# Every other one as it looks best
	if random.call() < 0.5: look.merge(HAT_COLORS[hat_kind], true)
	look.glasses = glasses
	look.glassesColor = pick.call(CLOTHS)
	if random.call() < 0.5: look.merge(GLASSES_COLORS[glasses], true)
	look.face = face
	look.faceColor = pick.call(CLOTHS)
	if random.call() < 0.5: look.merge(FACE_COLORS[face], true)
	look.clothes = clothes_kind
	look.clothesColor = clothes[0]
	look.clothesPattern = clothes[1]
	look.clothesMark = clothes[2]
	if random.call() < 0.5: look.merge(CLOTHES_COLORS[clothes_kind], true)
	look.back = back_kind
	look.backColor = back[0]
	look.backPattern = back[1]
	look.backMark = back[2]
	if random.call() < 0.5: look.merge(BACK_COLORS[back_kind], true)
	look.floatie = pick.call(CLOTHS)
	look.light = pick.call(LIGHTS)
	look.lightColor = pick.call(CLOTHS)
	return fitting(look)

# An emote is its name, or null for none
static func is_emote(value: Variant) -> bool: return value is String and EMOTE_SECONDS.has(value)

static func is_lying(emote: Variant) -> bool: return emote is String and (emote == "sleep" or emote in LYING)

static func is_touch(emote: Variant) -> bool: return emote is String and emote in TOUCHES

# Whether an emote goes on until the player ends it
static func is_lasting(emote: Variant) -> bool: return is_emote(emote) and EMOTE_SECONDS[emote] == null

# What a cat does when it's asked to lie down: whoever already lies rolls over, or wakes up
static func lie_down(current: Variant) -> String: return LYING[((LYING.find(current) if current is String else -1) + 1) % LYING.size()]
