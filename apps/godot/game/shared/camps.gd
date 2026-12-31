class_name Camps
# packages/shared/src/camps/camps.ts. What a camp is like is a dictionary, as the server sends it:
#   code: what others join it with. Null for the camp that belongs to nobody, which is always there.
#   name
#   isPublic: whether it's on the list for everyone, or only for those who have its code
#   accountsOnly: whether guests have to stay out, as they can only be blocked for a day
#   voice: whether those close to each other can talk there. Parties always can, as only they hear it.
#   size: one of CAMP_SIZES, or of HUB_SIZES at everyone's camp
#   tags: some of TAGS
#   island: how big its island is, one of ISLAND_SIZES
#   seed: what the island is made out of. The same one makes the same island.
# Its details are all of that without the code, and on the list of camps it also has `players`.

# How many a new camp has room for, until its owner decides otherwise
const USUAL_PLAYERS := 12
# The same for the island in the middle, which belongs to everyone
const HUB_PLAYERS := 100
# How many a camp can be made for
const CAMP_SIZES: Array[int] = [2, 4, 6, 8, USUAL_PLAYERS, 20, 30, 50]
# The same for everyone's camp, which developers can make smaller for a while
const HUB_SIZES: Array[int] = [20, 30, 50, HUB_PLAYERS]
const MAX_CAMP_NAME_LENGTH := 24
# What kind of camp it is, for others to find the right one
const TAGS: Array[String] = ["chill", "newcomers", "talkative", "quiet", "fishing", "roleplay"]
const MOST_TAGS := 3
const ISLAND_SIZES: Array[String] = ["small", "medium", "large", "huge"]
# How many different islands there are of each size
const LAND_SEEDS := 4294967296

const EVERYONES_CAMP := {
	code = null,
	name = "Everyone's camp",
	isPublic = true,
	accountsOnly = false,
	voice = true,
	size = HUB_PLAYERS,
	tags = [],
	island = "huge",
	seed = 153,
}

# Without vowels, for no words to come up, and without what looks the same as something else
const CODE_LETTERS := "BCDFGHJKMNPQRTVWXZ2346789"
const CODE_LENGTH := 6

static func is_island_size(value: Variant) -> bool: return value is String and value in ISLAND_SIZES

static func is_land_seed(value: Variant) -> bool: return Checked.is_whole_below(value, LAND_SEEDS)

# Whether it's everyone's, on the big island
static func is_hub(about: Dictionary) -> bool: return about.code == null

# For an island that nobody has seen yet
static func new_seed() -> int: return Crypto.new().generate_random_bytes(4).decode_u32(0)

# Reads a code however it's written, or returns an empty one if it can't be one
static func parse_code(value: Variant) -> String:
	if not value is String or value.length() > CODE_LENGTH * 4: return ""
	var code := Texts.gaps.sub(value.replace("-", ""), "", true).to_upper()
	if code.length() != CODE_LENGTH: return ""
	for letter in code: if not letter in CODE_LETTERS: return ""
	return code

# What to send when someone changes a part of a camp. It's all in there for older servers, and `changed` says what counts, as the
# rest may be older than what the camp is like by now.
static func with_change(about: Dictionary, part: Dictionary) -> Dictionary: return about.merged(part, true).merged({ changed = part.keys() }, true)

# Reads what someone wants their camp to be like, or returns an empty one if something is wrong with it
static func parse_details(value: Variant) -> Dictionary:
	if not value is Dictionary: return {}
	var tags: Variant = value.get("tags")
	if not value.get("name") is String or not tags is Array: return {}
	for is_on: Variant in [value.get("isPublic"), value.get("accountsOnly", false), value.get("voice", true)]: if not is_on is bool: return {}
	if not is_island_size(value.get("island")) or not is_land_seed(value.get("seed")): return {}
	var cleaned := Texts.clean_text(value.name, MAX_CAMP_NAME_LENGTH)
	var size: Variant = Checked.one_of(value.get("size"), CAMP_SIZES)
	if not cleaned or size == null: return {}
	# Always in the same order, and none of them twice
	var found := TAGS.filter(func(tag: String) -> bool: return Checked.one_of(tag, tags) != null)
	if found.size() > MOST_TAGS: return {}
	return { name = cleaned, isPublic = value.isPublic, accountsOnly = value.get("accountsOnly", false), voice = value.get("voice", true), size = size, tags = found, island = value.island, seed = int(value.seed) }
