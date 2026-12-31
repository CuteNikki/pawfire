class_name Collection
# packages/shared/src/play/collection.ts: what someone has caught. A collection has for each find that's in it:
#   counts: how many, by counter. Every device counts for itself and only ever up, so two saves can be brought together any
#           number of times without counting anything twice.
#   smallest, biggest: in centimetres
#   first: when the first one was caught, in ms since 1970

# Everything there is to collect, as it's listed. Each kind of shoe counts for itself.
const FINDS: Array[String] = ["minnow", "perch", "mackerel", "clownfish", "pufferfish", "starfish", "tuna", "goldfish", "oldBoot", "rainBoot", "sneaker", "blahaj"]
# In the order of their styles
const SHOES: Array[String] = ["oldBoot", "rainBoot", "sneaker"]
const SHOE_NAMES := { oldBoot = "Old boot", rainBoot = "Rain boot", sneaker = "Sneaker" }

# What a counter is called
const COUNTER_LENGTH := 8
static var counter_pattern := RegEx.create_from_string("^[a-z0-9]{%d}$" % COUNTER_LENGTH)
# Far more than anyone needs, so that saves stay small
const MOST_COUNTERS := 50
const LARGEST := 1000

static func find_of(caught: Dictionary) -> String: return SHOES[int(caught.style) % SHOES.size()] if caught.kind == "boot" else caught.kind

static func name_of_find(find: String) -> String: return SHOE_NAMES[find] if SHOE_NAMES.has(find) else Fish.CATCH_INFO[find].name

static func name_of(caught: Dictionary) -> String: return name_of_find(find_of(caught))

static func total_of(caught: Dictionary) -> int:
	var sum := 0
	for counter in caught.counts: sum += int(caught.counts[counter])
	return sum

# With one more in it
static func add_catch(collection: Dictionary, caught: Dictionary, counter: String, now: float) -> Dictionary:
	var find := find_of(caught)
	var before: Dictionary = collection.get(find, {})
	var size := int(caught.size)
	var counts: Dictionary = before.get("counts", {}).duplicate()
	counts[counter] = int(counts.get(counter, 0)) + 1
	return collection.merged({
		find: {
			counts = counts,
			smallest = mini(before.get("smallest", size), size),
			biggest = maxi(before.get("biggest", size), size),
			first = before.get("first", floorf(now)),
		},
	}, true)

static func join_caught(one: Dictionary, other: Dictionary) -> Dictionary:
	var counts: Dictionary = one.counts.duplicate()
	for counter in other.counts: counts[counter] = maxi(counts.get(counter, 0), other.counts[counter])
	return {
		counts = counts,
		smallest = mini(one.smallest, other.smallest),
		biggest = maxi(one.biggest, other.biggest),
		first = minf(one.first, other.first),
	}

# Everything that's in either of them
static func join_collections(one: Dictionary, other: Dictionary) -> Dictionary:
	var all := {}
	for find in FINDS:
		if one.has(find) and other.has(find): all[find] = join_caught(one[find], other[find])
		elif one.has(find) or other.has(find): all[find] = one[find] if one.has(find) else other[find]
	return all

static func is_same_collection(one: Dictionary, other: Dictionary) -> bool:
	if is_same(one, other): return true
	for find in FINDS:
		if not Checked.is_same_all(one.get(find), other.get(find)): return false
	return true

static func is_count(value: Variant) -> bool: return Checked.is_whole(value) and value > 0

# Empty if it makes no sense
static func parse_caught(value: Variant) -> Dictionary:
	if not value is Dictionary or not value.get("counts") is Dictionary: return {}
	var smallest: Variant = value.get("smallest")
	var biggest: Variant = value.get("biggest")
	var first: Variant = value.get("first")
	if not is_count(smallest) or not is_count(biggest) or not is_count(first): return {}
	if smallest > biggest or biggest > LARGEST: return {}
	var counts := {}
	for counter: Variant in value.counts:
		if counts.size() == MOST_COUNTERS: break
		if counter is String and counter_pattern.search(counter) and is_count(value.counts[counter]): counts[counter] = int(value.counts[counter])
	return { counts = counts, smallest = int(smallest), biggest = int(biggest), first = float(first) } if counts else {}

# Leaves out whatever makes no sense
static func parse_collection(value: Variant) -> Dictionary:
	var collection := {}
	if not value is Dictionary: return collection
	for find in FINDS:
		var caught := parse_caught(value.get(find))
		if caught: collection[find] = caught
	return collection
